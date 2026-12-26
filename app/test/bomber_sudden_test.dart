import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/bomber/bomber_ai.dart';
import 'package:nuestro_rincon/bomber/bomber_config.dart';
import 'package:nuestro_rincon/bomber/bomber_match.dart';
import 'package:nuestro_rincon/bomber/bomber_simulation.dart';
import 'menu_test_profiles.dart';

const _sudden = 3000 + BomberConfig.duration - BomberConfig.suddenDeath;

void main() {
  for (var map = 0; map < 4; map++) {
    test('sudden death closes both corners alike · map $map', () {
      final sim = BomberSimulation.training(now: 0, mapId: map, bots: []);
      addTearDown(sim.dispose);
      final plan = sim.closing;
      expect(plan, isNotEmpty);
      for (final e in plan.entries) {
        final [x, y] = cellAt(e.key);
        expect(sim.walls, isNot(contains(e.key)));
        expect(
          plan[cellKey(sim.columns - 1 - x, sim.rows - 1 - y)],
          e.value,
          reason: e.key,
        );
        expect(e.value, greaterThanOrEqualTo(_sudden + 1500));
        expect(e.value, lessThan(3000 + BomberConfig.duration));
      }
      // The middle never closes.
      expect(plan, isNot(contains(cellKey(5, 7))));
    });
  }

  test('nothing closes before time; then the corner cat is caught', () {
    final sim = BomberSimulation.training(now: 0, bots: []);
    addTearDown(sim.dispose);
    final walls = sim.walls.length;
    sim.tick(.016, _sudden - 100);
    expect(sim.sudden, isFalse);
    expect(sim.walls.length, walls);
    final mine = sim.closing[cellKey(1, sim.rows - 2)]!;
    sim.tick(.016, mine - 1);
    expect(sim.alive('maru'), isTrue);
    sim.tick(.016, mine);
    expect(sim.walls, contains(cellKey(1, sim.rows - 2)));
    // Both corners fall in the same instant: a draw.
    expect(sim.finished, isTrue);
    expect(objectMap(sim.state['result'])['winner'], 'draw');
  });

  test('a cat brushing the new wall is not left stuck', () {
    final sim = BomberSimulation.training(now: 0, bots: []);
    addTearDown(sim.dispose);
    sim.state['board'] = sim.board..['crates'] = <String, dynamic>{};
    sim.positions['lady'] = const Offset(5.5, 5.5);
    final cell = cellKey(1, sim.rows - 2);
    sim.positions['maru'] = Offset(1.5, sim.rows - 2.1);
    sim.tick(.016, sim.closing[cell]!);
    expect(sim.alive('maru'), isTrue);
    expect(sim.passable(sim.local, 'maru'), isTrue);
  });

  test('online keeps the server rules', () {
    final sim = BomberSimulation.network('a');
    addTearDown(sim.dispose);
    expect(sim.closing, isEmpty);
    expect(sim.sudden, isFalse);
  });

  test('the closing arena always ends the duel and the AI runs from it', () {
    var survived = 0;
    for (var seed = 0; seed < 8; seed++) {
      final sim = BomberSimulation.training(
        now: 0,
        seed: seed,
        bots: [
          BomberAi('maru', BomberLevel.normal, seed: seed),
          BomberAi('lady', BomberLevel.normal, seed: seed + 50),
        ],
      );
      // Start right before it, with the boxes already cleared.
      sim.state['board'] = sim.board..['crates'] = <String, dynamic>{};
      var time = _sudden;
      while (!sim.finished && time < _sudden + 60000) {
        time += 33;
        sim.tick(.033, time);
        if (time - _sudden < 12000 && !sim.finished) continue;
        if (time - _sudden < 12033 && !sim.finished) survived++;
      }
      expect(sim.finished, isTrue);
      sim.dispose();
    }
    expect(survived, greaterThanOrEqualTo(4));
  });

  for (final (size, scale) in menuProfiles) {
    testWidgets('the result shows my cat and the numbers · $size', (t) async {
      final store = await prepareMenu(t, size, scale);
      final sim = BomberSimulation.training(
        now: DateTime.now().millisecondsSinceEpoch,
        bots: [],
      );
      sim
        ..bombsPlaced = 7
        ..cratesBroken = 12
        ..powersTaken = 3;
      await t.pumpWidget(
        MaterialApp(
          home: BomberGameScreen(store: store, sim: sim),
        ),
      );
      await t.pump();
      sim.state['status'] = 'finished';
      sim.state['result'] = {
        'winner': 'lady',
        'at': valueNum(sim.state['startsAt']) + 83000,
      };
      for (var i = 0; i < 50; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      final stats = find.byKey(const ValueKey('bomber-stats'));
      expect(stats, findsOneWidget);
      for (final text in [
        'Bombas: 7',
        'Cajas rotas: 12',
        'Poderes: 3',
        '1:23',
      ]) {
        expect(
          find.textContaining(text, findRichText: true),
          findsOneWidget,
          reason: text,
        );
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}
