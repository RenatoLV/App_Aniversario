import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/achievements.dart';
import 'package:nuestro_rincon/cat_character.dart';
import 'package:nuestro_rincon/daily_goals.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

DateTime _dayWith(DailyGoal goal) {
  for (var i = 0; ; i++) {
    final day = DateTime(2026, 12, 1 + i, 12);
    if (DailyGoal.of(DailyGoal.dayOf(day)).contains(goal)) return day;
  }
}

Future<GameStore> _open([Map<String, Object> saved = const {}]) async {
  SharedPreferences.setMockInitialValues(saved);
  return GameStore(await SharedPreferences.getInstance());
}

void main() {
  setUpAll(() => GameStore.dailyGoalsEnabled = true);
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Three goals of different places, none repeated the next day', () {
    final seen = <DailyGoal>{};
    for (var day = 20000; day < 20010; day++) {
      final today = DailyGoal.of(day);
      expect(today.map((g) => g.place).toSet(), hasLength(3));
      expect(
        today.toSet().intersection(DailyGoal.of(day + 1).toSet()),
        isEmpty,
      );
      seen.addAll(today);
    }
    expect(seen, DailyGoal.values.toSet());
  });

  test(
    'A goal pays once, survives closing the app and restarts daily',
    () async {
      final store = await _open();
      var now = _dayWith(DailyGoal.goals);
      store.clock = () => now;
      final before = store.coins;
      for (var i = 1; i <= 4; i++) {
        await store.recordFootballGoal('goal:a:$i', i);
      }
      expect(store.daily.done(DailyGoal.goals), 4);
      expect(store.coins, before + 4 * 25);

      final again = GameStore(store.prefs)..clock = () => now;
      expect(again.daily.done(DailyGoal.goals), 4);
      await again.recordFootballGoal('goal:a:5', 5);
      expect(again.coins, before + 5 * 25 + DailyGoal.coins);
      expect(again.takeNews(), ['Misión: ${DailyGoal.goals.title}']);
      expect(again.takeNews(), isEmpty);
      await again.recordFootballGoal('goal:a:6', 6);
      expect(again.coins, before + 6 * 25 + DailyGoal.coins);

      now = now.add(const Duration(days: 1));
      expect(again.daily.completed, 0);
      store.dispose();
      again.dispose();
    },
  );

  test('Finishing the three adds the bonus a single time', () {
    final day = DailyGoal.dayOf(DateTime(2026, 12, 26));
    var earned = 0;
    final progress = DailyProgress(day);
    for (final goal in DailyGoal.of(day)) {
      earned += progress.add(goal, goal.target + 50);
      earned += progress.add(goal, 1);
    }
    expect(earned, 3 * DailyGoal.coins + DailyGoal.allCoins);
    final restored = DailyProgress.fromJson(
      jsonDecode(jsonEncode(progress.toJson())),
    )!;
    expect(restored.completed, 3);
    expect(restored.allPaid, isTrue);
    expect(DailyProgress.fromJson({'day': 'x'}), isNull);
  });

  test('Every game counts for its own goal', () async {
    Future<void> check(
      DailyGoal goal,
      int expected,
      Future<void> Function(GameStore) act,
    ) async {
      final store = await _open();
      final now = _dayWith(goal);
      store
        ..coins = 1000
        ..clock = () => now;
      await act(store);
      expect(store.daily.done(goal), expected, reason: goal.name);
      store.dispose();
    }

    await check(DailyGoal.pets, 1, (s) => s.catCare.pet(CatKind.maru));
    await check(DailyGoal.words, 1, (s) => s.rewardWordle('r'));
    await check(
      DailyGoal.waves,
      1,
      (s) => s.collectLeapCoins(25, goal: DailyGoal.waves, steps: 1),
    );
    await check(
      DailyGoal.climb,
      7,
      (s) => s.collectLeapCoins(7, goal: DailyGoal.climb),
    );
    await check(
      DailyGoal.blasts,
      3,
      (s) => s.rewardSweet('b', blasts: 3, won: false),
    );
    await check(DailyGoal.zombies, 4, (s) => s.rewardMarusCoins(8, defeats: 4));
    await check(
      DailyGoal.arena,
      1,
      (s) => s.rewardBomber('m', coins: 0, won: true),
    );
    await check(DailyGoal.packs, 1, (s) async {
      s.openPack(opener: CatKind.lady);
      await s.save();
    });
  });

  test('Old progress collects its new prizes once', () async {
    final store = await _open({
      'rincon.v1': jsonEncode({
        'coins': 10,
        'best': 1200,
        'footballGoals': 120,
        'gameRewards': ['achievement:sweet:5'],
      }),
      'sweet.v1': jsonEncode({'level': 3, 'highest': 6}),
      'wordle.v1': jsonEncode({'wins': 12}),
      'marusZombies.v1': 'dañado',
    });
    await store.settleAchievements();
    // 300 blocks + 800 football + 500 words; Candy 5 was already paid.
    expect(store.coins, 10 + 300 + 800 + 500);
    expect(store.takeNews(), hasLength(3));
    await store.settleAchievements();
    expect(store.coins, 1610);
    store.dispose();
  });

  test('Every achievement has a prize and a way to measure it', () async {
    expect(
      Achievement.all.map((a) => a.id).toSet(),
      GameStore.achievementRewards.keys.toSet(),
    );
    final store = await _open();
    final records = Achievement.recordsOf(store);
    for (final goal in Achievement.all) {
      expect(goal.progress(store, records), lessThan(goal.target));
    }
    store.dispose();
  });

  test('Recycling keeps the best copy and every foil', () async {
    final store = await _open({
      'rincon.v1': jsonEncode({
        'coins': 0,
        'cards': {'10': 6, '11': 1},
        'cardVariants': {
          '10:common:normal': 3,
          '10:common:gold': 1,
          '10:epic:normal': 2,
          '11:rare:normal': 1,
        },
      }),
    });
    final extras = store.recyclable;
    expect(extras, {'10:common:normal': 3, '10:epic:normal': 1});
    expect(GameStore.recycleValue(extras), 3 * 3 + 12);
    expect(await store.recycle({...extras, '11:rare:normal': 5}), 21);
    expect(store.cardVariants, {
      '10:common:gold': 1,
      '10:epic:normal': 1,
      '11:rare:normal': 1,
    });
    expect(store.cards, {10: 2, 11: 1});
    expect(store.rarities[10], CardRarity.epic);
    expect(await store.recycle(extras), 0);
    final again = GameStore(store.prefs);
    expect(again.coins, 21);
    expect(again.cards, store.cards);
    store.dispose();
    again.dispose();
  });

  test('Opening packs to recycle them always loses coins', () async {
    final store = await _open();
    final random = Random(7);
    // The cheapest price possible, against copies that are all spare.
    for (final id in anniversaryCollectionCards) {
      store.cards[id] = 1;
      store.cardVariants['$id:celestial:gold'] = 1;
    }
    var spent = 0;
    for (var i = 0; i < 6000; i++) {
      store
        ..coins = 20
        ..lastDiscountPackDay = null;
      store.openPack(opener: CatKind.maru, random: random);
      spent += 20;
    }
    expect(GameStore.recycleValue(store.recyclable), lessThan(spent * .8));
    store.dispose();
  });
}
