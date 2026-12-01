import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:nuestro_rincon/store.dart';
import 'menu_test_profiles.dart';
import 'package:nuestro_rincon/collection_album.dart';
import 'package:nuestro_rincon/sweet_screen.dart';
import 'package:nuestro_rincon/marus_zombies/mz_screen.dart';
import 'package:nuestro_rincon/marus_zombies/mz_catalog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/home.dart';
import 'package:nuestro_rincon/motion_accents.dart';

class _UnavailableCore extends MockFirebaseApp {
  final pending = Completer<List<CoreInitializeResponse>>();

  @override
  Future<List<CoreInitializeResponse>> initializeCore() => pending.future;
}

void main() {
  testWidgets(
    'Intercambiar registra el código del proveedor sin datos privados',
    (t) async {
      final store = await prepareMenu(t, const Size(390, 844), 1);
      store.cards[7] = 1;
      final messages = <String>[];
      final previous = debugPrint;
      debugPrint = (message, {wrapWidth}) {
        if (message != null) messages.add(message);
      };
      addTearDown(() => debugPrint = previous);
      await t.pumpWidget(
        MaterialApp(
          home: RinconHome(
            store: store,
            authorizeSharing: (_, _) async => throw FirebaseAuthException(
              code: 'invalid-credential',
              email: 'privado@example.test',
              message: 'token-secreto',
            ),
          ),
        ),
      );
      await t.tap(find.text('Colección').last);
      await t.pump();
      final trigger = find.text('Intercambiar cartas');
      await t.scrollUntilVisible(
        trigger,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await t.tap(trigger);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.text('Iniciar sesión').hitTestable());
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('No pudimos completar el acceso.'), findsOneWidget);
      final diagnostic = messages
          .where((s) => s.contains('invalid-credential'))
          .single;
      expect(diagnostic, contains('intercambiar'));
      expect(diagnostic, contains('FirebaseAuthException'));
      expect(messages.join(' '), isNot(contains('privado@example.test')));
      expect(messages.join(' '), isNot(contains('token-secreto')));
      debugPrint = previous;
      await t.pumpWidget(const SizedBox());
      store.dispose();
    },
  );
  for (final (size, scale) in menuProfiles) {
    for (final reduced in [false, true]) {
      testWidgets(
        'El detalle de navegación respeta el tacto y el movimiento reducido en $size x$scale, reducido: $reduced',
        (t) async {
          final store = await prepareMenu(t, size, scale);
          t.platformDispatcher.accessibilityFeaturesTestValue =
              FakeAccessibilityFeatures(disableAnimations: reduced);
          addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
          await t.pumpWidget(RinconApp(store: store));
          final navigator = t.state<NavigatorState>(
            find.byType(Navigator).first,
          );
          var taps = 0;
          final route = navigator.push<void>(
            MaterialPageRoute(
              settings: const RouteSettings(name: '/sweet'),
              builder: (_) => Scaffold(
                body: Align(
                  alignment: Alignment.topRight,
                  child: SizedBox(
                    width: 96,
                    height: 80,
                    child: TextButton(
                      onPressed: () => taps++,
                      child: const Text('Jugar'),
                    ),
                  ),
                ),
              ),
            ),
          );
          await t.pump();
          await t.pump();
          await t.pump(const Duration(milliseconds: 340));
          final cue = find.byKey(const ValueKey('route-motion-accent'));
          final painted = find.descendant(
            of: cue,
            matching: find.byType(CustomPaint),
          );
          expect(t.widget<MotionPulse>(cue).motif, MotionMotif.bubble);
          expect(painted, reduced ? findsNothing : findsOneWidget);
          final play = find.widgetWithText(TextButton, 'Jugar').hitTestable();
          expect(t.getSize(play).shortestSide, greaterThanOrEqualTo(48));
          await t.tap(play);
          expect(taps, 1);
          await t.pump(const Duration(milliseconds: 500));
          expect(painted, findsNothing);
          navigator.pop();
          await route;
          await t.pump();
          await t.pump(const Duration(milliseconds: 480));
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
          store.dispose();
        },
      );
    }

    testWidgets('Detalle de carta y sus controles en $size x$scale', (t) async {
      final store = await prepareMenu(t, size, scale);
      store.cards[7] = 2;
      store.cardVariants.addAll({'7:common:normal': 1, '7:common:silver': 1});
      store.lastOpenedCardId = 7;
      await t.pumpWidget(MaterialApp(home: RinconHome(store: store)));
      await t.tap(find.text('Colección').last);
      await t.pump();
      final latest = find.widgetWithText(ListTile, cardName(7));
      await t.scrollUntilVisible(
        latest,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await Scrollable.ensureVisible(t.element(latest), alignment: .5);
      await t.pump();
      await t.tap(latest.hitTestable());
      await t.pump();
      await t.tap(find.byKey(const ValueKey('cat-card-7')).hitTestable());
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(
        find.text('${CardRarity.common.label} · ${CardFinish.normal.label}'),
      );
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(Dialog), findsOneWidget);
      expect(t.takeException(), isNull);

      final next = find.byTooltip('Carta acumulada siguiente');
      await t.ensureVisible(next);
      await t.pump();
      expect(next.hitTestable(), findsOneWidget);
      await t.tap(next);
      await t.pump();
      expect(find.text('Carta 2 de 2'), findsOneWidget);

      final close = find.byTooltip('Cerrar');
      final ar = find.ancestor(
        of: find.text('AR · Cámara 3D'),
        matching: find.byWidgetPredicate((widget) => widget is TextButton),
      );
      final rotate = find.byTooltip('Girar a la derecha');
      final semantics = t.ensureSemantics();
      try {
        for (final action in [next, close, ar, rotate]) {
          await t.ensureVisible(action);
          await t.pump();
          expect(action.hitTestable(), findsOneWidget);
          expect(
            t.getSemantics(action).rect.shortestSide,
            greaterThanOrEqualTo(48),
            reason: '$action',
          );
        }
      } finally {
        semantics.dispose();
      }
      await t.tap(rotate);
      await t.pump();
      await t.tap(rotate);
      await t.pump();
      expect(t.takeException(), isNull);
      await t.ensureVisible(close);
      await t.pump();
      await t.tap(close);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(Dialog), findsNothing);
      await t.pumpWidget(const SizedBox());
      store.dispose();
    });

    for (final trade in [true, false]) {
      testWidgets(
        'Acceso compartido ${trade ? 'Colección' : 'Bloc'} en $size x$scale',
        (t) async {
          final store = await prepareMenu(t, size, scale);
          store.cards[7] = 1;
          var attempts = 0;
          await t.pumpWidget(
            MaterialApp(
              home: RinconHome(
                store: store,
                authorizeSharing: (needsRoom, _) async {
                  expect(needsRoom, !trade);
                  attempts++;
                  if (attempts == 1) throw TimeoutException('timeout');
                  throw const GoogleSignInException(
                    code: GoogleSignInExceptionCode.canceled,
                  );
                },
              ),
            ),
          );
          await t.tap(find.text(trade ? 'Colección' : 'Nuestro bloc').last);
          await t.pump();
          final trigger = trade
              ? find.text('Intercambiar cartas')
              : find.byWidgetPredicate(
                  (w) =>
                      w is Tooltip &&
                      (w.message ?? '').startsWith(
                        'Compartir / unirme al bloc',
                      ),
                );
          if (trade) {
            await t.scrollUntilVisible(
              trigger,
              150,
              scrollable: find.byType(Scrollable).first,
            );
          }
          if (trade) {
            await t.scrollUntilVisible(
              find.text('Filtrar cartas'),
              120,
              scrollable: find.byType(Scrollable).first,
            );
            await t.tap(find.text('Filtrar cartas'));
            await t.pump();
            await t.enterText(find.byType(TextField), cardName(7));
            await t.scrollUntilVisible(
              trigger,
              -120,
              scrollable: find.byType(Scrollable).first,
            );
            await t.pump();
          }
          await t.tap(trigger);
          await t.pump();
          await t.pump(const Duration(milliseconds: 400));
          expect(
            find.text(
              trade
                  ? 'Necesitas iniciar sesión para intercambiar'
                  : 'Necesitas iniciar sesión para compartir',
            ),
            findsOneWidget,
          );
          await t.tap(find.text('Iniciar sesión').hitTestable());
          await t.pump();
          await t.pump(const Duration(milliseconds: 400));
          expect(find.text('No hay conexión ahora mismo'), findsOneWidget);
          await t.tap(find.text('Reintentar').hitTestable());
          await t.pump();
          await t.pump(const Duration(milliseconds: 400));
          expect(find.text('Inicio de sesión cancelado.'), findsOneWidget);
          expect(attempts, 2);
          if (trade) {
            await t.scrollUntilVisible(
              find.byType(TextField),
              120,
              scrollable: find.byType(Scrollable).first,
            );
            expect(
              t.widget<TextField>(find.byType(TextField)).controller!.text,
              cardName(7),
            );
            expect(store.cards[7], 1);
          }
          expect(find.textContaining('Bad state'), findsNothing);
          await t.pumpWidget(const SizedBox());
          store.dispose();
        },
      );
    }
    for (final outcome in ['error', 'éxito tras cerrar', 'cancelación con carta']) {
      testWidgets('Intercambio pendiente: $outcome en $size x$scale', (t) async {
        final store = await prepareMenu(t, size, scale);
        store.cards[7] = 1;
        store.lastOpenedCardId = 7;
        final pending = Completer<Map<String, dynamic>?>();
        var attempts = 0;
        await t.pumpWidget(MaterialApp(home: RinconHome(
          store: store,
          authorizeSharing: (_, _) { attempts++; return pending.future; },
        )));
        await t.tap(find.text('Colección').last);
        await t.pump();
        Future<void> reveal(Finder target, double step) async {
          await t.scrollUntilVisible(target, step, scrollable: find.byType(Scrollable).first);
          await Scrollable.ensureVisible(t.element(target), alignment: .5);
          await t.pump();
        }
        final trade = find.text('Intercambiar cartas');
        await reveal(trade, 160);
        await t.tap(trade);
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        await t.tap(find.text('Iniciar sesión').hitTestable());
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        expect(attempts, 1);
        if (outcome == 'cancelación con carta') {
          final card = find.widgetWithText(ListTile, cardName(7));
          await reveal(card, -120);
          await t.tap(card);
          await t.pump();
          await t.pump(const Duration(milliseconds: 400));
          final album = find.byType(CollectionAlbum);
          final selected = find.byKey(const ValueKey('cat-card-7')).hitTestable();
          expect(t.widget<CollectionAlbum>(album).focusCard, 7);
          expect(selected, findsOneWidget);
          pending.completeError(const GoogleSignInException(code: GoogleSignInExceptionCode.canceled));
          await t.pump();
          await t.pump(const Duration(milliseconds: 400));
          expect(t.widget<CollectionAlbum>(album).focusCard, 7);
          expect(selected, findsOneWidget);
          expect(find.text('Inicio de sesión cancelado.'), findsNothing);
        } else {
          final volume = find.text('Momazos Vol. 1');
          await reveal(volume, -120);
          await t.tap(volume);
          await t.pump();
          expect(find.byType(CollectionAlbum), findsOneWidget);
          if (outcome == 'error') {
            pending.completeError(TimeoutException('sin red'));
          } else {
            await t.tap(find.byTooltip('Cerrar álbum'));
            await t.pump();
            pending.complete(null);
          }
          await t.pump();
          await t.pump(const Duration(milliseconds: 400));
          expect(find.text('No hay conexión ahora mismo'), findsNothing);
          if (outcome == 'error') {
            expect(find.byType(CollectionAlbum), findsOneWidget);
          } else {
            expect(find.byType(NavigationBar).hitTestable(), findsOneWidget);
            await reveal(trade, 150);
            expect(trade.hitTestable(), findsOneWidget);
          }
        }
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        store.dispose();
      });
    }
    testWidgets('Acceso compartido sin conexión en $size x$scale', (t) async {
      final store = await prepareMenu(t, size, scale);
      final core = _UnavailableCore();
      TestFirebaseCoreHostApi.setUp(core);
      addTearDown(() => TestFirebaseCoreHostApi.setUp(null));
      await t.pumpWidget(RinconApp(store: store));
      await t.tap(find.text('Nuestro bloc').last);
      await t.pump();
      final share = find.byWidgetPredicate(
        (w) =>
            w is Tooltip &&
            (w.message ?? '').startsWith('Compartir / unirme al bloc'),
      );
      await t.tap(share);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      final login = find.text('Iniciar sesión').hitTestable();
      expect(
        t
            .getSize(
              find.ancestor(of: login, matching: find.byType(TextButton)).first,
            )
            .shortestSide,
        greaterThanOrEqualTo(48),
      );
      await t.tap(login);
      await t.pump();
      core.pending.completeError(TimeoutException('sin red'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('No hay conexión ahora mismo'), findsOneWidget);
      expect(find.text('Reintentar').hitTestable(), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      store.dispose();
    });
    testWidgets('Candy distingue sus acciones en $size x$scale', (t) async {
      final store = await prepareMenu(t, size, scale);
      await t.pumpWidget(MaterialApp(home: SweetScreen(store: store)));
      await t.pump();
      for (final label in ['Cómo jugar', 'Reiniciar nivel']) {
        final action = find.byTooltip(label);
        expect(t.getSemantics(action).tooltip, label);
        expect(
          t.getSemantics(action).rect.shortestSide,
          greaterThanOrEqualTo(48),
        );
      }
      await t.pumpWidget(const SizedBox());
      store.dispose();
    });

    testWidgets('La campaña anuncia su catálogo en $size x$scale', (t) async {
      final store = await prepareMenu(t, size, scale);
      await t.pumpWidget(MaterialApp(home: MarusZombiesScreen(store: store)));
      await t.pump();
      expect(
        find.textContaining('${mzWorldOrder.length} mundos'),
        findsOneWidget,
      );
      await t.pumpWidget(const SizedBox());
      store.dispose();
    });

    testWidgets('El paginador cuenta cartas reales en $size x$scale', (
      t,
    ) async {
      final store = await prepareMenu(t, size, scale);
      for (final total in [0, 1, 2, 155, 267]) {
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CollectionAlbum(
                key: ValueKey(total),
                title: 'Álbum',
                teal: true,
                cardIds: List.generate(total, (index) => index + 1),
                focusCard: total,
                ownedIds: const {},
                onClose: () {},
                cardBuilder: (id, cats, active) => Text('Carta $id'),
              ),
            ),
          ),
        );
        await t.pump();
        if (total == 0) {
          expect(find.byType(DropdownButton<int>), findsNothing);
        } else {
          expect(
            find
                .text(total == 2 ? '1–2 / 2' : '$total de $total')
                .hitTestable(),
            findsOneWidget,
          );
          if (total == 155) {
            final pager = find.byType(DropdownButton<int>);
            await t.tap(find.byTooltip('Página anterior').hitTestable());
            for (
              var i = 0;
              i < 12 && t.widget<DropdownButton<int>>(pager).value != 76;
              i++
            ) {
              await t.pump(const Duration(milliseconds: 50));
            }
            expect(t.widget<DropdownButton<int>>(pager).value, 76);
            await t.pump(const Duration(milliseconds: 180));
            final turn = find.byKey(const ValueKey('album-turn-detail'));
            expect(
              find.descendant(of: turn, matching: find.byType(CustomPaint)),
              findsOneWidget,
            );
          }
          await t.tap(find.text('Mis cartas'));
          await t.pump();
          expect(find.byType(DropdownButton<int>), findsNothing);
          expect(find.textContaining('Aún no has descubierto'), findsOneWidget);
        }
      }
      await t.pumpWidget(const SizedBox());
      store.dispose();
    });

    testWidgets(
      'Nuestro bloc permite crear y mover una nota en $size x$scale',
      (t) async {
        final store = await prepareMenu(t, size, scale);
        await t.pumpWidget(RinconApp(store: store));
        await t.tap(find.text('Nuestro bloc').last);
        await t.pumpAndSettle();
        final viewer = find.byKey(const ValueKey('bloc-viewer'));
        expect(t.getSize(viewer).height, greaterThanOrEqualTo(170));
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        final compact = find.byTooltip('Crear en el mural');
        if (compact.evaluate().isNotEmpty) {
          await t.tap(compact);
          await t.pumpAndSettle();
        }
        await t.tap(find.text('Una notita'));
        await t.pumpAndSettle();
        t.view.viewInsets = const FakeViewPadding(bottom: 240);
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextFormField), 'Recuerdo');
        await t.tap(find.text('Guardar').hitTestable());
        t.view.resetViewInsets();
        await t.pumpAndSettle();
        final note = store.notes.single;
        final before = note.x;
        final move = find.byTooltip('Mover notas');
        await t.tap(move.evaluate().isEmpty ? find.text('Explorar') : move);
        await t.pump();
        await t.tap(find.text('Recuerdo'));
        await t.pump(const Duration(milliseconds: 350));
        await t.drag(find.text('Recuerdo'), const Offset(42, 10));
        await t.pumpAndSettle();
        expect(note.x, greaterThan(before));
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        store.dispose();
      },
    );
  }
  for (final scale in [1.0, 2.0]) {
    testWidgets(
      'Editor de notas horizontal con teclado entra sin desbordar x$scale',
      (t) async {
        final store = await prepareMenu(t, const Size(844, 390), scale);
        await t.pumpWidget(RinconApp(store: store));
        await t.tap(find.text('Nuestro bloc').last);
        await t.pumpAndSettle();
        final compact = find.byTooltip('Crear en el mural');
        if (compact.evaluate().isNotEmpty) {
          await t.tap(compact);
          await t.pumpAndSettle();
        }
        await t.tap(find.text('Una notita'));
        await t.pumpAndSettle();
        t.view.viewInsets = const FakeViewPadding(bottom: 240);
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextFormField), 'Nota horizontal');
        final save = find.text('Guardar');
        await t.ensureVisible(save);
        await t.tap(save);
        t.view.resetViewInsets();
        await t.pumpAndSettle();
        expect(store.notes.single.text, 'Nota horizontal');
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        store.dispose();
      },
    );
  }
}
