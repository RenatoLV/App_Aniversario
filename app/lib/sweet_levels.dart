import 'dart:math' as math;

/// What a Candy Churu Cat level asks for. A level is won when all are met.
enum SweetGoalKind { jelly, collect, frosting, score, churu }

class SweetGoal {
  final SweetGoalKind kind;

  /// Sweets to collect or points to reach. The other goals count what the map
  /// starts with, so their target is always the whole board.
  final int target;

  /// Only for [SweetGoalKind.collect]: index of the sweet, 0 to 5.
  final int color;

  const SweetGoal.jelly() : kind = SweetGoalKind.jelly, target = 0, color = -1;
  const SweetGoal.frosting()
    : kind = SweetGoalKind.frosting,
      target = 0,
      color = -1;
  const SweetGoal.churu() : kind = SweetGoalKind.churu, target = 0, color = -1;
  const SweetGoal.collect(this.color, this.target)
    : kind = SweetGoalKind.collect;
  const SweetGoal.score(this.target) : kind = SweetGoalKind.score, color = -1;
}

/// Map legend, one character per square:
/// `.` sweet · `1` `2` jelly layers · `f` `F` frosting layers
/// `a` frosting 1 + jelly 1 · `b` frosting 2 + jelly 2
/// `l` tied sweet · `k` tied + jelly 1 · `c` chocolate · `#` hole · `u` churu
class SweetLevel {
  final String name;
  final int moves;
  final List<SweetGoal> goals;
  final List<String> map;

  /// Shown when the level starts; explains what is new or what to aim for.
  final String tip;

  const SweetLevel({
    required this.name,
    required this.moves,
    required this.goals,
    required this.tip,
    required this.map,
  });
}

/// Levels past the last one repeat the maps from level 5 on, each lap with two
/// fewer moves (down to 15).
SweetLevel sweetLevel(int number) {
  if (number <= sweetLevels.length) return sweetLevels[math.max(1, number) - 1];
  const first = 4;
  final loop = sweetLevels.length - first;
  final beyond = number - sweetLevels.length - 1;
  final base = sweetLevels[first + beyond % loop];
  return SweetLevel(
    name: base.name,
    moves: math.max(15, base.moves - 2 * (beyond ~/ loop + 1)),
    goals: base.goals,
    tip: base.tip,
    map: base.map,
  );
}

const sweetLevels = <SweetLevel>[
  SweetLevel(
    name: 'Una fiesta de patitas',
    moves: 26,
    goals: [SweetGoal.jelly()],
    tip: 'Combina sobre la gelatina para limpiarla.',
    map: [
      '.........',
      '.........',
      '..11111..',
      '..11111..',
      '..11111..',
      '..11111..',
      '..11111..',
      '.........',
      '.........',
    ],
  ),
  SweetLevel(
    name: 'Glaseado con lazos',
    moves: 26,
    goals: [SweetGoal.jelly()],
    tip: 'Combina junto al glaseado para romperlo.',
    map: [
      '.........',
      '.........',
      '..a111a..',
      '..1k1k1..',
      '..11111..',
      '..1k1k1..',
      '..a111a..',
      '.........',
      '.........',
    ],
  ),
  SweetLevel(
    name: 'La pesca de Maru',
    moves: 22,
    goals: [SweetGoal.collect(1, 30)],
    tip: 'Junta los peces que pide Maru.',
    map: [
      '#.......#',
      '.........',
      '.........',
      '.........',
      '.........',
      '.........',
      '.........',
      '.........',
      '#.......#',
    ],
  ),
  SweetLevel(
    name: 'Churus al piso',
    moves: 28,
    goals: [SweetGoal.churu()],
    tip: 'Combina debajo de los churus para bajarlos hasta las flechas.',
    map: [
      '..u...u..',
      '.........',
      '.........',
      '.........',
      '.........',
      '.........',
      '.........',
      '.........',
      '.........',
    ],
  ),
  SweetLevel(
    name: 'Corazón de Lady',
    moves: 25,
    goals: [SweetGoal.jelly()],
    tip: 'Limpia el corazón de gelatina.',
    map: [
      '.........',
      '.11...11.',
      '1111.1111',
      '111111111',
      '.1111111.',
      '..11111..',
      '...111...',
      '....1....',
      '.........',
    ],
  ),
  SweetLevel(
    name: 'Rompe el hielo',
    moves: 15,
    goals: [SweetGoal.frosting()],
    tip: 'Rompe todo el glaseado.',
    map: [
      '.........',
      '.........',
      '.f.f.f.f.',
      '.........',
      '..F.F.F..',
      '.........',
      '.f.f.f.f.',
      '.........',
      '.........',
    ],
  ),
  SweetLevel(
    name: 'Ensalada de bigotes',
    moves: 24,
    goals: [SweetGoal.collect(0, 26), SweetGoal.collect(3, 26)],
    tip: 'Junta patitas y leches.',
    map: [
      '.........',
      '.........',
      '....#....',
      '.........',
      '..#...#..',
      '.........',
      '....#....',
      '.........',
      '.........',
    ],
  ),
  SweetLevel(
    name: 'La gran cascada',
    moves: 18,
    goals: [SweetGoal.score(14000)],
    tip: 'Arma cascadas y premios especiales: valen más puntos.',
    map: [
      '..#...#..',
      '.........',
      '.........',
      '.........',
      '.........',
      '.........',
      '.........',
      '.........',
      '..#...#..',
    ],
  ),
  SweetLevel(
    name: 'Cruz de caramelo',
    moves: 28,
    goals: [SweetGoal.jelly()],
    tip: 'El chocolate crece si no lo rompes.',
    map: [
      'c..111..c',
      '...111...',
      '...111...',
      '111111111',
      '111121111',
      '111111111',
      '...111...',
      '...111...',
      '...111...',
    ],
  ),
  SweetLevel(
    name: 'Escalera de churus',
    moves: 32,
    goals: [SweetGoal.churu()],
    tip: 'Desliza un churu hacia la flecha cuando esté justo encima.',
    map: [
      '.u..u..u.',
      '.........',
      '.........',
      '.........',
      '.........',
      '.........',
      '###......',
      '######...',
      '######...',
    ],
  ),
  SweetLevel(
    name: 'Marco dulce',
    moves: 24,
    goals: [SweetGoal.jelly()],
    tip: 'La gelatina está cerca del borde: usa premios rayados.',
    map: [
      '.........',
      '.1111111.',
      '.1.....1.',
      '.1.....1.',
      '.1.....1.',
      '.1.....1.',
      '.1.....1.',
      '.1111111.',
      '.........',
    ],
  ),
  SweetLevel(
    name: 'Campanas heladas',
    moves: 17,
    goals: [SweetGoal.collect(2, 24), SweetGoal.frosting()],
    tip: 'Junta campanas y rompe el glaseado.',
    map: [
      '.........',
      '.........',
      '..f...f..',
      '...f.f...',
      '....F....',
      '...f.f...',
      '..f...f..',
      '.........',
      '.........',
    ],
  ),
  SweetLevel(
    name: 'Fábrica de chocolate',
    moves: 22,
    goals: [SweetGoal.jelly()],
    tip: 'Rompe el chocolate antes de que cubra la gelatina.',
    map: [
      '.........',
      '.........',
      '.1111111.',
      '.1111111.',
      '..11c11..',
      '.1111111.',
      '.1111111.',
      '.........',
      'c.......c',
    ],
  ),
  SweetLevel(
    name: 'La huella de Maru',
    moves: 29,
    goals: [SweetGoal.jelly()],
    tip: 'La gelatina clara tiene dos capas.',
    map: [
      '.........',
      '..11.11..',
      '..11.11..',
      '11.....11',
      '11.222.11',
      '..22222..',
      '..22222..',
      '...222...',
      '.........',
    ],
  ),
  SweetLevel(
    name: 'Churus con lazo',
    moves: 34,
    goals: [SweetGoal.churu()],
    tip: 'Combina los premios atados para soltar su lazo.',
    map: [
      '..u.u.u..',
      '.........',
      '.........',
      '..l.l.l..',
      '...l.l...',
      '..l.l.l..',
      '.........',
      '.........',
      '#.......#',
    ],
  ),
  SweetLevel(
    name: 'Reloj de arena',
    moves: 24,
    goals: [SweetGoal.jelly()],
    tip: 'Los premios pasan por el centro.',
    map: [
      '.........',
      '..11111..',
      '#.11111.#',
      '##.111.##',
      '##..1..##',
      '##.111.##',
      '#.11111.#',
      '..11111..',
      '.........',
    ],
  ),
  SweetLevel(
    name: 'Ovillos y plumas',
    moves: 22,
    goals: [SweetGoal.collect(4, 28), SweetGoal.collect(5, 28)],
    tip: 'Junta ovillos y plumas. ¡Cuidado con el chocolate!',
    map: [
      '.........',
      '.........',
      '.f.....f.',
      '.........',
      '....c....',
      '.........',
      '.f.....f.',
      '.........',
      '.........',
    ],
  ),
  SweetLevel(
    name: 'Cuatro rincones',
    moves: 30,
    goals: [SweetGoal.jelly()],
    tip: 'Limpia los cuatro rincones.',
    map: [
      '.........',
      '.222.222.',
      '.222.222.',
      '.........',
      '....#....',
      '.........',
      '.222.222.',
      '.222.222.',
      '.........',
    ],
  ),
  SweetLevel(
    name: 'Diamante helado',
    moves: 18,
    goals: [SweetGoal.score(12000), SweetGoal.frosting()],
    tip: 'Rompe el diamante y suma puntos.',
    map: [
      '.........',
      '....F....',
      '...f.f...',
      '..f...f..',
      '.F..l..F.',
      '..f...f..',
      '...f.f...',
      '....F....',
      '.........',
    ],
  ),
  SweetLevel(
    name: 'La gran fiesta',
    moves: 25,
    goals: [SweetGoal.churu(), SweetGoal.jelly()],
    tip: 'Baja los churus y limpia la gelatina. ¡Tú puedes!',
    map: [
      '..u...u..',
      '.........',
      '.........',
      '..11111..',
      '..1k1k1..',
      '..11111..',
      '..1a1a1..',
      '.........',
      '#.......#',
    ],
  ),
];
