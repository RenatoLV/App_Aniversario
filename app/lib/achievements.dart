import 'highscore_outbox.dart';
import 'leap.dart';
import 'store.dart';

/// How far a prize is. [progress] reads what the game already saves, so no
/// counter is kept twice.
class Achievement {
  const Achievement(this.id, this.place, this.target, this.progress);
  final String id, place;
  final int target;
  final int Function(GameStore store, Map<String, int> records) progress;

  String get title => GameStore.achievementRewards[id]!.$1;
  int get coins => GameStore.achievementRewards[id]!.$2;

  static int _candy(GameStore s, Map<String, int> _) => s.candyLevel;

  /// Finished levels: the campaign ends after the twentieth, not on arrival.
  static int _candyDone(GameStore s, Map<String, int> _) => s.candyLevel - 1;
  static int _leap(GameStore s, Map<String, int> records) =>
      LeapGame.zoneFor(80.0 + (records['ascenso-maruzon'] ?? 0)).index;

  static final all = <Achievement>[
    Achievement('blocks:1000', 'Block Blaster', 1000, (s, _) => s.best),
    Achievement('blocks:5000', 'Block Blaster', 5000, (s, _) => s.best),
    for (final n in [10, 50])
      Achievement('wordlady:$n', 'Wordlady', n, (_, r) => r['wordlady'] ?? 0),
    const Achievement('sweet:5', 'Candy Churu Cat', 5, _candy),
    const Achievement('sweet:10', 'Candy Churu Cat', 10, _candy),
    const Achievement('sweet:20', 'Candy Churu Cat', 20, _candyDone),
    for (var i = 1; i <= 7; i++)
      Achievement('leap:$i', 'Ascenso Maruzon', i, _leap),
    Achievement(
      GameStore.spaceCampaignAchievement,
      'Miau Invaders',
      1,
      (s, _) =>
          s.achievementUnlocked(GameStore.spaceCampaignAchievement) ? 1 : 0,
    ),
    for (final n in [30, 90])
      Achievement(
        'zombies:$n',
        'Marus vs Zombies',
        n,
        (_, r) => r['marus-zombies'] ?? 0,
      ),
    Achievement(
      'football:streak5',
      'Fútbol de patitas',
      5,
      (s, _) => s.footballBestStreak,
    ),
    Achievement(
      'football:goals100',
      'Fútbol de patitas',
      100,
      (s, _) => s.footballGoals,
    ),
    for (final n in [5, 10])
      Achievement('bomber:$n', 'Bomber Miau', n, (s, _) => s.bomberWins),
    for (final n in [50, 200])
      Achievement('cards:$n', 'Colección', n, (s, _) => s.cards.length),
    Achievement(
      'casita:wardrobe',
      'La casita',
      15,
      (s, _) => s.catCare.clothesOwned,
    ),
  ];

  /// A damaged save of one game must not hide the rest.
  static Map<String, int> recordsOf(GameStore store) =>
      HighscoreOutbox(store.prefs).safeScores;
}
