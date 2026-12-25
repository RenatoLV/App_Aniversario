import 'dart:ui' as ui;
import 'package:nuestro_rincon/bomber/bomber_cats.dart';
import 'package:nuestro_rincon/cat_character.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/bomber/bomber_ai.dart';
import 'package:nuestro_rincon/bomber/bomber_config.dart';
import 'package:nuestro_rincon/bomber/bomber_simulation.dart';
import 'package:nuestro_rincon/highscore_outbox.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

BomberSimulation _open({Map<String, dynamic> crates = const {}}) {
  final sim = BomberSimulation.training(now: 0, bots: const []);
  sim.state['board'] = sim.board..['crates'] = {...crates};
  sim.now = 4000;
  return sim;
}

void _run(BomberSimulation sim, int ms) {
  final end = sim.now + ms;
  while (sim.now < end) {
    sim.tick(.016, sim.now + 16);
  }
}

BomberSimulation _online({Map<String, dynamic>? bombs}) {
  final base = _open(), sim = BomberSimulation.network('maru');
  sim.now = 4000;
  sim.receive({
    'state': {...base.state, 'bombs': ?bombs},
    'members': base.members,
    'motion': {
      'maru': {'x': 1.5, 'y': 11.5, 'vx': 0, 'vy': 0, 'at': 4000},
      'lady': {'x': 9.5, 'y': 1.5, 'vx': 0, 'vy': 0, 'at': 4000},
    },
  });
  return sim;
}

void main() {
  group('Controles', () {
    test('Un giro pedido antes de la esquina se cumple en la esquina', () {
      // Corre por la fila 11 y pide subir por la columna 3.
      for (var x = 2.0; x <= 3.95; x += .05) {
        final sim = _open()..positions['maru'] = Offset(x, 11.5);
        sim.input = const Offset(1, 0);
        sim.tick(.001, 4001);
        sim.input = const Offset(0, -1);
        _run(sim, 1100);
        expect(sim.local.dx, closeTo(3.5, .03), reason: 'desde x=$x');
        expect(sim.local.dy, lessThan(10.5), reason: 'desde x=$x');
      }
    });

    test('Sin moverse antes, empujar contra una pared no desliza al gato', () {
      final sim = _open()..positions['maru'] = const Offset(2.5, 11.5);
      sim.input = const Offset(0, -1);
      _run(sim, 400);
      expect(sim.local.dx, closeTo(2.5, .01));
    });

    test('Una palanca a medio recorrido mueve a velocidad completa', () {
      final sim = _open();
      sim.input = const Offset(.4, .1);
      _run(sim, 500);
      expect(sim.local.dx - 1.5, closeTo(BomberConfig.speed * .5, .1));
      expect(sim.local.dy, closeTo(11.5, .01));
    });
  });

  group('En línea', () {
    test('La bomba aparece al tocar y el servidor la reemplaza', () {
      final sim = _online();
      expect(sim.predictBomb('b1'), isTrue);
      expect(sim.bombs.keys, ['b1']);
      expect(sim.canBomb('maru'), isFalse);
      sim.receive({
        'state': {
          ...sim.state,
          'bombs': {
            'b1': {
              'owner': 'maru', 'x': 1, 'y': 11, 'range': 2, //
              'createdAt': 4200, 'explodeAt': 7000,
            },
          },
        },
      });
      expect(objectMap(sim.bombs['b1'])['explodeAt'], 7000);
      expect(sim.bombs.length, 1);
    });

    test('Una bomba rechazada se retira y se puede volver a intentar', () {
      final sim = _online()..predictBomb('b1');
      sim.dropBomb('b1');
      expect(sim.bombs, isEmpty);
      expect(sim.canBomb('maru'), isTrue);
    });

    test('El fuego se ve a tiempo aunque el servidor tarde', () {
      final sim = _online(
        bombs: {
          'b1': {
            'owner': 'lady', 'x': 5, 'y': 5, 'range': 2, //
            'createdAt': 2000, 'explodeAt': 4800,
          },
        },
      );
      sim.tick(.016, 4790);
      expect(sim.events, isEmpty);
      sim.tick(.016, 4810);
      expect(objectMap(sim.events['b1'])['cells'], contains('6_5'));
      expect(sim.bombs, isEmpty);
      expect(sim.alive('lady'), isTrue);
      sim.receive({
        'state': {
          ...sim.state,
          'bombs': <String, dynamic>{},
          'events': {
            'b1': {
              'cells': ['5_5'], 'at': 4800, 'until': 5450, 'owner': 'lady', //
            },
          },
        },
      });
      expect(objectMap(sim.events['b1'])['cells'], ['5_5']);
    });

    test('El eco de mi posición no me mueve ni me frena', () {
      final sim = _online()..input = const Offset(1, 0);
      _run(sim, 300);
      final before = sim.local, speed = sim.velocities['maru'];
      sim.receive({
        'motion': {
          'maru': {'x': 1.5, 'y': 11.5, 'vx': 0, 'vy': 0, 'at': 4000},
        },
      });
      expect(sim.local, before);
      expect(sim.velocities['maru'], speed);
    });

    test('El rival avanza entre avisos sin atravesar paredes', () {
      final sim = _online();
      sim.receive({
        'motion': {
          'lady': {'x': 8.5, 'y': 1.5, 'vx': 2.6, 'vy': 0, 'at': 4000},
        },
      });
      _run(sim, 250);
      expect(sim.positions['lady']!.dx, greaterThan(8.8));
      _run(sim, 2000);
      expect(sim.positions['lady']!.dx, lessThan(10));
    });

    test('Un poder tocado desaparece y vuelve si el servidor lo niega', () {
      final sim = _online();
      sim.state['powers'] = {
        '1_11': {'type': 'yarn', 'x': 1, 'y': 11, 'availableAt': 0},
      };
      expect(sim.powers, isNotEmpty);
      sim.takePower('1_11');
      expect(sim.powers, isEmpty);
      sim.returnPower('1_11');
      expect(sim.powers, isNotEmpty);
    });
  });

  group('IA', () {
    Map<String, int> duel(BomberLevel? a, BomberLevel b, {int games = 16}) {
      final wins = {'maru': 0, 'lady': 0, 'draw': 0};
      for (var seed = 1; seed <= games; seed++) {
        final sim = BomberSimulation.training(
          now: 0,
          seed: seed * 77,
          mapId: seed % 4,
          bots: [
            if (a != null) BomberAi('maru', a, seed: seed),
            BomberAi('lady', b, seed: seed + 500),
          ],
        );
        for (var t = 0; t < 184000 && !sim.finished; t += 33) {
          sim.tick(.033, t);
        }
        final winner = '${objectMap(sim.state['result'])['winner']}';
        wins[winner] = wins[winner]! + 1;
      }
      debugPrint('$a contra $b: $wins');
      return wins;
    }

    test('Ningún nivel pierde solo contra un gato quieto', () {
      for (final level in BomberLevel.values) {
        expect(duel(null, level)['maru'], 0, reason: level.name);
      }
    });

    test('Cada nivel le gana con claridad al anterior', () {
      final normal = duel(BomberLevel.facil, BomberLevel.normal, games: 24);
      expect(normal['lady'], greaterThan(normal['maru']! * 2));
      final hard = duel(BomberLevel.normal, BomberLevel.dificil, games: 24);
      expect(hard['lady'], greaterThan((hard['maru']! * 1.5).round()));
    });
  });

  group('Premios', () {
    test('Muchas partidas no agrandan el guardado', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = GameStore(prefs), initial = store.coins;
      await store.rewardBomber('m0', coins: 5, won: false);
      final size = prefs.getString('rincon.v1')!.length;
      for (var i = 1; i <= 40; i++) {
        await store.rewardBomber('m$i', coins: 5, won: false);
        await store.rewardBomber('m$i', coins: 25, won: false);
        await store.rewardBomber('m$i', coins: 25, won: true);
        await store.rewardBomber('m$i', coins: 25, won: true);
      }
      expect(store.coins, initial + 5 + 40 * 175);
      expect(prefs.getString('rincon.v1')!.length, lessThan(size + 30));
      final restored = GameStore(prefs);
      await restored.rewardBomber('m40', coins: 25, won: true);
      expect(restored.coins, store.coins);
      expect(restored.bomberWins, 40);
      expect(HighscoreOutbox(prefs).scores['bomber-miau'], 40);
    });

    test('Los recibos antiguos se resumen sin perder victorias', () async {
      SharedPreferences.setMockInitialValues({
        'rincon.v1': jsonEncode({
          'coins': 500,
          'gameRewards': [
            'achievement:bomber:5',
            for (var i = 0; i < 6; i++) ...[
              'bomber:training:$i:maru:coin:5',
              'bomber:training:$i:maru:coin:10',
              'bomber:training:$i:maru:win',
            ],
          ],
        }),
      });
      final prefs = await SharedPreferences.getInstance();
      expect(HighscoreOutbox(prefs).scores['bomber-miau'], 6);
      final store = GameStore(prefs);
      expect(store.coins, 500);
      expect(store.bomberWins, 6);
      expect(store.achievementUnlocked('bomber:5'), isTrue);
      await store.rewardBomber('training:5', coins: 10, won: true);
      expect(store.coins, 500);
      await store.rewardBomber('training:9', coins: 5, won: false);
      expect(prefs.getString('rincon.v1'), isNot(contains(':coin:')));
      expect(HighscoreOutbox(prefs).scores['bomber-miau'], 6);
    });
  });

  test('Los gatos de Bomber son el mismo modelo de los otros juegos', () async {
    Future<List<int>> pixels(void Function(Canvas) paint) async {
      final recorder = ui.PictureRecorder();
      paint(Canvas(recorder));
      final image = await recorder.endRecording().toImage(100, 100);
      return (await image.toByteData())!.buffer.asUint8List();
    }

    for (final (bomber, cat) in [
      (BomberCat.maru, CatKind.maru),
      (BomberCat.lady, CatKind.lady),
    ]) {
      expect(
        await pixels((c) => paintBomberCat(c, bomber)),
        await pixels(
          (c) => WalkingCatPainter(cat: cat).paint(c, const Size.square(100)),
        ),
      );
    }
  });
}
