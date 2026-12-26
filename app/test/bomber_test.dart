import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:nuestro_rincon/bomber/bomber_simulation.dart';
import 'package:nuestro_rincon/bomber/bomber_screen.dart';

void main() {
  testWidgets('Leaving the app releases the joystick until a new touch', (
    tester,
  ) async {
    var input = Offset.zero;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: BomberJoystick(
            onChanged: (v) => input = v,
            color: Colors.teal,
          ),
        ),
      ),
    );
    final stick = find.byKey(const ValueKey('bomber-joystick'));
    final finger = await tester.startGesture(tester.getCenter(stick));
    await finger.moveBy(const Offset(32, 0));
    expect(input.dx, greaterThan(.5));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(input, Offset.zero);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await finger.moveBy(const Offset(1, 0));
    expect(input, Offset.zero);
    await finger.cancel();
    final next = await tester.startGesture(tester.getCenter(stick));
    await next.moveBy(const Offset(0, -30));
    expect(input.dy, lessThan(-.5));
    await next.up();
    expect(input, Offset.zero);
    await tester.pumpWidget(const SizedBox());
  });
  test('Offline fire keeps the scheduled expiry after a late frame', () {
    final sim = BomberSimulation.training(now: 0)..now = 2000;
    sim.state['startsAt'] = 0;
    sim.state['bombs'] = {
      'late': {
        'owner': 'maru',
        'x': 1,
        'y': 11,
        'range': 2,
        'createdAt': 0,
        'explodeAt': 1000,
      },
    };
    sim.resolve(2000);
    expect(objectMap(sim.events['late'])['at'], 1000);
    expect(objectMap(sim.events['late'])['until'], 1650);
    expect(sim.alive('maru'), isTrue);
    sim.dispose();
  });
  test('A delayed bomb lets a partially overlapping cat escape', () {
    final sim = BomberSimulation.network('maru');
    final training = BomberSimulation.training(now: 0);
    training.state['board'] = training.board..['crates'] = <String, dynamic>{};
    training.state['bombs'] = {
      'delayed': {
        'owner': 'maru',
        'x': 1,
        'y': 11,
        'range': 2,
        'createdAt': 4000,
        'explodeAt': 6800,
      },
    };
    sim.positions['maru'] = const Offset(2.1, 11.5);
    sim.now = 4000;
    sim.receive({'state': training.state});
    for (var i = 0; i < 10; i++) {
      sim.move('maru', const Offset(1, 0), .02);
    }
    expect(sim.local.dx, greaterThan(2.22));
    for (var i = 0; i < 20; i++) {
      sim.move('maru', const Offset(-1, 0), .02);
    }
    expect(sim.local.dx, greaterThanOrEqualTo(2.22));
    sim.dispose();
    training.dispose();
  });
  test('Spawn coins are reachable and collected once', () {
    final sim = BomberSimulation.training(now: 0);
    expect(sim.columns, 11);
    expect(sim.rows, 13);
    // Not on the square where the cat starts: that one paid without a step.
    expect(sim.coinCells, isNot(contains('1_11')));
    expect(sim.coinCells, contains('2_11'));
    expect(sim.coinCells, contains('1_10'));
    sim.tick(.01, 4000);
    expect(sim.coins, 0);
    sim.positions['maru'] = const Offset(2.5, 11.5);
    sim.tick(.01, 4005);
    expect(sim.coins, 5);
    sim.tick(.01, 4010);
    expect(sim.coins, 5);
    expect(sim.coinCells, isNot(contains('2_11')));
    sim.dispose();
  });
  test('four arena boards agree with the server deterministic sample', () {
    final layouts = <String>{};
    for (var i = 0; i < 4; i++) {
      final b = makeBomberBoard(42, mapId: i);
      layouts.add('${b['walls']} ${b['crates']}');
      expect(objectMap(b['walls']).containsKey('1_11'), false);
      expect(objectMap(b['crates']).containsKey('1_10'), false);
    }
    expect(layouts.length, 4);
    expect(bomberHash(42, 3, 7), 1943568628);
  });
  test('diagonal movement is normalized and cannot cross solid cells', () {
    final sim = BomberSimulation.training(now: 0)..now = 4000;
    final before = sim.local;
    sim.move('maru', const Offset(1, -1), .1);
    expect((sim.local - before).distance, lessThanOrEqualTo(.26001));
    for (var i = 0; i < 100; i++) {
      sim.move('maru', const Offset(-1, 0), .02);
    }
    expect(sim.local.dx, greaterThanOrEqualTo(1.22));
    sim.dispose();
  });
  test('a bomb lets its owner escape but prevents walking back onto it', () {
    final sim = BomberSimulation.training(now: 0)..now = 4000;
    expect(sim.place('maru'), true);
    for (var i = 0; i < 25; i++) {
      sim.move('maru', const Offset(1, 0), .02);
    }
    expect(sim.local.dx, greaterThan(2));
    for (var i = 0; i < 25; i++) {
      sim.move('maru', const Offset(-1, 0), .02);
    }
    expect(sim.local.dx, greaterThanOrEqualTo(2.22));
    sim.dispose();
  });
  test('AI breaks a crate and moves out of its own explosion', () {
    final sim = BomberSimulation.training(now: 0);
    final start = sim.positions['lady']!;
    var placed = 0;
    sim.onEffect = (e) {
      if (e == 'place') placed++;
    };
    for (var t = 3000; t <= 10000 && !sim.finished; t += 20) {
      sim.tick(.02, t);
    }
    expect(placed, greaterThan(0));
    expect(sim.positions['lady'], isNot(start));
    expect(sim.alive('lady'), true);
    sim.dispose();
  });
  test('box expiration exits the current crate without teleporting', () {
    final sim = BomberSimulation.training(now: 0)..now = 3990;
    sim.state['board'] = sim.board..['crates'] = {'1_11': true};
    sim.state['players'] = sim.players
      ..['maru'] = {...sim.stats('maru'), 'boxUntil': 4000};
    sim.input = const Offset(1, 0);
    var before = sim.local;
    for (var t = 4010; t < 4800; t += 20) {
      sim.tick(.02, t);
      expect((sim.local - before).distance, lessThanOrEqualTo(.06));
      before = sim.local;
    }
    expect(sim.local.dx, greaterThan(2.22));
    sim.dispose();
  });
  testWidgets('small phone allows simultaneous joystick and bomb touches', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sim = BomberSimulation.training(
      now: DateTime.now().millisecondsSinceEpoch - 4000,
    );
    SharedPreferences.setMockInitialValues({});
    final store = GameStore(await SharedPreferences.getInstance());
    await tester.pumpWidget(
      MaterialApp(
        home: BomberGameScreen(sim: sim, store: store),
      ),
    );
    final joystick = find.byKey(const ValueKey('bomber-joystick'));
    final drag = await tester.startGesture(
      tester.getCenter(joystick),
      pointer: 1,
    );
    await drag.moveBy(const Offset(32, 0));
    await tester.pump(const Duration(milliseconds: 20));
    expect(sim.input.dx, greaterThan(.5));
    final tap = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('bomber-bomb'))),
      pointer: 2,
    );
    await tester.pump();
    expect(sim.bombs.length, 1);
    expect(sim.input.dx, greaterThan(.5));
    await tap.up();
    await drag.cancel();
    expect(sim.input, Offset.zero);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
