import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/card_trades.dart';
import 'package:nuestro_rincon/cat_care_screen.dart';
import 'package:nuestro_rincon/cat_character.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:nuestro_rincon/wordle.dart';
import 'menu_test_profiles.dart';

Future<void> _openWordlady(WidgetTester t, GameStore store) async {
  await t.runAsync(() async {
    await t.pumpWidget(MaterialApp(home: WordleScreen(store: store)));
    final timeout = Stopwatch()..start();
    while (find.byType(CircularProgressIndicator).evaluate().isNotEmpty &&
        timeout.elapsed < const Duration(seconds: 10)) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await t.pump();
    }
  });
}

void main() {
  test('Lady has plenty of Chilean words and the couple in the answers', () {
    expect(chileanWordCount, greaterThanOrEqualTo(75));
    expect(wordleAnswers, containsAll(['MICHI', 'CHURU', 'GUIÑA', 'CUCHO']));
    // The daily word steps by 263: a multiple would repeat the same few.
    expect(wordleAnswers.length % 263, isNot(0));
  });

  for (final (size, scale) in menuProfiles) {
    testWidgets('the row turns square by square and fills the notebook $size', (
      t,
    ) async {
      final s = await prepareMenu(t, size, scale);
      await s.prefs.setString(
        'wordle.v1',
        jsonEncode({
          'answer': 'PALTA',
          'guesses': <String>[],
          'wins': 0,
          'roundId': 'flip',
        }),
      );
      await _openWordlady(t, s);
      await t.pump(const Duration(seconds: 1));
      for (final letter in 'MICHI'.split('')) {
        await t.tap(find.widgetWithText(InkWell, letter).last);
        await t.pump();
      }
      await t.tap(find.widgetWithText(InkWell, 'ENVIAR'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 260));
      double tilt(int col) => t
          .widget<Transform>(find.byKey(ValueKey('wordle-turn-0-$col')))
          .transform
          .entry(1, 1);
      expect(tilt(0), lessThan(.99));
      expect(tilt(4), closeTo(1, .001));
      await t.pump(const Duration(seconds: 2));
      await t.pump();
      for (var col = 0; col < 5; col++) {
        expect(tilt(col), closeTo(1, .001));
      }
      expect(jsonDecode(s.prefs.getString('wordle.v1')!)['notebook'], [
        'MICHI',
      ]);
      await t.tap(find.byKey(const ValueKey('wordle-stats')));
      await t.pump(const Duration(milliseconds: 400));
      final notebook = find.byKey(const ValueKey('wordle-notebook'));
      await t.ensureVisible(notebook);
      await t.pump();
      await t.tap(notebook);
      await t.pump(const Duration(milliseconds: 400));
      expect(
        find.textContaining('En esta casa', findRichText: true),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 2));
    });

    testWidgets('trade picker searches and filters $size', (t) async {
      await prepareMenu(t, size, scale);
      final ids = cardNames.keys.take(3).toList();
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TradeCardPicker(
              title: '¿Qué carta ofreces?',
              mine: true,
              variants: {
                '${ids[0]}:common:normal': 2,
                '${ids[1]}:common:normal': 1,
                '${ids[2]}:common:normal': 3,
              },
              receiverCards: {ids[0]},
            ),
          ),
        ),
      );
      final scroll = find.byType(Scrollable).first;
      Future<void> expectCards(Set<int> wanted) async {
        await t.pump();
        for (var i = 0; i < 3; i++) {
          final card = find.text(cardName(ids[i]), skipOffstage: false);
          if (wanted.contains(i)) {
            await t.scrollUntilVisible(card, 80, scrollable: scroll);
          } else {
            expect(card, findsNothing);
          }
        }
        await t.drag(scroll, const Offset(0, 3000));
        await t.pump(const Duration(milliseconds: 500));
      }

      await expectCards({0, 1, 2});
      await t.tap(find.byKey(const ValueKey('trade-spare')));
      await expectCards({0, 2});
      await t.tap(find.byKey(const ValueKey('trade-missing')));
      await expectCards({2});
      await t.enterText(
        find.byKey(const ValueKey('trade-search')),
        'zzz no existe',
      );
      await t.pump();
      expect(find.textContaining('Ninguna carta calza'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('both cats wear the same, and it can be undone $size', (
      t,
    ) async {
      final s = await prepareMenu(t, size, scale);
      final item = catWardrobe.firstWhere((i) => !i.casinoExclusive);
      s.coins = 5000;
      expect(await s.buyCatClothing(item), isTrue);
      await s.catCare.equip(CatKind.maru, item);
      await t.pumpWidget(
        MaterialApp(
          home: CatCareScope(
            care: s.catCare,
            child: CatCareScreen(store: s, initialRoom: HouseRoom.wardrobe),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 500));
      final match = find.byKey(const ValueKey('care-match-both'));
      Future<void> press() async {
        await t.ensureVisible(match);
        await t.pump();
        expect(t.getSize(match).height, greaterThanOrEqualTo(48));
        await t.tap(match);
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
      }

      await press();
      expect(s.catCare.outfit(CatKind.lady), s.catCare.outfit(CatKind.maru));
      expect(find.byKey(const ValueKey('wardrobe-matched')), findsOneWidget);
      await t.tap(find.text('Deshacer'));
      await t.pump(const Duration(milliseconds: 400));
      expect(s.catCare.outfit(CatKind.lady), const CatOutfit());
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 2));
    });
  }
}
