import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/match3.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:nuestro_rincon/sweet_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'menu_test_profiles.dart';

Map<String, dynamic> saveOf(GameStore store) =>
    jsonDecode(store.prefs.getString('rincon.v1')!) as Map<String, dynamic>;

Future<void> open(WidgetTester tester, GameStore store) async {
  await tester.pumpWidget(MaterialApp(home: SweetScreen(store: store)));
  await tester.pump();
}

void main() {
  testWidgets('A match pays its blasts without leaving receipts behind', (
    tester,
  ) async {
    final store = await prepareMenu(tester, const Size(390, 844), 1);
    addTearDown(store.dispose);
    final game = SweetGame(seed: 12345);
    await store.prefs.setString('sweet.v1', jsonEncode(game.toJson()));
    final move = game.possibleMove!;
    await open(tester, store);
    final before = store.coins;
    await tester.tap(find.byKey(ValueKey('sweet-tile-${move[0]}')));
    await tester.pump();
    await tester.tap(find.byKey(ValueKey('sweet-tile-${move[1]}')));
    await tester.pump();
    game.move(move[0], move[1]);
    expect(game.explosions, greaterThan(0));
    expect(store.coins, before + game.explosions * 5);
    expect(
      (saveOf(store)['gameRewards'] as List).where(
        (id) => '$id'.startsWith('sweet:'),
      ),
      isEmpty,
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  for (final (size, scale) in menuProfiles) {
    testWidgets('A defeat offers the +5 and goes on at $size x$scale', (
      tester,
    ) async {
      final store = await prepareMenu(tester, size, scale);
      addTearDown(store.dispose);
      final game = SweetGame(seed: 12345)
        ..moves = 0
        ..lost = true;
      await store.prefs.setString('sweet.v1', jsonEncode(game.toJson()));
      await open(tester, store);
      await tester.pump(const Duration(milliseconds: 500));
      final rescue = find.byKey(const ValueKey('sweet-rescue'));
      expect(rescue, findsOneWidget);
      await tester.ensureVisible(rescue);
      expect(tester.getSize(rescue).height, greaterThanOrEqualTo(48));
      await tester.tap(rescue);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(SweetScreen), findsOneWidget);
      expect(find.text('🐾 5 movimientos'), findsOneWidget);
      final saved = jsonDecode(store.prefs.getString('sweet.v1')!);
      expect((saved['lost'], saved['extra'], saved['moves']), (false, 0, 5));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  test('Old receipts become one claim and never pay twice', () async {
    SharedPreferences.setMockInitialValues({
      'rincon.v1': jsonEncode({
        'coins': 90,
        'gameRewards': [
          for (var i = 1; i <= 40; i++) 'sweet:111-1:blast:$i',
          'sweet:111-1:win',
          'sweet:222-2:blast:1',
          'sweet:222-2:blast:2',
          'achievement:sweet:5',
          'bomber:room:maru:win',
        ],
      }),
    });
    final prefs = await SharedPreferences.getInstance();
    final store = GameStore(prefs);
    addTearDown(store.dispose);
    await store.rewardSweet('222-2', blasts: 2, won: false);
    expect(store.coins, 90);
    await store.rewardSweet('222-2', blasts: 5, won: true);
    expect(store.coins, 90 + 15 + 100);
    final restored = GameStore(prefs);
    addTearDown(restored.dispose);
    await restored.rewardSweet('222-2', blasts: 5, won: true);
    expect(restored.coins, 205);
    expect(saveOf(restored)['gameRewards'], [
      'achievement:sweet:5',
      'bomber:room:maru:win',
    ]);
    expect(restored.achievementUnlocked('sweet:5'), isTrue);
    // A board that remembers its own payments is trusted after a new claim.
    await restored.rewardSweet('333-3', blasts: 6, won: false, paidBlasts: 4);
    expect(restored.coins, 215);
  });

  test('Playing many boards no longer grows the save', () async {
    SharedPreferences.setMockInitialValues({});
    final store = GameStore(await SharedPreferences.getInstance());
    addTearDown(store.dispose);
    await store.rewardSweet('1000-1', blasts: 40, won: true);
    final first = store.prefs.getString('rincon.v1')!.length;
    for (var i = 1001; i < 1030; i++) {
      await store.rewardSweet('$i-1', blasts: 40, won: true);
    }
    expect(store.prefs.getString('rincon.v1')!.length, lessThan(first + 10));
    expect(store.coins, 30 + 30 * 300);
  });

  test('The +5 after a defeat always leaves a legal move', () {
    final game = SweetGame(seed: 5)
      ..moves = 0
      ..lost = true;
    for (var i = 0; i < 81; i++) {
      game.cells[i]
        ..special = SweetSpecial.none
        ..color = (i % 9 + (i ~/ 9) * 2) % 5;
    }
    expect(game.possibleMove, isNull);
    final jelly = game.jellyLeft;
    expect(game.addMoves(), isTrue);
    expect((game.lost, game.moves, game.jellyLeft), (false, 5, jelly));
    expect(game.possibleMove, isNotNull);
  });

  test('The hint is legal, prefers jelly and leaves the board untouched', () {
    for (var seed = 1; seed < 30; seed++) {
      final game = SweetGame(level: 1 + seed % 5, seed: seed);
      final before = jsonEncode(game.toJson());
      final hint = game.hintMove!;
      expect(game.validSwap(hint[0], hint[1]), isTrue);
      expect(jsonEncode(game.toJson()), before);
    }
  });

  for (final still in [false, true]) {
    testWidgets('Waiting shows a hint, playing hides it (reduced: $still)', (
      tester,
    ) async {
      final store = await prepareMenu(tester, const Size(390, 844), 1);
      addTearDown(store.dispose);
      final game = SweetGame(seed: 12345);
      await store.prefs.setString('sweet.v1', jsonEncode(game.toJson()));
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: still),
            child: child!,
          ),
          home: SweetScreen(store: store),
        ),
      );
      const caption = 'Pista: junta las dos fichas marcadas';
      await tester.pump(const Duration(seconds: 5));
      expect(find.text(caption), findsNothing);
      await tester.pump(const Duration(milliseconds: 1100));
      expect(find.text(caption), findsOneWidget);
      final tile = find.descendant(
        of: find.byKey(ValueKey('sweet-tile-${game.hintMove!.first}')),
        matching: find.byType(FractionalTranslation),
      );
      await tester.pump(const Duration(milliseconds: 200));
      final shift = tester.widget<FractionalTranslation>(tile).translation;
      expect(shift.distance, still ? lessThan(.001) : greaterThan(.05));
      await tester.tap(find.byKey(const ValueKey('sweet-tile-40')));
      await tester.pump();
      expect(find.text(caption), findsNothing);
      await tester.tap(find.byTooltip('Cómo jugar'));
      await tester.pump(const Duration(seconds: 7));
      expect(find.text(caption), findsNothing); // Not behind the help.
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
