import 'dart:math' as math;

/// Something to do today. Each one belongs to a different game, so the three
/// of the day always invite to change.
enum DailyGoal {
  lines('blocks-v1', 'Despeja 8 líneas en Block Blaster', 8),
  goals('football', 'Marca 5 goles en Fútbol de patitas', 5),
  pets('casita', 'Acaricia 5 veces a tus gatos', 5),
  words('wordlady', 'Descubre una palabra en Wordlady', 1),
  waves('miau-invaders', 'Supera 3 oleadas en Miau Invaders', 3),
  packs('sobres', 'Abre un sobre', 1),
  blasts('candy-churu-cat', 'Haz 15 explosiones en Candy Churu Cat', 15),
  zombies('marus-zombies', 'Derrota 20 invasores en Marus vs Zombies', 20),
  climb('ascenso-maruzon', 'Junta 20 monedas en Ascenso Maruzon', 20),
  arena('bomber-miau', 'Gana una partida de Bomber Miau', 1);

  const DailyGoal(this.place, this.title, this.target);

  /// Game of the menu, or `casita` and `sobres`.
  final String place, title;
  final int target;

  static const perDay = 3, coins = 60, allCoins = 120;

  static int dayOf(DateTime now) =>
      DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;

  /// The same three for everybody. The list is walked in order, so none comes
  /// back the next day.
  static List<DailyGoal> of(int day) => [
    for (var i = 0; i < perDay; i++) values[(day * perDay + i) % values.length],
  ];
}

/// Progress of a single day; a new day starts from zero.
class DailyProgress {
  DailyProgress(this.day);
  final int day;
  final Map<DailyGoal, int> _done = {};
  bool allPaid = false;

  int done(DailyGoal goal) => math.min(_done[goal] ?? 0, goal.target);
  bool complete(DailyGoal goal) => done(goal) >= goal.target;
  int get completed => DailyGoal.of(day).where(complete).length;

  /// Adds what was just done and returns the coins it earned.
  int add(DailyGoal goal, int amount) {
    if (amount <= 0 || !DailyGoal.of(day).contains(goal) || complete(goal)) {
      return 0;
    }
    _done[goal] = math.min(done(goal) + amount, goal.target);
    if (!complete(goal)) return 0;
    if (completed < DailyGoal.perDay || allPaid) return DailyGoal.coins;
    allPaid = true;
    return DailyGoal.coins + DailyGoal.allCoins;
  }

  Map<String, dynamic> toJson() => {
    'day': day,
    'done': {for (final entry in _done.entries) entry.key.name: entry.value},
    'all': allPaid,
  };

  /// Null when there is nothing valid saved.
  static DailyProgress? fromJson(Object? saved) {
    if (saved is! Map || saved['day'] is! int) return null;
    final progress = DailyProgress(saved['day'] as int);
    final done = saved['done'];
    for (final goal in DailyGoal.values) {
      final value = done is Map ? done[goal.name] : null;
      if (value is int && value > 0) {
        progress._done[goal] = math.min(value, goal.target);
      }
    }
    progress.allPaid = saved['all'] == true;
    return progress;
  }
}
