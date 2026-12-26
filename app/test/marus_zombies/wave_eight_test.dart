import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/house_day_cycle.dart';
import 'package:nuestro_rincon/marus_zombies/mz_catalog.dart';
import 'package:nuestro_rincon/marus_zombies/mz_levels.dart';
import 'package:nuestro_rincon/marus_zombies/mz_models.dart';
import 'package:nuestro_rincon/marus_zombies/mz_painter.dart';
import 'package:nuestro_rincon/marus_zombies/mz_simulation.dart';
import 'package:nuestro_rincon/patio_weather.dart';

void main() {
  test('the team follows real progress, not the mission', () {
    const early = MzLevel(2), survival = MzLevel(9, mode: MzMode.survival);
    expect(early.choices(40), containsAll([MzCat.spring, MzCat.laser]));
    expect(survival.choices(1), [MzCat.launcher, MzCat.sunflower]);
    const daily = MzLevel(7, mode: MzMode.challenge);
    expect(daily.choices(40), daily.allowed);
  });

  test('the kibble goes for the next one when its prey falls', () {
    final s = MzSimulation(const MzLevel(12))..sky = 999;
    s.invaders.addAll([
      MzInvader(900, MzEnemy.common, 2, x: 5),
      MzInvader(901, MzEnemy.cone, 2, x: 7),
    ]);
    s.projectiles.add(MzProjectile(902, 2, 1, 80, arc: true, target: 900));
    s.advance(.2);
    s.invaders.first.hp = 0;
    final before = s.invaders.last.hp + s.invaders.last.armor;
    s.advance(2);
    final cone = s.invaders.firstWhere((e) => e.id == 901);
    expect(cone.hp + cone.armor, lessThan(before));
    expect(s.projectiles, isEmpty);
  });

  test('sandstorms warn first, bring mummies and stop with the last wave', () {
    final s = MzSimulation(const MzLevel(15))..time = 80;
    s.worldTimer = .01;
    s.advance(.05);
    final storm = s.warnings.where((w) => w.type == 'sand').toList();
    expect(storm, hasLength(2));
    expect(storm.first.at - s.time, greaterThan(3.9));
    expect(s.invaders.where((e) => e.x < 9), isEmpty);

    // A suspended mission keeps the storm that was already announced.
    final back = MzSimulation.fromJson(s.toJson())..paused = false;
    final spawned = back.invaders.length;
    back.advance(4.2);
    final mummies = back.invaders
        .where((e) => e.kind == MzEnemy.mummy && e.x > 6 && e.x < 7)
        .toList();
    expect(back.invaders.length, greaterThanOrEqualTo(spawned + 2));
    expect(mummies.length, greaterThanOrEqualTo(2));
    expect(mummies.map((e) => e.row).toSet(), hasLength(2));

    final last = MzSimulation(const MzLevel(15))..time = 80;
    last.spawnIndex = last.schedule.length;
    last.worldTimer = .01;
    last.advance(.05);
    expect(last.warnings, isEmpty);

    final patio = MzSimulation(const MzLevel(5))..time = 80;
    patio.worldTimer = .01;
    patio.advance(.05);
    expect(patio.warnings, isEmpty);
  });

  test('the stars in combat are the ones paid at the end', () {
    final s = MzSimulation(const MzLevel(5));
    expect((s.roombasStar, s.objectiveStar), (true, true));
    s.roombas[2] = false;
    s.losses = 4;
    expect((s.roombasStar, s.objectiveStar), (false, false));
    s.won = true;
    expect(s.stars, 1);
  });

  test(
    'the light of the patio is only a hint, and only in the first world',
    () {
      final night = HouseLight.at(DateTime(2026, 1, 1, 23));
      final noon = HouseLight.at(DateTime(2026, 1, 1, 12));
      expect(mzPatioLight(MzWorld.patio, noon, PatioSky.clear), isNull);
      expect(mzPatioLight(MzWorld.egypt, night, PatioSky.storm), isNull);
      for (final sky in PatioSky.values) {
        final Color tint = mzPatioLight(MzWorld.patio, night, sky)!;
        expect(tint.a, inInclusiveRange(.05, .3));
      }
    },
  );
}
