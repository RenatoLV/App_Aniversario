import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_game.dart';

/// Sweeps from side to side shooting, until [level] ends.
({int cans, double powered}) sweep(int seed, int level) {
  final game = SpaceInvadersGame(seed: seed, startingLevel: level);
  final cans = <SpacePowerDrop>{};
  var dir = 1.0, powered = 0, frames = 0;
  while (!game.over && game.level == level && frames < 60 * 120) {
    if (game.playerX > 320) dir = -1;
    if (game.playerX < 40) dir = 1;
    game
      ..lives = 3
      ..step(1 / 60, moveInput: dir, firing: true)
      ..pendingEvents.clear();
    cans.addAll(game.drops);
    if (game.weaponTimer > 0 || game.duoActive) powered++;
    frames++;
  }
  return (cans: cans.length, powered: powered / frames);
}

void main() {
  test('Powers are a treat in level 1, not the normal state', () {
    const runs = 20;
    var cans = 0, powered = 0.0;
    for (var seed = 0; seed < runs; seed++) {
      final run = sweep(seed * 37 + 5, 1);
      cans += run.cans;
      powered += run.powered;
    }
    expect(cans / runs, inInclusiveRange(3, 9)); // It used to be 14.
    expect(powered / runs, lessThan(.38)); // It used to be about 60 %.
  });

  // It used to land in 15 s from level 4 on, even with every heart left.
  test('A wide formation does not land in a few seconds', () {
    for (var level = 1; level <= 5; level++) {
      final game = SpaceInvadersGame(seed: 3, startingLevel: level);
      final left = game.enemies.map((e) => e.baseX).reduce(math.min);
      final right = game.enemies.map((e) => e.baseX).reduce(math.max);
      // Only the two outer columns are left, which is when it hurried most.
      game.enemies.removeWhere(
        (e) => !e.isFormation || (e.baseX != left && e.baseX != right),
      );
      var seconds = 0.0;
      while (!game.over && seconds < 90) {
        game
          ..lives = 3
          ..step(1 / 60);
        seconds += 1 / 60;
      }
      expect(seconds, greaterThan(24), reason: 'level $level');
    }
  });

  test('Bunkers are repaired between levels, not between waves', () {
    final game = SpaceInvadersGame(seed: 3);
    game.bunkers.first.hp = 1;
    game.spawnStage(1, 2);
    expect(game.bunkers.first.hp, 1);
    game.startLevel(2);
    expect(game.bunkers.first.hp, 2);
  });

  test('Standing still under a bunker is not safe', () {
    var hits = 0;
    for (var seed = 0; seed < 20; seed++) {
      final game = SpaceInvadersGame(seed: seed)..skipEntrances();
      for (var i = 0; i < 60 * 25 && !game.over; i++) {
        game.step(1 / 60);
        hits += game.pendingEvents.where((e) => e == SpaceEvent.hurt).length;
        game
          ..lives = 3
          ..pendingEvents.clear();
      }
    }
    expect(hits / 20, greaterThan(1));
  });

  test('Every boss comes with supplies: when it lands and when it rages', () {
    final game = SpaceInvadersGame(seed: 3)..spawnStage(1, 3);
    while (game.bossIntro > 0) {
      game.step(1 / 60);
    }
    expect(game.drops.single.type, SpacePowerType.shield);
    game.drops.clear();
    final boss = game.activeBoss!..hp = game.activeBoss!.maxHp ~/ 2 + 1;
    game
      ..playerX = boss.x
      ..bullets.add(
        SpaceBullet(x: boss.x, y: boss.y, vx: 0, vy: -1, fromPlayer: true),
      )
      ..step(1 / 60);
    expect(game.bossRage, greaterThan(0));
    expect(game.drops.single.type, isNot(SpacePowerType.shield));
  });
}
