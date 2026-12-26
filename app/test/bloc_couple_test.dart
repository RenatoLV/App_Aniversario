import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/bloc_board.dart';
import 'package:nuestro_rincon/bloc_stickers.dart';
import 'package:nuestro_rincon/celestial_reveal.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<GameStore> store([Map<String, Object> saved = const {}]) async {
  SharedPreferences.setMockInitialValues(saved);
  return GameStore(await SharedPreferences.getInstance());
}

Widget board(
  GameStore s, {
  double scale = 1,
  ValueListenable<String>? presence,
  ValueChanged<PocketNote>? onEdit,
}) => MaterialApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: true),
    child: child!,
  ),
  home: Scaffold(
    body: BlocBoard(
      store: s,
      onAdd: () {},
      onDraw: () {},
      onPhoto: () {},
      onShare: () {},
      onSticker: () {},
      onEdit: onEdit ?? (_) {},
      presence: presence,
      me: 'yo',
      people: const {'otra': 'Michi'},
    ),
  ),
);

void main() {
  test('notes keep their paper when another one goes away', () async {
    final s = await store();
    for (final text in ['a', 'b', 'c', 'd']) {
      await s.pinNote(s.newNote(text));
    }
    final before = [for (final n in s.notes) n.colorIndex];
    expect(before, [0, 1, 2, 0]);
    s.notes.removeAt(0);
    expect([for (final n in s.notes) n.colorIndex], before.skip(1));
  });

  test('old notes load, and unknown kinds are only text', () {
    final old = PocketNote('hola', .1, .1, cloudId: 'abc');
    expect(old.colorIndex, PocketNote('x', 0, 0, cloudId: 'abc').colorIndex);
    expect(old.sticker, isNull);
    for (final kind in ['photo', 'drawing', 'card:x:gold', 'card:99999:gold']) {
      expect(PocketNote('x', 0, 0, mediaKind: kind).sticker, isNull);
    }
    final celestial = celestialCatalog.first.id;
    final kind = PocketNote.stickerKind(celestial, CardFinish.gold);
    // The shared rules accept up to 40 characters there.
    expect(kind.length, lessThanOrEqualTo(40));
    expect(PocketNote('x', 0, 0, mediaKind: kind).sticker, (
      id: celestial,
      finish: CardFinish.gold,
    ));
    expect(
      () => jsonEncode(PocketNote('x', 0, 0, mediaKind: kind).toJson()),
      returnsNormally,
    );
  });

  for (final (size, scale) in [
    (const Size(320, 640), 2.0),
    (const Size(390, 844), 1.0),
    (const Size(844, 390), 1.0),
  ]) {
    testWidgets('signed notes, stickers and presence at $size x$scale', (
      t,
    ) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = await store();
      s.notes.addAll([
        PocketNote('corta', .05, .05, cloudId: 'a', editor: 'yo'),
        PocketNote(
          'Una carta bien larga. ' * 14,
          .35,
          .05,
          cloudId: 'b',
          editor: 'otra',
          updatedAt: DateTime(2026, 12, 21).millisecondsSinceEpoch,
        ),
        PocketNote(
          'Mi carta',
          .05,
          .25,
          cloudId: 'c',
          mediaKind: PocketNote.stickerKind(0, CardFinish.gold),
        ),
      ]);
      final presence = ValueNotifier('');
      PocketNote? edited;
      await t.pumpWidget(
        board(s, scale: scale, presence: presence, onEdit: (n) => edited = n),
      );
      await t.pump();
      await t.pump();
      expect(find.byKey(const ValueKey('bloc-presence')), findsNothing);
      presence.value = '2 personas conectadas ahora';
      await t.pump();
      if (size.height > 500) {
        expect(find.byKey(const ValueKey('bloc-presence')), findsOneWidget);
      }
      expect(find.byType(CardSticker), findsOneWidget);
      expect(find.text('Tú'), findsOneWidget);
      expect(find.text('Michi · 21/12'), findsOneWidget);
      await t.tap(
        find.byKey(const ValueKey('bloc-note-b')),
        warnIfMissed: false,
      );
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('bloc-reader')), findsOneWidget);
      expect(find.text('Último cambio: Michi · 21/12'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.tap(find.text('Editar').last);
      await t.pumpAndSettle();
      expect(edited?.cloudId, 'b');
    });
  }

  testWidgets('a celestial can be kept on the bloc, once', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    var kept = 0;
    await t.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(320, 640)),
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: const TextScaler.linear(2),
            ),
            child: child!,
          ),
          home: CelestialRevealDialog(
            cardId: celestialCatalog.first.id,
            copies: 1,
            collectionId: anniversaryCollectionId,
            finish: CardFinish.gold,
            onKeep: () async => kept++,
          ),
        ),
      ),
    );
    await t.pump();
    final button = find.byKey(const ValueKey('keep-memory'));
    await t.ensureVisible(button);
    await t.pump();
    expect(t.getSize(button).height, greaterThanOrEqualTo(48));
    await t.tap(button);
    await t.pump();
    await t.pump();
    expect(find.text('Guardado en Nuestro bloc'), findsOneWidget);
    await t.tap(button);
    expect(kept, 1);
    expect(t.takeException(), isNull);
  });
}
