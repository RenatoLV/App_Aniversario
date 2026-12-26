import 'highscore_outbox.dart';
import 'leap.dart';
import 'store.dart';
import 'wordle.dart' show chileanWordCount;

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

  /// The same points the game shows: the climb starts at 80.
  static int _leap(GameStore s, Map<String, int> records) =>
      records['ascenso-maruzon'] ?? 0;
  static final _leapTargets = [
    LeapGame.meadowHeight,
    LeapGame.neighborhoodHeight,
    LeapGame.cityHeight,
    LeapGame.skyscraperHeight,
    LeapGame.upperSkyHeight,
    LeapGame.spaceHeight,
    LeapGame.heavenHeight,
  ];

  /// Won in the middle of a game, which is who pays it.
  static Achievement _event(String id, String place) =>
      Achievement(id, place, 1, (s, _) => s.achievementUnlocked(id) ? 1 : 0);

  static final all = <Achievement>[
    Achievement('blocks:1000', 'Block Blaster', 1000, (s, _) => s.best),
    Achievement('blocks:5000', 'Block Blaster', 5000, (s, _) => s.best),
    for (final n in [10, 50])
      Achievement('wordlady:$n', 'Wordlady', n, (_, r) => r['wordlady'] ?? 0),
    const Achievement('sweet:5', 'Candy Churu Cat', 5, _candy),
    const Achievement('sweet:10', 'Candy Churu Cat', 10, _candy),
    const Achievement('sweet:20', 'Candy Churu Cat', 20, _candyDone),
    for (final (n, words) in [
      ('15', 15),
      ('40', 40),
      ('All', chileanWordCount),
    ])
      Achievement(
        'wordlady:notebook$n',
        'Wordlady',
        words,
        (s, _) => s.chileanWords,
      ),
    for (final (i, height) in _leapTargets.indexed)
      Achievement(
        'leap:${i + 1}',
        'Ascenso Maruzon',
        (height - 80).ceil(),
        _leap,
      ),
    // Its five bosses: the last one opens no further level.
    Achievement(
      GameStore.spaceCampaignAchievement,
      'Miau Invaders',
      5,
      (s, _) => s.achievementUnlocked(GameStore.spaceCampaignAchievement)
          ? 5
          : s.spaceLevel - 1,
    ),
    _event('space:level8', 'Miau Invaders'),
    _event('space:combo15', 'Miau Invaders'),
    for (final n in [30, 90])
      Achievement(
        'zombies:$n',
        'Marus vs Zombies',
        n,
        (_, r) => r['marus-zombies'] ?? 0,
      ),
    Achievement(
      'zombies:boss',
      'Marus vs Zombies',
      1,
      (s, _) => s.zombieStars(49) > 0 ? 1 : 0,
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
    _event('football:shootout', 'Fútbol de patitas'),
    for (final n in [5, 10])
      Achievement('bomber:$n', 'Bomber Miau', n, (s, _) => s.bomberWins),
    for (final n in [50, 200])
      Achievement('cards:$n', 'Colección', n, (s, _) => s.cards.length),
    Achievement(
      'cards:celestial',
      'Colección',
      1,
      (s, _) => s.cards.keys.where(isCelestialCard).length,
    ),
    _event('casino:jackpot', 'Lucky Palace'),
    Achievement(
      'bloc:first',
      'Nuestro bloc',
      1,
      (s, _) => s.notes.where((n) => !n.deleted).length,
    ),
    Achievement(
      'patio:catnip',
      'La casita',
      GameStore.catnipDays,
      (s, _) => s.achievementUnlocked('patio:catnip')
          ? GameStore.catnipDays
          : s.catnipGrowth,
    ),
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
