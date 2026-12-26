import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/match3.dart';
import 'package:nuestro_rincon/progress_sync.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:nuestro_rincon/sweet_levels.dart';
import 'package:nuestro_rincon/sweet_screen.dart';
import 'menu_test_profiles.dart';
import 'wave_two_shots.dart';

SweetGame quiet(int level) {
  final game = SweetGame(level: level, seed: 7);
  game.cells = List.generate(
    81,
    (i) => SweetCell(color: (i % 9 + 2 * (i ~/ 9)) % 6),
  );
  return game;
}

Future<void> openGame(
  WidgetTester t,
  GameStore store,
  SweetGame game, {
  int? highest,
  bool still = true,
  double scale = 1,
}) async {
  await store.prefs.setString(
    'sweet.v1',
    jsonEncode({...game.toJson(), 'highest': ?highest}),
  );
  await t.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: still),
        child: child!,
      ),
      home: SweetScreen(store: store),
    ),
  );
  await t.pump();
}

/// One jelly left under a match that is one move away.
(SweetGame, List<int>) almostWon(int level) {
  final game = SweetGame(level: level, seed: 12345)
    ..goals = const [SweetGoal.jelly()];
  for (final cell in game.cells) {
    cell
      ..jelly = 0
      ..frosting = 0
      ..chocolate = false
      ..locked = false;
  }
  final board = quiet(1);
  game.cells = board.cells;
  // Row 4: 0 1 2 / the third 5 comes from the row above.
  for (final (i, color) in [(36, 5), (37, 5), (38, 1), (29, 5)]) {
    game.cells[i].color = color;
  }
  game.cells[36].jelly = 1;
  return (game, [29, 38]);
}

void main() {
  test('Fusing two special sweets shows the beams that sweep the board', () {
    for (final (other, reach) in [
      (SweetSpecial.column, 1),
      (SweetSpecial.wrapped, 3),
    ]) {
      final game = quiet(1);
      game.cells[39].special = SweetSpecial.row;
      game.cells[40].special = other;
      expect(game.move(39, 40), isTrue);
      final blast = game.frames.firstWhere((f) => f.phase == SweetPhase.clear);
      expect(blast.beamRows, hasLength(reach));
      expect(blast.beamColumns, hasLength(reach));
      expect(blast.beamRows, contains(4));
      expect(blast.beamColumns, contains(4));
      expect(
        game.frames
            .skip(game.frames.indexOf(blast) + 1)
            .every((f) => f.beamRows.isEmpty && f.beamColumns.isEmpty),
        isTrue,
      );
    }
  });

  test('Refilling a stuck board keeps the magic balls', () {
    final game = quiet(1);
    // Everything blocked but two squares that are not neighbours: no shuffle
    // can help, so the board is refilled.
    for (var i = 0; i < 81; i++) {
      if (i != 0 && i != 80) game.cells[i].locked = true;
    }
    game.cells[44]
      ..special = SweetSpecial.bomb
      ..color = 6;
    game.ensureMoves();
    expect(game.cells[44].special, SweetSpecial.bomb);
    expect(game.cells[44].color, 6);
  });

  test('The hammer unties a special sweet without spending it', () {
    final game = quiet(1)..cells[0].jelly = 2;
    game.cells[40]
      ..locked = true
      ..special = SweetSpecial.row;
    final color = game.cells[40].color;
    expect(game.hammer(40), isTrue);
    // Before anything else moves: a stuck test board is shuffled later.
    final after = game.frames
        .firstWhere((f) => f.phase == SweetPhase.gravity)
        .cells[40];
    expect(after.locked, isFalse);
    expect(after.special, SweetSpecial.row);
    expect(after.color, color);
    expect(game.frames.first.affected, {40});
  });

  test('Cascades do not inherit the direction of the swipe', () {
    // Swiping vertically makes a row; what falls later always makes a column.
    var seen = 0;
    for (var seed = 1; seed < 400 && seen < 5; seed++) {
      final game = SweetGame(seed: seed);
      for (final (a, b) in [
        for (var i = 0; i < 72; i++)
          if (game.validSwap(i, i + 9)) (i, i + 9),
      ]) {
        final copy = SweetGame.fromJson(game.toJson())..move(a, b);
        final made = copy.frames
            .where((f) => f.phase == SweetPhase.enchant && f.chain > 1)
            .expand((f) => f.affected.map((i) => f.cells[i].special));
        for (final special in made) {
          seen++;
          expect(special, isNot(SweetSpecial.row));
        }
      }
    }
    expect(seen, greaterThan(0));
  });

  for (final (size, scale) in [
    (const Size(390, 844), 1.0),
    (const Size(320, 640), 1.0),
    (const Size(320, 640), 2.0),
  ]) {
    testWidgets('Boosters have names and fit at $size x$scale', (t) async {
      final store = await prepareMenu(t, size, scale);
      addTearDown(store.dispose);
      await openGame(t, store, SweetGame(seed: 12345));
      expect(find.byKey(const ValueKey('sweet-wallet')), findsOneWidget);
      expect(find.text('Tu monedero'), findsNothing);
      for (final name in ['Martillo', 'Cambio', 'Turnos']) {
        final label = find.text(name);
        if (scale > 1 && label.evaluate().isEmpty) {
          // The board keeps its own drags: scroll from the header.
          await waveShot(t, 'candy-top-200');
          await t.drag(find.text('NIVEL 1'), const Offset(0, -600));
          await t.pump();
        }
        expect(label, findsOneWidget);
        if (scale == 1) {
          expect(t.getRect(label).bottom, lessThan(size.height));
        }
      }
      await waveShot(t, 'candy-${size.width.toInt()}x$scale');
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('The +5 asks first while there are plenty of moves', (t) async {
    final store = await prepareMenu(t, const Size(390, 844), 1);
    addTearDown(store.dispose);
    await openGame(t, store, SweetGame(seed: 12345));
    await t.tap(find.text('+5 (1)'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('Te quedan 26 movimientos'), findsOneWidget);
    await t.tap(find.text('Guardarlo'));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('+5 (1)'), findsOneWidget);
    await openGame(t, store, SweetGame(seed: 12345)..moves = 4);
    await t.pumpWidget(const SizedBox());
    await openGame(t, store, SweetGame(seed: 12345)..moves = 4);
    await t.tap(find.text('+5 (1)'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('🐾 9 movimientos'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('The party of the spare moves can be skipped', (t) async {
    final store = await prepareMenu(t, const Size(390, 844), 1);
    addTearDown(store.dispose);
    final (game, move) = almostWon(1);
    await openGame(t, store, game, still: false);
    await t.tap(find.byKey(ValueKey('sweet-tile-${move[0]}')));
    await t.pump();
    await t.tap(find.byKey(ValueKey('sweet-tile-${move[1]}')));
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 100));
      if (find.text('Saltar').evaluate().isNotEmpty) break;
    }
    expect(
      t.getSize(find.byKey(const ValueKey('sweet-skip'))).height,
      greaterThanOrEqualTo(48),
    );
    await t.tap(find.text('Saltar'));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('¡Dulce victoria!'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  for (final (size, scale) in menuProfiles) {
    testWidgets('Level 20 closes the campaign at $size x$scale', (t) async {
      final store = await prepareMenu(t, size, scale);
      addTearDown(store.dispose);
      await openGame(t, store, SweetGame(level: 20, seed: 5)..won = true);
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('¡Campaña completa!'), findsOneWidget);
      expect(find.text('Modo infinito'), findsOneWidget);
      await waveShot(t, 'candy-end-${size.width.toInt()}');
      final pick = find.byKey(const ValueKey('sweet-pick-level'));
      await t.ensureVisible(pick);
      await t.tap(pick);
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
      final third = find.byKey(const ValueKey('sweet-level-3'));
      await t.ensureVisible(third);
      await t.pump();
      await waveShot(t, 'candy-levels-${size.width.toInt()}');
      expect(t.getSize(third).height, greaterThanOrEqualTo(48));
      await t.tap(third);
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
      final saved =
          jsonDecode(store.prefs.getString('sweet.v1')!)
              as Map<String, dynamic>;
      expect((saved['level'], saved['highest']), (3, 21));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('Replaying an old level gives no boosters', (t) async {
    final store = await prepareMenu(t, const Size(390, 844), 1);
    addTearDown(store.dispose);
    await openGame(
      t,
      store,
      SweetGame(level: 3, seed: 5)..won = true,
      highest: 21,
    );
    await t.pump(const Duration(milliseconds: 500));
    final next = find.descendant(
      of: find.byType(Dialog),
      matching: find.text('Siguiente nivel'),
    );
    await t.ensureVisible(next);
    await t.pump();
    await t.tap(next);
    await t.pump(const Duration(milliseconds: 500));
    final saved = jsonDecode(store.prefs.getString('sweet.v1')!);
    expect((saved['level'], saved['hammers']), (4, 3));
    await t.pumpWidget(const SizedBox());
  });

  test('The cloud compares the furthest level, not the one being replayed', () {
    final summary = ProgressSummary.fromPayload(
      jsonEncode({
        'sweet.v1': jsonEncode({'level': 3, 'highest': 21}),
      }),
    );
    expect(summary.candyLevel, 21);
  });
}
