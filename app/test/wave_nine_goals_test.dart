import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/achievements.dart';
import 'package:nuestro_rincon/lucky_palace/lucky_prizes.dart';
import 'package:nuestro_rincon/maruversary.dart';
import 'package:nuestro_rincon/marus_zombies/mz_catalog.dart';
import 'package:nuestro_rincon/marus_zombies/mz_levels.dart';
import 'package:nuestro_rincon/marus_zombies/mz_models.dart';
import 'package:nuestro_rincon/marus_zombies/mz_simulation.dart';
import 'package:nuestro_rincon/marus_zombies/mz_threat_feedback.dart';
import 'package:nuestro_rincon/match3.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_screen.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:nuestro_rincon/sweet_levels.dart';
import 'package:shared_preferences/shared_preferences.dart';

Achievement goal(String id) => Achievement.all.singleWhere((a) => a.id == id);

void main() {
  Future<GameStore> storeWith([Map<String, Object> saved = const {}]) async {
    SharedPreferences.setMockInitialValues(saved);
    return GameStore(await SharedPreferences.getInstance());
  }

  group('Achievements', () {
    test('Ascenso and the campaign show how far they are', () async {
      final store = await storeWith({'space.unlocked': 4});
      final leap = goal('leap:1');
      expect(leap.target, greaterThan(100));
      expect(leap.progress(store, {'ascenso-maruzon': 50}), 50);
      final campaign = goal('space:campaign');
      expect((campaign.progress(store, {}), campaign.target), (3, 5));
      store.dispose();
    });

    test('The notebook and the last boss come from their saves', () async {
      final store = await storeWith({
        'wordle.v1': '{"notebook":["PALTA","CACHO"]}',
        'marusZombies.v1': '{"stars":{"49":2}}',
      });
      expect(goal('wordlady:notebook15').progress(store, {}), 2);
      expect(goal('zombies:boss').progress(store, {}), 1);
      store.dispose();
    });

    test('Broken saves count as nothing', () async {
      final store = await storeWith({
        'wordle.v1': '{',
        'marusZombies.v1': '[1]',
      });
      expect((store.chileanWords, store.zombieStars(49)), (0, 0));
      store.dispose();
    });
  });

  test('Casino pieces reach the casita and pay no coins', () async {
    final store = await storeWith();
    final coins = store.coins;
    final prize = luckyPrizes.singleWhere((p) => p.decorId == 'lucky777');
    await store.deliverCasinoPrize(prize.id);
    expect(store.catCare.ownsDecor('lucky777'), isTrue);
    expect(store.coins, coins);
    store.dispose();
  });

  test('Each year together has its own candle and gift', () async {
    expect(maruversaryNumber(DateTime(2025, 11, 21)), 1);
    expect(maruversaryNumber(DateTime(2026, 9, 21)), 11);
    expect(maruversaryNumber(DateTime(2026, 10, 21)), 1);
    expect(maruversaryNumber(DateTime(2026, 11, 21)), 13);
    expect(maruversaryNumber(DateTime(2027, 10, 21)), 2);
    final store = await storeWith();
    final before = store.coins;
    await store.claimMaruversaryGift();
    await store.claimMaruversaryGift();
    await store.claimMaruversaryGift(2);
    expect(store.coins, before + 2400);
    store.dispose();
  });

  testWidgets('Sin fin opens only after the campaign', (t) async {
    final store = await storeWith({'space.unlocked': 5});
    Future<void> open() async {
      await t.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: SpaceInvadersScreen(store: store),
        ),
      );
      await t.pump(const Duration(milliseconds: 300));
    }

    await open();
    expect(find.byKey(const ValueKey('space-endless')), findsNothing);
    await store.unlockAchievement(GameStore.spaceCampaignAchievement);
    await open();
    final chip = find.byKey(const ValueKey('space-endless'));
    await t.ensureVisible(chip);
    await t.pump();
    await t.tap(chip);
    await t.pump();
    expect(find.textContaining('parte en el nivel 6'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    store.dispose();
  });

  group('Marus vs Zombies', () {
    test('The full moon opens only the stones left standing', () {
      final s = MzSimulation(const MzLevel(57))..time = 80;
      s.worldTimer = .01;
      s.advance(.05);
      final moon = s.warnings.where((w) => w.type == 'moon').toList();
      expect(moon, hasLength(2));
      expect(moon.first.at - s.time, greaterThan(3.9));
      s.tombs.remove(moon.first.row * 9 + moon.first.col);
      final before = s.invaders.where((e) => e.kind == MzEnemy.ghost).length;
      s.advance(4.1);
      expect(
        s.invaders.where((e) => e.kind == MzEnemy.ghost).length,
        before + 1,
      );
    });

    test('A ghost walks through the wall and stops at the others', () {
      MzSimulation lane(MzCat cat) {
        final s = MzSimulation(const MzLevel(12))..sky = 999;
        s.defenders.add(MzDefender(800, cat, 2, 4));
        s.invaders.add(MzInvader(801, MzEnemy.ghost, 2, x: 5.6));
        s.advance(6);
        return s;
      }

      double x(MzSimulation s) => s.invaders.firstWhere((e) => e.id == 801).x;
      expect(x(lane(MzCat.barrier)), lessThan(4.5));
      expect(x(lane(MzCat.sunflower)), greaterThan(4.7));
    });

    test('Only a cart holds a cat on the track', () {
      final columns = <int>{};
      for (var id = 30; id < 40; id++) {
        final s = MzSimulation(MzLevel(id))..catnip = 999;
        columns.add(s.rail);
        expect(s.placementProblem(MzCat.launcher, 1, s.rail), isNotNull);
        expect(s.place(MzCat.launcher, 0, s.rail), isTrue);
        expect(s.moveCart(0, 1), isTrue);
        expect(s.at(1, s.rail)?.kind, MzCat.launcher);
      }
      expect(columns, {1, 2, 3});
    });

    test('The first five worlds close with their own giant', () {
      for (final id in [9, 59, 19, 29, 39]) {
        final s = MzSimulation(MzLevel(id));
        final threats = MzThreatFeedback(allWorlds: true)..observe(s);
        s.time = 1;
        s.spawn(MzEnemy.giant, 2);
        threats.observe(s);
        expect(threats.hasBoss, isTrue);
        expect(threats.bossHp, threats.bossMaximum);
        expect(threats.announcement(s.time), s.level.chiefName);
      }
      expect(const MzLevel(49).chief, isFalse);
      expect(const MzLevel(18).chief, isFalse);
    });

    test('Survival announces every fifth wave', () {
      final s = MzSimulation(const MzLevel(9, mode: MzMode.survival));
      final threats = MzThreatFeedback(allWorlds: true)..observe(s);
      for (var wave = 1; wave <= 5; wave++) {
        s
          ..time = wave * 30
          ..wave = wave;
        final cues = threats.observe(s);
        expect(cues.contains(MzThreatKind.wave), wave == 5);
      }
      expect(threats.announcement(s.time), contains('Oleada 5'));
    });

    test('The nodes of the future change place', () {
      final layouts = {
        for (var id = 40; id < 50; id++)
          [
            for (var cell = 0; cell < 45; cell++)
              if (MzSimulation(MzLevel(id)).node(cell ~/ 9, cell % 9) >= 0)
                cell,
          ].join(','),
      };
      expect(layouts, hasLength(3));
    });
  });

  test('Candy gives stars for the moves left and keeps them', () {
    final game = SweetGame(level: 1, seed: 5)..won = true;
    final moves = sweetLevel(1).moves;
    for (final (spare, stars) in [
      (0, 1),
      ((moves / 10).ceil(), 2),
      ((moves / 4).ceil(), 3),
    ]) {
      game.spareMoves = spare;
      expect(SweetGame.fromJson(game.toJson()).stars, stars);
    }
  });
}
