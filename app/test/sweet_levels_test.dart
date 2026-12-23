import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/match3.dart';
import 'package:nuestro_rincon/sweet_levels.dart';
import 'package:nuestro_rincon/sweet_screen.dart';
import 'menu_test_profiles.dart';

/// A quiet board with no matches: tests place only what they need.
SweetGame quiet(int level) {
  final game = SweetGame(level: level, seed: 7);
  game.cells = List.generate(
    81,
    (i) => SweetCell(color: (i % 9 + 2 * (i ~/ 9)) % 6),
  );
  return game;
}

int levelWith(SweetGoalKind kind) =>
    sweetLevels.indexWhere(
      (l) => l.goals.length == 1 && l.goals.first.kind == kind,
    ) +
    1;

void main() {
  test('Twenty levels have their own map and every kind of goal', () {
    expect(sweetLevels, hasLength(20));
    expect(sweetLevels.map((l) => l.map.join()).toSet(), hasLength(20));
    expect(sweetLevels.map((l) => l.name).toSet(), hasLength(20));
    expect({
      for (final l in sweetLevels) ...l.goals.map((g) => g.kind),
    }, SweetGoalKind.values.toSet());
    for (var n = 1; n <= 40; n++) {
      for (var seed = 1; seed <= 5; seed++) {
        final game = SweetGame(level: n, seed: seed * 991);
        expect(game.detect(), isEmpty, reason: 'nivel $n');
        expect(game.possibleMove, isNotNull, reason: 'nivel $n');
        expect(game.goalsDone, isFalse);
        for (final goal in game.goals) {
          expect(game.goalTotal(goal), greaterThan(0), reason: 'nivel $n');
          expect(game.goalLeft(goal), game.goalTotal(goal));
        }
        // Everything the map asks for must be on the board and asked for.
        final kinds = game.goals.map((g) => g.kind);
        expect(game.jellyLeft > 0, kinds.contains(SweetGoalKind.jelly));
        expect(
          game.cells.any((c) => c.churu),
          kinds.contains(SweetGoalKind.churu),
        );
      }
    }
  });

  test('After level 20 the maps repeat with fewer moves', () {
    expect(sweetLevel(21).map, sweetLevels[4].map);
    expect(sweetLevel(21).moves, lessThan(sweetLevels[4].moves));
    expect(sweetLevel(400).moves, greaterThanOrEqualTo(15));
  });

  test('Collecting counts only the requested sweets and can win', () {
    final n = levelWith(SweetGoalKind.collect);
    final game = quiet(n);
    final goal = game.goals.first;
    game.cells[40].color = goal.color;
    final before = game.goalLeft(goal);
    game.cells[41].color = (goal.color + 1) % 6;
    expect(game.hammer(40), isTrue);
    expect(game.goalLeft(goal), lessThan(before));
    final restored = SweetGame.fromJson(game.toJson());
    expect(restored.goalLeft(goal), game.goalLeft(goal));
    game.collected[goal.color] = goal.target - 1;
    final last = List.generate(
      81,
      (i) => i,
    ).firstWhere((i) => game.cells[i].color == goal.color);
    expect(game.hammer(last), isTrue);
    expect(game.won, isTrue);
  });

  test('Breaking all the frosting wins its level', () {
    final game = quiet(levelWith(SweetGoalKind.frosting));
    game.cells[40]
      ..frosting = 2
      ..color = -1;
    expect(game.hammer(40), isTrue);
    expect(game.won, isFalse);
    expect(game.hammer(40), isTrue);
    expect(game.won, isTrue);
  });

  test('Reaching the score wins its level', () {
    final game = quiet(levelWith(SweetGoalKind.score));
    game.score = game.goals.first.target - 60;
    expect(game.hammer(40), isTrue);
    expect(game.won, isTrue);
  });

  group('A churu', () {
    late SweetGame game;
    setUp(() => game = quiet(levelWith(SweetGoalKind.churu)));

    test('survives blasts, falls and is delivered at the bottom', () {
      game.cells[4].color = SweetCell.churuColor;
      game.cells[13].color = SweetCell.churuColor;
      game.cells[31].special = SweetSpecial.column;
      expect(game.hammer(31), isTrue); // Clears the whole column 4.
      expect(game.churusDelivered, 2);
      expect(game.won, isTrue);
    });

    test('resists the hammer without spending it', () {
      game.cells[40].color = SweetCell.churuColor;
      expect(game.hammer(40), isFalse);
      expect(game.hammers, 3);
    });

    test('never matches and does not pair with a magic ball', () {
      for (final i in [39, 40, 41]) {
        game.cells[i].color = SweetCell.churuColor;
      }
      expect(game.detect(), isEmpty);
      game.cells[42]
        ..color = 6
        ..special = SweetSpecial.bomb;
      expect(game.validSwap(41, 42), isFalse);
    });

    test('is delivered after a free switch into the exit', () {
      game.cells[67].color = SweetCell.churuColor;
      expect(game.move(67, 76, free: true), isTrue);
      expect(game.won, isTrue);
    });

    test('can be pushed into the exit below, but not sideways or up', () {
      game.cells[67].color = SweetCell.churuColor;
      expect(game.validSwap(67, 68), isFalse);
      expect(game.validSwap(67, 58), isFalse);
      expect(game.hintMove, [67, 76]);
      final moves = game.moves;
      expect(game.move(67, 76), isTrue);
      expect(game.won, isTrue);
      expect(game.frames.first.moves, moves);
    });

    test('stays put when the board is shuffled and survives a save', () {
      game.cells[22].color = SweetCell.churuColor;
      expect(game.possibleMove, isNull);
      game.ensureMoves();
      expect(game.possibleMove, isNotNull);
      expect(game.cells[22].churu, isTrue);
      final json = jsonDecode(jsonEncode(game.toJson()));
      expect(SweetGame.fromJson(json).cells[22].churu, isTrue);
      // 1.12.4 rejects unknown colors and would restart at level 1.
      for (final cell in json['cells']) {
        expect(cell['c'], inInclusiveRange(-1, 6));
      }
    });

    test('the exit is the lowest square that is not a hole', () {
      game.cells[76].hole = true;
      expect(game.exits, contains(67));
      expect(game.exits, isNot(contains(76)));
    });
  });

  test('A board saved before the new levels keeps its old goal', () {
    final old = SweetGame(level: 7, seed: 3).toJson()
      ..remove('rules')
      ..remove('collected')
      ..['moves'] = 9
      ..['cells'] = [
        for (var i = 0; i < 81; i++)
          SweetCell(
            color: (i % 9 + 2 * (i ~/ 9)) % 6,
            jelly: i == 40 ? 1 : 0,
          ).toJson(),
      ];
    final game = SweetGame.fromJson(old);
    expect(game.goals.single.kind, SweetGoalKind.jelly);
    expect(game.goalTotal(game.goals.single), 50);
    expect(game.moves, 9);
    // It is still an old board after being saved again.
    final again = SweetGame.fromJson(game.toJson());
    expect(again.goals.single.kind, SweetGoalKind.jelly);
    expect(again.hammer(40), isTrue);
    expect(again.won, isTrue);
  });

  test('The hint helps with the goal of the level when it can', () {
    for (var n = 1; n <= 20; n++) {
      final game = SweetGame(level: n, seed: 77);
      final hint = game.hintMove!;
      expect(game.validSwap(hint[0], hint[1]), isTrue);
    }
  });

  for (final (size, scale) in menuProfiles) {
    testWidgets('Goals, exits and the defeat fit at $size x$scale', (t) async {
      final store = await prepareMenu(t, size, scale);
      addTearDown(store.dispose);
      final game = SweetGame(level: 20, seed: 77);
      await store.prefs.setString('sweet.v1', jsonEncode(game.toJson()));
      await t.pumpWidget(MaterialApp(home: SweetScreen(store: store)));
      await t.pump();
      expect(find.text('La gran fiesta'), findsOneWidget);
      // With very large text the tip sits below the board, off screen.
      if (scale == 1) expect(find.text(game.tip), findsOneWidget);
      expect(find.text('2 churus'), findsOneWidget);
      expect(find.text('${game.initialJelly} capas'), findsOneWidget);
      expect(find.byKey(const ValueKey('sweet-exits')), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());

      game
        ..moves = 0
        ..lost = true;
      await store.prefs.setString('sweet.v1', jsonEncode(game.toJson()));
      await t.pumpWidget(MaterialApp(home: SweetScreen(store: store)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('0 de 2 churus entregados'), findsOneWidget);
      expect(
        find.textContaining('Te faltó: 2 churus y ${game.initialJelly} capas.'),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('The hammer explains that a churu does not break', (t) async {
    final store = await prepareMenu(t, const Size(390, 844), 1);
    addTearDown(store.dispose);
    final game = SweetGame(level: 4, seed: 77);
    await store.prefs.setString('sweet.v1', jsonEncode(game.toJson()));
    await t.pumpWidget(MaterialApp(home: SweetScreen(store: store)));
    await t.pump();
    await t.tap(find.textContaining('🔨'));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('sweet-tile-2')));
    await t.pump();
    expect(find.textContaining('El churu no se rompe'), findsOneWidget);
    expect(find.text('🔨 3'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
