import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/marus_zombies/mz_catalog.dart';
import 'package:nuestro_rincon/marus_zombies/mz_game_screen.dart';
import 'package:nuestro_rincon/marus_zombies/mz_levels.dart';
import 'package:nuestro_rincon/marus_zombies/mz_painter.dart';
import 'package:nuestro_rincon/marus_zombies/mz_progress.dart';
import 'package:nuestro_rincon/marus_zombies/mz_simulation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../wave_two_shots.dart';

MzSimulation quiet(int id) => MzSimulation(MzLevel(id), deck: MzCat.values)
  ..catnip = 9999
  ..spawnIndex = MzLevel(id).spawns.length;

Future<(MzSimulation, MzProgress)> open(
  WidgetTester t,
  MzSimulation sim, {
  Size size = const Size(900, 500),
  double scale = 1,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({
    MzProgress.key: jsonEncode({
      'stars': {for (var i = 0; i < 5; i++) '$i': 3},
    }),
  });
  final progress = MzProgress(await SharedPreferences.getInstance());
  await t.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          disableAnimations: true,
        ),
        child: child!,
      ),
      home: MzGameScreen(sim: sim, progress: progress),
    ),
  );
  await t.pump();
  return (sim, progress);
}

Future<void> tapCell(WidgetTester t, int row, int col) async {
  final box = t.getRect(find.byKey(const ValueKey('mz-board')));
  final g = MzBoardGeometry(box.size);
  await t.tapAt(box.topLeft + g.point(row, col + .5));
  await t.pump(const Duration(milliseconds: 20));
}

void main() {
  test('Lightning reaches the next rows when its own is empty', () {
    for (final row in [1, 2, 3]) {
      final sim = quiet(39)..place(MzCat.lightning, 2, 1);
      sim.spawn(MzEnemy.common, row, x: 4);
      final invader = sim.invaders.single;
      final before = invader.hp;
      sim.advance(1);
      expect(invader.hp, lessThan(before), reason: 'row $row');
    }
    final far = quiet(39)..place(MzCat.lightning, 0, 1);
    far.spawn(MzEnemy.common, 3, x: 4);
    final hp = far.invaders.single.hp;
    far.advance(1);
    expect(far.invaders.single.hp, hp);
  });

  test('Each cemetery mission has its own three tombs', () {
    final seen = <String>{};
    for (var id = 50; id < 60; id++) {
      final cells = MzSimulation(MzLevel(id)).tombs.keys.toList()..sort();
      expect(cells, hasLength(3));
      expect(cells.map((c) => c % 9).toSet().length, greaterThan(1));
      expect(cells.every((c) => c % 9 >= 4 && c % 9 <= 7), isTrue);
      seen.add('$cells');
    }
    expect(seen, hasLength(10));
  });

  test('There is water to push into from the first pirate mission', () {
    for (var id = 20; id < 30; id++) {
      final sim = MzSimulation(MzLevel(id));
      final wet = [
        for (final row in [1, 3])
          if (sim.water(row, 6)) row,
      ];
      expect(wet, id < 23 ? hasLength(1) : isEmpty, reason: 'level $id');
      if (wet.isEmpty) continue;
      sim.spawn(MzEnemy.bucket, wet.single, x: 5.8);
      sim.push(sim.invaders.single, 1.5);
      expect(sim.invaders.single.alive, isFalse);
    }
  });

  test('The daily challenge lends the cat of its own world', () {
    for (final (id, cat) in [
      (5, MzCat.boomerang),
      (55, MzCat.boomerang),
      (15, MzCat.boomerang),
      (25, MzCat.spring),
      (35, MzCat.lightning),
      (45, MzCat.laser),
    ]) {
      expect(MzLevel(id, mode: MzMode.challenge).allowed.last, cat);
    }
  });

  testWidgets('In the West a cart moves with two taps', (t) async {
    final (sim, _) = await open(t, MzSimulation(const MzLevel(35)));
    expect(sim.carts, {1, 19, 37});
    await tapCell(t, 2, 1);
    await tapCell(t, 3, 1);
    expect(sim.carts, {1, 28, 37});
    // The tool lets go by itself: another cart needs its own first tap.
    await tapCell(t, 1, 1);
    expect(sim.carts, {1, 28, 37});
    expect(find.byTooltip('Pausar'), findsOneWidget);
    expect(find.byTooltip('Pausa y menú'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  for (final (size, scale) in [
    (const Size(320, 640), 2.0),
    (const Size(390, 844), 1.0),
  ]) {
    testWidgets('Powers show cookies and their wait at $size x$scale', (
      t,
    ) async {
      final (sim, progress) = await open(
        t,
        MzSimulation(const MzLevel(15)),
        size: size,
        scale: scale,
      );
      final powers = find.byTooltip('Poderes');
      await t.ensureVisible(powers);
      await t.pump();
      await t.tap(powers);
      await t.pump();
      await t.pump(const Duration(milliseconds: 60));
      expect(find.text('Tienes ${progress.cookies}'), findsOneWidget);
      sim.powerReady.fillRange(0, sim.powerReady.length, sim.time + 12.4);
      sim.freePowers[0] = 1;
      await t.pump(const Duration(milliseconds: 120));
      await t.pump(const Duration(milliseconds: 120));
      await waveShot(t, 'mz-${size.width.toInt()}');
      expect(find.byKey(const ValueKey('mz-powers')), findsOneWidget);
      expect(find.textContaining('Pellizco · 1'), findsOneWidget);
      expect(find.textContaining(' s'), findsWidgets);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('The next mission keeps the six chosen cards', (t) async {
    final deck = MzCat.values.take(6).toList();
    final sim = MzSimulation(const MzLevel(5), deck: deck);
    await open(t, sim);
    sim
      ..spawnIndex = sim.schedule.length
      ..kills = 1;
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 100));
      if (find.text('Siguiente nivel').evaluate().isNotEmpty) break;
      final go = find.text('Continuar');
      if (go.evaluate().isNotEmpty) {
        await t.ensureVisible(go.first);
        await t.tap(go.first, warnIfMissed: false);
      }
    }
    final next = find.text('Siguiente nivel');
    await t.ensureVisible(next);
    await t.tap(next);
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
    for (final cat in deck) {
      expect(find.byKey(ValueKey('mz-card-${cat.name}')), findsOneWidget);
    }
    expect(find.textContaining('Tu equipo está completo'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
