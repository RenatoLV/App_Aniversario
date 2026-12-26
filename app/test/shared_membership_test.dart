import 'dart:async';
import 'dart:convert';

// Mock the FlutterFire host channel to control exactly when the read completes.
// ignore: depend_on_referenced_packages
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_auth_platform_interface/src/method_channel/method_channel_firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/backend.dart';
import 'package:nuestro_rincon/bloc_people.dart';
import 'package:nuestro_rincon/home.dart';
import 'package:nuestro_rincon/progress_sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'menu_test_profiles.dart';

const _uid = 'usuario-local';
const _room = '12345678901234567890';

class _FirestoreHostCodec extends PigeonCodec {
  const _FirestoreHostCodec();

  // The SDK decodes this write-only FieldValue on the native side.
  static const serverTimestamp = 187;

  @override
  Object? readValueOfType(int type, ReadBuffer buffer) =>
      type == serverTimestamp ? type : super.readValueOfType(type, buffer);
}

class _SignedInCore extends MockFirebaseApp {
  @override
  Future<List<CoreInitializeResponse>> initializeCore() async {
    final apps = await super.initializeCore();
    apps.single.pluginConstants = {
      'plugins.flutter.io/firebase_auth': {
        'APP_CURRENT_USER': [
          InternalUserInfo(
            uid: _uid,
            isAnonymous: false,
            isEmailVerified: true,
          ).encode(),
          <Object?>[],
        ],
      },
    };
    return apps;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    TestFirebaseCoreHostApi.setUp(_SignedInCore());
    await Firebase.initializeApp();
  });
  test(
    'Cloud progress waits for confirmation and rechecks the revision',
    () async {
      Backend.configured = true;
      expect(Backend.uid, _uid);
      addTearDown(() => Backend.configured = false);
      final local = jsonEncode({
        'cards': {'6': 1},
      });
      SharedPreferences.setMockInitialValues({
        'firebase.owner': _uid,
        'rincon.v1': local,
        'firebase.base.$_uid': jsonEncode({'rincon.v1': local}),
      });
      final prefs = await SharedPreferences.getInstance();
      var restored = 0;
      final sync = ProgressSync(prefs, () => restored++);
      addTearDown(sync.dispose);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      void mockHost(String method, Future<Object?> Function(Object?) handler) {
        final channel = BasicMessageChannel<Object?>(
          'dev.flutter.pigeon.cloud_firestore_platform_interface.'
          'FirebaseFirestoreHostApi.$method',
          const _FirestoreHostCodec(),
        );
        messenger.setMockDecodedMessageHandler<Object?>(channel, handler);
        addTearDown(
          () => messenger.setMockDecodedMessageHandler(channel, null),
        );
      }

      const eventChannel = MethodChannel(
        'plugins.flutter.io/firebase_firestore/document/progress-review',
        StandardMethodCodec(PigeonCodec()),
      );
      messenger.setMockMethodCallHandler(eventChannel, (_) async => null);
      addTearDown(() => messenger.setMockMethodCallHandler(eventChannel, null));
      mockHost('documentReferenceSnapshot', (_) async => ['progress-review']);
      var revision = 4;
      var reads = 0;
      final paths = <String>[];
      String payload() => jsonEncode({
        'rincon.v1': jsonEncode({
          'cards': {for (var i = 0; i < revision; i++) '$i': 1},
        }),
      });
      mockHost('documentReferenceGet', (message) async {
        reads++;
        final request =
            (message as List<Object?>).last as DocumentReferenceRequest;
        paths.add(request.path);
        return [
          InternalDocumentSnapshot(
            path: request.path,
            data: {'payload': payload(), 'revision': revision},
            metadata: InternalSnapshotMetadata(
              hasPendingWrites: false,
              isFromCache: false,
            ),
          ),
        ];
      });
      var archives = 0;
      mockHost('writeBatchCommit', (message) async {
        final entries = ((message as List<Object?>).last as List<Object?>)
            .cast<InternalTransactionCommand>();
        expect(entries, hasLength(2));
        expect(
          entries.first.path,
          startsWith('players/$_uid/progress/current/recovery/'),
        );
        expect(entries.first.path, endsWith('-local'));
        expect(entries.last.path, endsWith('-remote'));
        expect(
          entries.last.data?['createdAt'],
          _FirestoreHostCodec.serverTimestamp,
        );
        archives++;
        return <Object?>[null];
      });
      var offered = Completer<ProgressReview>();
      sync.addListener(() {
        final review = sync.review;
        if (review != null && !offered.isCompleted) offered.complete(review);
      });
      await sync.start();
      final seen = await offered.future.timeout(const Duration(seconds: 3));
      expect(seen.remote.cards, 4, reason: '${sync.status}; reads=$reads');
      expect(prefs.getString('rincon.v1'), local);
      expect(restored, 0);
      expect(archives, 0);

      revision = 5;
      offered = Completer<ProgressReview>();
      expect(await sync.resolve(seen, keepLocal: false), isFalse);
      final updated = await offered.future.timeout(const Duration(seconds: 3));
      expect(updated.remote.cards, 5);
      expect(prefs.getString('rincon.v1'), local);
      expect(archives, 0);

      expect(
        await sync.resolve(updated, keepLocal: false),
        isTrue,
        reason: '${sync.status}; archives=$archives; reads=$reads',
      );
      expect(restored, 1);
      expect(archives, 1);
      expect(jsonDecode(prefs.getString('rincon.v1')!)['cards'], hasLength(5));
      expect(sync.review, isNull);
      expect(paths, everyElement('players/$_uid/progress/current'));
      await sync.stop();
    },
  );

  for (final changedHere in [false, true]) {
    test(
      'After a trade ${changedHere ? 'a change here is never overwritten' : 'the new card comes in without asking'}',
      () async {
        Backend.configured = true;
        addTearDown(() => Backend.configured = false);
        String wrap(Map cards) => jsonEncode({
          'rincon.v1': jsonEncode({'cards': cards}),
        });
        final local = jsonEncode({
          'cards': {'6': 1, if (changedHere) '9': 1},
        });
        SharedPreferences.setMockInitialValues({
          'firebase.owner': _uid,
          'rincon.v1': local,
          'firebase.base.$_uid': wrap({'6': 1}),
        });
        final prefs = await SharedPreferences.getInstance();
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        void mockHost(
          String method,
          Future<Object?> Function(Object?) handler,
        ) {
          final channel = BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.cloud_firestore_platform_interface.'
            'FirebaseFirestoreHostApi.$method',
            const _FirestoreHostCodec(),
          );
          messenger.setMockDecodedMessageHandler<Object?>(channel, handler);
          addTearDown(
            () => messenger.setMockDecodedMessageHandler(channel, null),
          );
        }

        final name = 'trade-$changedHere';
        final events = MethodChannel(
          'plugins.flutter.io/firebase_firestore/document/$name',
          const StandardMethodCodec(PigeonCodec()),
        );
        messenger.setMockMethodCallHandler(events, (_) async => null);
        addTearDown(() => messenger.setMockMethodCallHandler(events, null));
        mockHost('documentReferenceSnapshot', (_) async => [name]);
        mockHost('documentReferenceGet', (message) async {
          final request =
              (message as List<Object?>).last as DocumentReferenceRequest;
          return [
            InternalDocumentSnapshot(
              path: request.path,
              data: {
                'payload': wrap({'7': 1}),
                'revision': 5,
              },
              metadata: InternalSnapshotMetadata(
                hasPendingWrites: false,
                isFromCache: false,
              ),
            ),
          ];
        });
        mockHost('writeBatchCommit', (_) async => <Object?>[null]);
        var restored = 0;
        final sync = ProgressSync(prefs, () => restored++);
        addTearDown(sync.dispose);
        await sync.start();
        expect(await sync.pullAfterTrade(), !changedHere, reason: sync.status);
        expect(restored, changedHere ? 0 : 1);
        expect(
          (jsonDecode(prefs.getString('rincon.v1')!)['cards'] as Map).keys,
          changedHere ? ['6', '9'] : ['7'],
        );
        expect(sync.review, changedHere ? isNotNull : isNull);
        await sync.stop();
      },
    );
  }

  testWidgets('La membresía pendiente se descarta al cambiar de cuenta', (
    t,
  ) async {
    Backend.configured = true;
    expect(Backend.uid, _uid);
    final auth = MethodChannelFirebaseAuth
        .methodChannelFirebaseAuthInstances[Firebase.app().name]!;
    final originalUser = auth.currentUser;
    addTearDown(() {
      auth.currentUser = originalUser;
      Backend.configured = false;
      Backend.space = null;
    });
    const activeRoom = 'abcdefghijklmnopqrst';
    Backend.space = activeRoom;
    const getDocument = BasicMessageChannel<Object?>(
      'dev.flutter.pigeon.cloud_firestore_platform_interface.'
      'FirebaseFirestoreHostApi.documentReferenceGet',
      FirebaseFirestoreHostApi.pigeonChannelCodec,
    );
    final pending = Completer<List<Object?>>();
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockDecodedMessageHandler(getDocument, (message) {
      final request =
          (message as List<Object?>).last as DocumentReferenceRequest;
      expect(request.path, 'players/$_uid');
      return pending.future;
    });
    addTearDown(
      () => messenger.setMockDecodedMessageHandler(getDocument, null),
    );

    final membership = Backend.membership();
    await t.pump();
    auth.setInitialValues(
      currentUser: InternalUserDetails(
        userInfo: InternalUserInfo(
          uid: 'otro',
          isAnonymous: false,
          isEmailVerified: true,
        ),
        providerData: [],
      ),
    );
    expect(Backend.uid, 'otro');
    pending.complete([
      InternalDocumentSnapshot(
        path: 'players/$_uid',
        data: {'spaceId': _room, 'nickname': 'Usuario local'},
        metadata: InternalSnapshotMetadata(
          hasPendingWrites: false,
          isFromCache: false,
        ),
      ),
    ]);
    expect(await membership, isNull);
    expect(Backend.space, activeRoom);
  });

  for (final (size, scale) in menuProfiles) {
    testWidgets('Compartir local con intercambio pendiente en $size x$scale', (
      t,
    ) async {
      final store = await prepareMenu(t, size, scale);
      store.cards[7] = 1;
      await store.prefs.setString(
        'firebase.membership.$_uid',
        jsonEncode({'user_id': _uid, 'space_id': _room}),
      );
      final pending = Completer<Map<String, dynamic>?>();
      var attempts = 0;
      await t.pumpWidget(
        MaterialApp(
          home: RinconHome(
            store: store,
            authorizeSharing: (needsRoom, _) {
              expect(needsRoom, isFalse);
              attempts++;
              return pending.future;
            },
          ),
        ),
      );
      Backend.configured = true;
      addTearDown(() {
        Backend.configured = false;
        Backend.space = null;
      });
      await t.tap(find.text('Colección').last);
      await t.pump();
      final trade = find.text('Intercambiar cartas');
      await t.scrollUntilVisible(
        trade,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await t.tap(trade);
      await t.pump();
      expect(attempts, 1);

      await t.tap(find.text('Nuestro bloc').last);
      await t.pump();
      final share = find.byWidgetPredicate(
        (w) =>
            w is Tooltip &&
            (w.message ?? '').startsWith('Compartir / unirme al bloc'),
      );
      await t.tap(share);
      await t.tap(share, warnIfMissed: false);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(pending.isCompleted, isFalse);
      expect(find.byType(BlocPeopleSheet, skipOffstage: false), findsOneWidget);

      pending.completeError(TimeoutException('sin red'));
      await t.pump();
      expect(find.text('No hay conexión ahora mismo'), findsNothing);
      expect(attempts, 1);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      store.dispose();
    });

    for (final (scenario, member, canOpen) in [
      ('recordada', {'user_id': _uid, 'space_id': _room}, true),
      ('ausente', null, false),
      ('de otro usuario', {'user_id': 'otro', 'space_id': _room}, false),
      ('con sala inválida', {'user_id': _uid, 'space_id': ' '}, false),
    ]) {
      testWidgets('Compartir sin red con membresía $scenario en $size x$scale', (
        t,
      ) async {
        final store = await prepareMenu(t, size, scale);
        if (member != null) {
          await store.prefs.setString(
            'firebase.membership.$_uid',
            jsonEncode(member),
          );
        }
        var attempts = 0;
        await t.pumpWidget(
          MaterialApp(
            home: RinconHome(
              store: store,
              authorizeSharing: (needsRoom, _) async {
                expect(needsRoom, isTrue);
                attempts++;
                throw TimeoutException('sin red');
              },
            ),
          ),
        );
        await t.tap(find.text('Nuestro bloc').last);
        await t.pump();
        // La sesión se restaura antes de que termine la sincronización inicial.
        Backend.configured = true;
        addTearDown(() {
          Backend.configured = false;
          Backend.space = null;
        });
        expect(Backend.uid, _uid);
        final share = find.byWidgetPredicate(
          (w) =>
              w is Tooltip &&
              (w.message ?? '').startsWith('Compartir / unirme al bloc'),
        );
        await t.tap(share);
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        expect(attempts, canOpen ? 0 : 1);
        if (canOpen) {
          expect(find.byType(BlocPeopleSheet), findsOneWidget);
          expect(Backend.space, _room);
        } else {
          expect(find.byType(BlocPeopleSheet), findsNothing);
          expect(find.text('No hay conexión ahora mismo'), findsOneWidget);
          expect(find.text('Reintentar').hitTestable(), findsOneWidget);
        }
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        store.dispose();
      });
    }
  }
}
