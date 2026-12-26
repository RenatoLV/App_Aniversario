import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/bomber/bomber_controls.dart';
import 'package:nuestro_rincon/bomber/bomber_match.dart';
import 'package:nuestro_rincon/bomber/bomber_network.dart';
import 'package:nuestro_rincon/bomber/bomber_simulation.dart';
import 'menu_test_profiles.dart';
import 'wave_two_shots.dart';

/// A room without Firebase: the test plays the server.
class _Link extends BomberNetwork {
  _Link(super.id, super.sim);
  @override
  void start() {}
  @override
  Future<void> close() async {}
}

Map<String, dynamic> _state(String status, {int age = 0, bool rival = false}) =>
    {
      'status': status,
      'createdAt': DateTime.now().millisecondsSinceEpoch - age,
      'board': makeBomberBoard(42, mapId: 1),
      'players': {'me': kittenStats(), if (rival) 'you': kittenStats()},
    };
const _members = {
  'me': {'name': 'Uno', 'cat': 'maru'},
  'you': {'name': 'Dos', 'cat': 'lady'},
};

void main() {
  test('The lunar rooftop opens two mirrored rows', () {
    final walls = makeBomberBoard(42, mapId: 1)['walls'] as Map;
    int inner(int y) =>
        [2, 4, 6, 8].where((x) => walls.containsKey(cellKey(x, y))).length;
    expect([2, 4, 6, 8, 10].map(inner), [4, 0, 4, 0, 4]);
  });

  test('Fixed arrows are at least 48 wide in the space of a phone', () {
    for (final size in const [Size(184, 148), Size(230, 220), Size(110, 300)]) {
      expect(
        BomberJoystick.arrowSize(size),
        greaterThanOrEqualTo(48),
        reason: '$size',
      );
    }
  });

  for (final (size, scale) in menuProfiles) {
    testWidgets('Waiting counts, lets practise and offers a rematch at '
        '$size x$scale', (t) async {
      final store = await prepareMenu(t, size, scale);
      addTearDown(store.dispose);
      final sim = BomberSimulation.network('me');
      late _Link link;
      await t.pumpWidget(
        MaterialApp(
          home: BomberGameScreen(
            store: store,
            sim: sim,
            room: 'room',
            connect: (id, s) => link = _Link(id, s),
          ),
        ),
      );
      sim.receive({
        'state': _state('waiting', age: 23000),
        'members': {'me': _members['me']},
      });
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      final waited = t.widget<Text>(
        find.byKey(const ValueKey('bomber-waited')),
      );
      expect(waited.data, matches(r'Llevas 2[34]s de 60'));
      await waveShot(t, 'bomber-wait-${size.width.toInt()}');

      final practise = find.text('Practicar contra la IA');
      await t.ensureVisible(practise);
      await t.pump();
      await t.tap(practise);
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(find.byType(BomberGameScreen), findsOneWidget); // The AI match.
      expect(find.byKey(const ValueKey('bomber-waited')), findsNothing);
      // A rival appears: back to the real match by itself.
      sim.receive({'state': _state('ready', rival: true), 'members': _members});
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(find.text('Preparando la arena'), findsOneWidget);

      final now = DateTime.now().millisecondsSinceEpoch;
      final playing = _state('playing', rival: true)..['startsAt'] = now - 5000;
      (playing['players'] as Map)['me'] = {
        ...kittenStats(),
        'paw': true,
        'boxUntil': now + 3500,
        'shieldUntil': now + 4500,
      };
      sim.receive({'state': playing});
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(find.text(' Lista'), findsOneWidget);
      expect(find.text(' 4 s'), findsOneWidget);
      expect(find.text(' 5 s'), findsOneWidget);
      await waveShot(t, 'bomber-play-${size.width.toInt()}');

      sim.receive({
        'state': {
          ...playing,
          'status': 'finished',
          'result': {'winner': 'you', 'at': now},
        },
      });
      for (var i = 0; i < 40; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(find.text('Pedir revancha'), findsOneWidget);
      link.rematch.value = true;
      await t.pump();
      expect(find.text('Dos quiere la revancha'), findsOneWidget);
      expect(find.text('Aceptar revancha'), findsOneWidget);
      await waveShot(t, 'bomber-end-${size.width.toInt()}');
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });
  }

  testWidgets('A refused invitation says so', (t) async {
    final store = await prepareMenu(t, const Size(390, 844), 1);
    addTearDown(store.dispose);
    final sim = BomberSimulation.network('me');
    await t.pumpWidget(
      MaterialApp(
        home: BomberGameScreen(
          store: store,
          sim: sim,
          room: 'room',
          connect: _Link.new,
        ),
      ),
    );
    sim.receive({
      'state': {
        ..._state('abandoned'),
        'declined': true,
        'result': {'winner': 'draw'},
      },
      'members': {'me': _members['me']},
    });
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Ahora no puede jugar'), findsOneWidget);
    expect(find.text('Pedir revancha'), findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('A computer shows its keys and Esc opens the options', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      final store = await prepareMenu(t, const Size(390, 844), 1);
      await t.pumpWidget(
        MaterialApp(
          home: BomberGameScreen(
            store: store,
            sim: BomberSimulation.training(),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 50));
      expect(find.textContaining('Espacio: bomba'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Partida en pausa'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      store.dispose();
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
