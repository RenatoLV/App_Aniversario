import 'dart:io';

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

  test('the plan is the one of the server', () {
    // The same samples are in functions/test/bomber.test.cjs.
    expect(
      [
        for (var map = 0; map < 4; map++)
          () {
            final plan = bomberClosing(0, mapId: map);
            final keys = plan.keys.toList();
            return [plan.length, keys[0], keys[1], keys.last, plan[keys.last]];
          }(),
      ],
      [
        [70, '1_1', '9_11', '3_4', 174000],
        [74, '1_1', '9_11', '3_4', 174000],
        [70, '1_1', '9_11', '3_4', 174000],
        [74, '1_1', '9_11', '3_4', 174000],
      ],
    );
  });

  BomberSimulation online({bool marked = true}) {
    final board = makeBomberBoard(42)..['crates'] = <String, dynamic>{};
    return BomberSimulation.network('a')..receive({
      'state': {
        'status': 'playing',
        'startsAt': 0,
        if (marked) 'suddenDeath': true,
        'board': board,
        'players': {'a': kittenStats(), 'b': kittenStats()},
      },
      'members': {'a': {}, 'b': {}},
      'motion': {
        'a': {'x': 5.5, 'y': 7.5, 'vx': 0, 'vy': 0, 'at': 0},
        'b': {'x': 5.5, 'y': 5.5, 'vx': 0, 'vy': 0, 'at': 0},
      },
    });
  }

  test('online, a match without the mark never closes', () {
    final sim = online(marked: false);
    addTearDown(sim.dispose);
    sim.tick(.016, BomberConfig.duration - 100);
    expect(sim.closing, isEmpty);
    expect(sim.sudden, isFalse);
  });

  test('online the wall stands on time and the server is asked for it', () {
    final sim = online();
    addTearDown(sim.dispose);
    final cell = sim.closing.keys.first, at = sim.closing[cell]!;
    sim.tick(.016, at - 1);
    expect(sim.walls, isNot(contains(cell)));
    sim.tick(.016, at);
    expect(sim.walls, contains(cell));
    expect(sim.overdue(at + 100), isFalse);
    expect(sim.overdue(at + 400), isTrue);
    expect(sim.alive('a'), isTrue);
    // Once the server has it, there is nothing left to ask.
    final board = {...sim.board};
    board['walls'] = {for (final k in sim.walls) k: true};
    sim.receive({
      'state': {...sim.state, 'board': board},
    });
    expect(sim.walls, contains(cell));
    expect(sim.overdue(at + 400), isFalse);
  });

  test('wherever a cat stands, a new wall never holds it', () {
    var checked = 0;
    for (var map = 0; map < 4; map++) {
      final plan = BomberSimulation.training(now: 0, bots: [], mapId: map);
      final times = plan.closing.values.toSet().toList()..sort();
      final columns = plan.columns, rows = plan.rows;
      plan.dispose();
      for (final batch in [times.first, times[4], times[9]]) {
        for (var cell = 0; cell < columns * rows; cell++) {
          final x = cell % columns, y = cell ~/ columns;
          for (final (dx, dy) in [(.12, .5), (.88, .5), (.5, .12), (.5, .88)]) {
            final sim = BomberSimulation.training(
              now: 0,
              bots: [],
              mapId: map,
            );
            sim.state['board'] = sim.board..['crates'] = <String, dynamic>{};
            sim.tick(.001, batch - 1);
            sim.positions['maru'] = Offset(x + dx, y + dy);
            final free = sim.alive('maru') && sim.passable(sim.local, 'maru');
            final shut = sim.closing[cellKey(x, y)] == batch;
            if (free && !shut) {
              checked++;
              sim.tick(.001, batch);
              expect(
                sim.passable(sim.local, 'maru'),
                isTrue,
                reason: 'map $map, $x $y $dx $dy',
              );
            }
            sim.dispose();
          }
        }
      }
    }
    expect(checked, greaterThan(100));
  });

  test('the danger of a closing square survives 32-bit shifts', () {
    // On the web `1 << 52` is a small number: the AI walked under the blocks.
    final source = File('lib/bomber/bomber_ai.dart').readAsStringSync();
    expect(source, isNot(contains('1 <<')));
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
