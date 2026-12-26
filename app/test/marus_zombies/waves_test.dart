import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/marus_zombies/mz_catalog.dart';
import 'package:nuestro_rincon/marus_zombies/mz_levels.dart';
import 'package:nuestro_rincon/marus_zombies/mz_models.dart';
import 'package:nuestro_rincon/marus_zombies/mz_painter.dart';
import 'package:nuestro_rincon/marus_zombies/mz_simulation.dart';

MzSimulation quiet([int id = 9]) =>
    MzSimulation(MzLevel(id))..spawnIndex = MzLevel(id).spawns.length;

void main() {
  test('Every mission grows in ordered waves and ends with a huge one', () {
    for (final level in mzCampaign) {
      final spawns = level.spawns;
      expect(spawns.map((s) => s.wave).toSet().length, greaterThan(3));
      for (var i = 1; i < spawns.length; i++) {
        expect(spawns[i].wave, greaterThanOrEqualTo(spawns[i - 1].wave));
      }
      expect(level.id == 0 || level.hugeWave(level.waveCount), isTrue);
      expect(
        spawns.any((s) => s.kind == MzEnemy.giant),
        level.hasGiant,
        reason: level.title,
      );
      expect(spawns.any((s) => s.kind == MzEnemy.imp), isFalse);
    }
  });

  test('A clean garden brings the next wave sooner, but not a huge one', () {
    final sim = MzSimulation(const MzLevel(9));
    final second = sim.schedule.firstWhere((s) => s.wave == 2).time;
    sim.advance(sim.schedule.first.time + .1);
    while (sim.schedule[sim.spawnIndex].wave == 1) {
      sim.advance(.5);
    }
    sim.advance(5);
    for (final e in sim.invaders) {
      sim.hit(e, 5000);
    }
    sim.advance(4);
    expect(sim.rush, greaterThan(0));
    expect(sim.time, lessThan(second));
    expect(sim.currentWave, 2);
    final copy = MzSimulation.fromJson(sim.toJson());
    expect(copy.clock, closeTo(sim.clock, 1e-9));
  });

  test('Without her paper, the reader runs', () {
    final sim = quiet();
    sim
      ..spawn(MzEnemy.paper, 1, x: 8)
      ..spawn(MzEnemy.paper, 3, x: 8);
    sim.hit(sim.invaders.first, MzEnemy.paper.protection);
    sim.advance(3);
    final [furious, calm] = sim.invaders;
    expect(8 - furious.x, greaterThan((8 - calm.x) * 1.5));
  });

  test('The giant crushes a cat and throws its little one once', () {
    final sim = quiet();
    sim.defenders.add(MzDefender(900, MzCat.launcher, 2, 5));
    sim.spawn(MzEnemy.giant, 2, x: 6);
    sim.advance(4);
    expect(sim.at(2, 5), isNull);
    final giant = sim.invaders.first;
    sim.hit(giant, giant.hp * .6);
    sim.advance(1);
    expect(sim.invaders.where((e) => e.kind == MzEnemy.imp).length, 1);
    expect(giant.thrown, isTrue);
    sim.hit(giant, 50);
    sim.advance(1);
    expect(sim.invaders.where((e) => e.kind == MzEnemy.imp).length, 1);
  });

  test('Swipe pushes its row only; a new Roomba needs an empty dock', () {
    final sim = quiet();
    sim
      ..spawn(MzEnemy.bucket, 2, x: 4)
      ..spawn(MzEnemy.bucket, 3, x: 4);
    expect(sim.human(MzPower.toss, 1, 4), isFalse);
    expect(sim.human(MzPower.toss, 2, 4), isTrue);
    expect(sim.invaders.first.x, greaterThan(6));
    expect(sim.invaders.last.x, 4);
    expect(sim.human(MzPower.toss, 2, 4), isFalse); // Recharging.
    // Every power waits on its own.
    expect(sim.human(MzPower.mower, 0, 1), isFalse);
    sim.roombas[0] = false;
    expect(sim.human(MzPower.mower, 0, 1), isTrue);
    expect(sim.roombas[0], isTrue);
  });

  test('A save from before the new powers still opens', () {
    final sim = MzSimulation(const MzLevel(9))..advance(3);
    final old = Map<String, dynamic>.from(sim.toJson())
      ..remove('powers')
      ..remove('rush')
      ..['human'] = 9.0
      ..['freePowers'] = [1, 0, 2];
    final copy = MzSimulation.fromJson(old);
    expect(copy.freePowers, [1, 0, 2, 0, 0]);
    expect(copy.rush, 0);
    expect(copy.powerReady.first, 9);
  });

  test('Tiles stay usable on every screen', () {
    for (final size in const [
      Size(300, 330),
      Size(370, 560),
      Size(604, 320),
      Size(1100, 640),
    ]) {
      final g = MzBoardGeometry(size);
      expect(g.ch / g.cw, lessThan(1.75), reason: '$size');
      expect(g.board.right, lessThanOrEqualTo(size.width));
      expect(g.cell(g.point(4, 8.5)), (4, 8));
      expect(g.cell(g.point(0, .5)), (0, 0));
    }
  });
}
