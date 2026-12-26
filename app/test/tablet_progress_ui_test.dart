import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/home.dart';
import 'package:nuestro_rincon/progress_review_dialog.dart';
import 'package:nuestro_rincon/progress_sync.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:nuestro_rincon/sweet_screen.dart';

import 'menu_test_profiles.dart';

String _save({required int cards, required int candy, int record = 0}) =>
    jsonEncode({
      'rincon.v1': jsonEncode({
        'cards': {for (var i = 0; i < cards; i++) '$i': 1},
        'best': record,
      }),
      'sweet.v1': jsonEncode({'level': candy}),
    });

void main() {
  test(
    'The recommendation uses achievements and never ranks mixed advances',
    () {
      final local = ProgressSummary.fromPayload(
        _save(cards: 3, candy: 2, record: 450),
      );
      final remote = ProgressSummary.fromPayload(
        _save(cards: 7, candy: 3, record: 500),
      );
      final mixed = ProgressSummary.fromPayload(
        _save(cards: 8, candy: 1, record: 100),
      );
      expect(remote.advancesBeyond(local), isTrue);
      expect(remote.advancesBeyond(mixed), isFalse);
      expect(mixed.advancesBeyond(remote), isFalse);
      expect(local.advancesBeyond(local), isFalse);
      expect(ProgressSummary.fromPayload('broken').candyLevel, 1);
    },
  );

  for (final (size, scale) in [...menuProfiles, (const Size(1280, 800), 1.3)]) {
    testWidgets('Progress review fits $size at $scale and returns a choice', (
      t,
    ) async {
      final store = await prepareMenu(t, size, scale);
      final review = ProgressReview(
        localPayload: _save(cards: 3, candy: 2),
        remotePayload: _save(cards: 7, candy: 3),
        revision: 4,
      );
      final choices = <ProgressChoice?>[];
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async =>
                    choices.add(await showProgressReview(context, review)),
                child: const Text('Revisar'),
              ),
            ),
          ),
        ),
      );
      Future<void> open() async {
        await t.tap(find.text('Revisar'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
        expect(find.textContaining('guardado más avanzado'), findsOneWidget);
      }

      await open();
      final recover = find.ancestor(
        of: find.text('Recuperar guardado'),
        matching: find.byWidgetPredicate((widget) => widget is FilledButton),
      );
      await t.ensureVisible(recover);
      await t.pump();
      expect(t.getSize(recover).shortestSide, greaterThanOrEqualTo(48));
      final later = find.widgetWithText(OutlinedButton, 'Ahora no');
      await t.ensureVisible(later);
      await t.tap(later);
      await t.pump();
      await t.pump(const Duration(milliseconds: 350));
      expect(choices, [null]);
      await open();
      await t.ensureVisible(recover);
      await t.tap(recover);
      await t.pump();
      await t.pump(const Duration(milliseconds: 350));
      expect(choices, [null, ProgressChoice.recover]);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      store.dispose();
    });
  }

  for (final (title, boardKey, buildGame)
      in <(String, String, Widget Function(GameStore))>[
        ('Candy', 'sweet-board-area', (store) => SweetScreen(store: store)),
        (
          'Block Blaster',
          'block-board-area',
          (store) => BlockScreen(store: store),
        ),
      ]) {
    for (final (size, scale, split) in [
      (const Size(800, 1280), 1.3, false),
      (const Size(1280, 800), 1.3, true),
      (const Size(800, 600), 2.0, false),
      (const Size(1024, 600), 2.0, true),
    ]) {
      testWidgets('$title can expand and compact on a $size tablet at $scale', (
        t,
      ) async {
        final store = await prepareMenu(t, size, scale);
        // Without this choice, wide screens open Block Blaster expanded.
        await store.prefs.setBool('ui.blocks.wide', false);
        await t.pumpWidget(MaterialApp(home: buildGame(store)));
        await t.pump();
        final board = find.byKey(ValueKey(boardKey));
        final toggle = find.byTooltip('Ampliar juego');
        final compact = t.getSize(board);
        expect(compact.width, compact.height);
        expect(t.getSize(toggle).shortestSide, greaterThanOrEqualTo(48));
        await t.tap(toggle);
        await t.pump();
        final wide = t.getSize(board);
        expect(wide.width, wide.height);
        expect(wide.width, greaterThan(compact.width));
        if (split) {
          final control = title == 'Candy'
              ? find.text('+5 (1)')
              : find.byKey(const ValueKey('block-piece-0'));
          await t.ensureVisible(control);
          await t.pump();
          expect(control.hitTestable(), findsOneWidget);
          expect(
            t.getTopLeft(control).dx,
            greaterThan(t.getTopRight(board).dx),
          );
        }
        final shrink = find.byTooltip('Vista compacta');
        await t.tap(shrink);
        await t.pump();
        expect(t.getSize(board), compact);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        store.dispose();
      });
    }
  }
}
