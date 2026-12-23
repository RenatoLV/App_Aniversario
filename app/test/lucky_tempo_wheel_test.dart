import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/lucky_palace/data/local_lucky_repository.dart';
import 'package:nuestro_rincon/lucky_palace/data/lucky_daily_wheel.dart';
import 'package:nuestro_rincon/lucky_palace/data/lucky_database.dart';
import 'package:nuestro_rincon/lucky_palace/data/lucky_stats.dart';
import 'package:nuestro_rincon/lucky_palace/engine/lucky_engine.dart';
import 'package:nuestro_rincon/lucky_palace/lucky_tempo.dart';
import 'package:nuestro_rincon/lucky_palace/scratch/scratch_engine.dart';
import 'package:nuestro_rincon/lucky_palace/scratch/scratch_local_repository.dart';
import 'package:nuestro_rincon/lucky_palace/scratch/scratch_mask.dart';
import 'package:sembast/sembast_memory.dart';

import 'lucky_repository_test.dart' show FixedStops;

void main() {
  final engine = LuckyEngine(LuckyRules.rewardsV2);
  Iterable<LuckyRound> rounds(int count) sync* {
    final random = LuckySeededRandom(20261223);
    for (var i = 0; i < count; i++) {
      yield engine.spin(random);
    }
  }

  test('tempo is monotonic, ends exactly and never touches the round', () {
    var suspense = 0, calm = 0;
    for (final round in rounds(400)) {
      final before = round.toJson().toString();
      final tempo = LuckyTempo.forRound(round);
      var last = 0.0;
      for (var i = 0; i <= 200; i++) {
        final now = tempo.at(i / 200);
        expect(now, greaterThanOrEqualTo(last));
        last = now;
      }
      expect(tempo.at(0), 0);
      expect(tempo.at(1), 6.2);
      tempo.tensionFrom == null ? calm++ : suspense++;
      expect(round.toJson().toString(), before);
    }
    expect(suspense, greaterThan(0));
    expect(calm, greaterThan(suspense));
  });

  test('suspense only when the third Scatter is genuinely still possible', () {
    for (final round in rounds(2000)) {
      final from = LuckyTempo.tensionColumn(round);
      final columns = round.evaluation.scatterColumns;
      if (from == null) {
        expect(columns.length < 2 || columns[1] == 4, true);
      } else {
        expect(columns.where((c) => c <= from).length, 2);
        expect(from, lessThan(4));
      }
    }
  });

  test('a round without prize frees the button sooner, a big one lasts', () {
    double seconds(bool Function(LuckyRound) match) =>
        LuckyTempo.forRound(rounds(20000).firstWhere(match)).seconds;
    bool calm(LuckyRound r) => LuckyTempo.tensionColumn(r) == null;
    final empty = seconds(
      (r) => r.evaluation.total == 0 && r.grantedSpins == 0 && calm(r),
    );
    final small = seconds(
      (r) => r.evaluation.total > 0 && r.evaluation.total < 500 && calm(r),
    );
    final big = seconds((r) => r.evaluation.total >= 500 && calm(r));
    expect(empty, closeTo(3.95, 1e-9));
    expect(small, closeTo(6.2, 1e-9));
    expect(big, closeTo(7.2, 1e-9));
  });

  test('daily wheel pays once per day even with simultaneous taps', () async {
    final db = await databaseFactoryMemory.openDatabase('wheel-once');
    addTearDown(db.close);
    var day = DateTime(2026, 12, 23, 23, 59);
    final wheel = LuckyDailyWheel(
      LuckyDatabase(db),
      random: FixedStops([5]),
      now: () => day,
    );
    expect(await wheel.available(), true);
    final results = await Future.wait([wheel.spin(), wheel.spin()]);
    expect(results.whereType<LuckyWheelSpin>().single.chips, 250);
    expect(results.whereType<LuckyWheelSpin>().single.balance, 750);
    expect(await wheel.available(), false);
    day = DateTime(2026, 12, 24);
    expect(await wheel.available(), true);
    expect((await wheel.spin())!.balance, 1000);
  });

  test('an interrupted wheel neither pays nor uses the day', () async {
    final db = await databaseFactoryMemory.openDatabase('wheel-interrupted');
    addTearDown(db.close);
    final broken = LuckyDailyWheel(
      LuckyDatabase(db, beforeCommit: () async => throw StateError('corte')),
    );
    await expectLater(broken.spin(), throwsStateError);
    final wheel = LuckyDailyWheel(LuckyDatabase(db), random: FixedStops([0]));
    expect(await wheel.available(), true);
    expect((await wheel.spin())!.balance, 525);
  });

  test('stats add confirmed plays and hide a sealed ticket', () async {
    final db = await databaseFactoryMemory.openDatabase('casino-stats');
    addTearDown(db.close);
    final storage = LuckyDatabase(db);
    final slots = LocalLuckyRoundRepository(
      storage,
      random: FixedStops([14, 6, 3, 9, 10]),
    );
    await slots.execute(await slots.prepare());
    final scratch = ScratchLocalRepository(storage, random: FixedStops([5]));
    final id = await scratch.prepare('patita_suerte', 'stats');
    final ticket = await scratch.execute(id);
    var stats = await LuckyStats.load(storage);
    expect(
      (stats.spins, stats.tickets, stats.won, stats.spent),
      (1, 0, 20, 25),
    );
    expect((stats.wins, stats.net), (0, -5));
    await scratch.saveVisual(id, ScratchMask(), reveal: true);
    stats = await LuckyStats.load(storage);
    expect(stats.tickets, 1);
    expect(stats.spent, 25 + ScratchRules.cost);
    expect(stats.best, 20);
    expect(stats.won, 20 + ticket.outcome.gross);
    expect(stats.plays, 2);
  });
}
