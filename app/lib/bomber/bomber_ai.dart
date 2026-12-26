import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui';

import 'bomber_config.dart';
import 'bomber_simulation.dart';

/// Every level plays by the same rules; what changes is how fast it reacts,
/// how often it bombs and what it looks for.
enum BomberLevel {
  facil('Fácil', 'Tranquilo, para aprender', .74, 420, 4600, 90),
  normal('Normal', 'Junta poderes y te busca', .9, 200, 2300, 150),
  dificil('Difícil', 'Rápido, te encierra', 1, 70, 500, 220);

  const BomberLevel(
    this.label,
    this.detail,
    this.pace,
    this.reaction,
    this.cooldown,
    this.winCoins,
  );
  final String label, detail;
  final double pace;
  final int reaction, cooldown;

  /// Coins for beating this rival.
  final int winCoins;
  bool get hunts => this != facil;
  bool get traps => this == dificil;
}

typedef _Fire = ({int from, int until});
typedef _Threat = Map<String, List<_Fire>>;

class BomberAi {
  BomberAi(this.uid, this.level, {int seed = 0}) : _random = math.Random(seed);
  final String uid;
  final BomberLevel level;
  final math.Random _random;
  Offset? _next;
  int _thinkAt = 0, _bombAt = -100000;

  static const _ways = [
    Offset(1, 0),
    Offset(0, 1),
    Offset(-1, 0),
    Offset(0, -1),
  ];
  static String _key(Offset p) => cellKey(p.dx.floor(), p.dy.floor());
  static Offset _center(Offset p) =>
      Offset(p.dx.floor() + .5, p.dy.floor() + .5);

  /// When each tile burns, chains included. [extra] is a bomb being considered.
  _Threat _threat(BomberSimulation sim, {({Offset at, int range})? extra}) {
    final bombs = [
      for (final v in sim.bombs.values)
        (
          x: valueNum(objectMap(v)['x']).toInt(),
          y: valueNum(objectMap(v)['y']).toInt(),
          range: valueNum(objectMap(v)['range']).toInt(),
          at: valueNum(objectMap(v)['explodeAt']).toInt(),
        ),
      if (extra != null)
        (
          x: extra.at.dx.floor(),
          y: extra.at.dy.floor(),
          range: extra.range,
          at: sim.now + BomberConfig.fuse,
        ),
    ]..sort((a, b) => a.at.compareTo(b.at));
    final cells = [for (final b in bombs) sim.blast(b.x, b.y, b.range)],
        at = [for (final b in bombs) b.at];
    for (var i = 0; i < bombs.length; i++) {
      for (var j = 0; j < bombs.length; j++) {
        if (cells[i].contains(cellKey(bombs[j].x, bombs[j].y))) {
          at[j] = math.min(at[j], at[i]);
        }
      }
    }
    final threat = <String, List<_Fire>>{};
    void burn(Iterable<String> keys, int from, int until) {
      for (final k in keys) {
        (threat[k] ??= []).add((from: from, until: until));
      }
    }

    for (var i = 0; i < bombs.length; i++) {
      burn(cells[i], at[i], at[i] + BomberConfig.fire);
    }
    // Squares about to become walls never open again.
    for (final e in sim.closing.entries) {
      if (e.value - sim.now < 5000 && !sim.walls.contains(e.key)) {
        burn([e.key], e.value, e.value + BomberConfig.duration);
      }
    }
    for (final v in sim.events.values) {
      final e = objectMap(v), until = valueNum(e['until']).toInt();
      if (until > sim.now) {
        burn((e['cells'] as List).cast<String>(), sim.now, until);
      }
    }
    return threat;
  }

  bool _safe(_Threat threat, String k, int from, int until) =>
      threat[k]?.every((f) => until < f.from - 140 || from > f.until + 60) ??
      true;

  double _speed(BomberSimulation sim) =>
      BomberConfig.speed * valueNum(sim.stats(uid)['speed'], 1) * level.pace;

  /// Tiles this cat can walk to without burning, nearest first.
  Map<String, List<Offset>> _reach(
    BomberSimulation sim,
    _Threat threat, {
    int delay = 0,
  }) {
    final start = _center(sim.positions[uid]!),
        step = (1120 / _speed(sim)).ceil(),
        paths = <String, List<Offset>>{
          _key(start): [start],
        },
        queue = Queue<List<Offset>>()..add([start]);
    while (queue.isNotEmpty) {
      final path = queue.removeFirst(),
          arrive = sim.now + delay + step * path.length;
      for (final way in _ways) {
        final to = path.last + way, k = _key(to);
        if (paths.containsKey(k) ||
            // The box power can run out halfway through a crate.
            sim.crates.contains(k) ||
            !sim.passable(to, uid) ||
            !_safe(threat, k, arrive - step ~/ 2, arrive + step ~/ 2)) {
          continue;
        }
        queue.add(paths[k] = [...path, to]);
      }
    }
    return paths;
  }

  bool _nearCrate(BomberSimulation sim, Offset p) =>
      _ways.any((way) => sim.crates.contains(_key(p + way)));

  void _think(BomberSimulation sim) {
    final here = _center(sim.positions[uid]!), k = _key(here);
    final threat = _threat(sim), paths = _reach(sim, threat);
    List<Offset>? route;
    if (threat.containsKey(k)) {
      route = paths.entries
          .where((e) => !threat.containsKey(e.key))
          .map((e) => e.value)
          .firstOrNull;
      _next = route != null && route.length > 1 ? route[1] : null;
      return;
    }
    final foe = sim.players.keys
        .where((id) => id != uid && sim.alive(id))
        .firstOrNull;
    final prey = foe == null ? null : _center(sim.positions[foe]!),
        range = valueNum(sim.stats(uid)['range'], 2).toInt();
    if (_wantsBomb(sim, here, prey, range) && _canEscape(sim, here, range)) {
      if (sim.place(uid)) {
        _bombAt = sim.now;
        _next = null;
        _thinkAt = 0;
        return;
      }
    }
    var best = double.negativeInfinity;
    for (final entry in paths.entries) {
      if (threat.containsKey(entry.key)) continue;
      final at = entry.value.last, walk = entry.value.length - 1;
      var worth = 0.0;
      if (level.hunts && sim.powers.containsKey(entry.key)) worth += 9;
      if (_nearCrate(sim, at)) worth += level.hunts ? 4 : 5;
      if (prey != null && level.hunts) {
        final far = (at - prey).distance;
        worth += math.max(0, 7 - far) * (level.traps ? .9 : .45);
        if (sim
            .blast(at.dx.floor(), at.dy.floor(), range)
            .contains(_key(prey))) {
          worth += level.traps ? 6 : 3;
        }
      }
      if (worth == 0 && prey != null) worth -= (at - prey).distance * .1;
      final score = worth - walk * .8 + _random.nextDouble() * .3;
      if (score > best) {
        best = score;
        route = entry.value;
      }
    }
    _next = route != null && route.length > 1 ? route[1] : null;
  }

  bool _wantsBomb(BomberSimulation sim, Offset here, Offset? prey, int range) {
    if (!sim.canBomb(uid) || sim.now - _bombAt < level.cooldown) return false;
    if (prey != null &&
        sim
            .blast(here.dx.floor(), here.dy.floor(), range)
            .contains(_key(prey))) {
      return true;
    }
    return _nearCrate(sim, here);
  }

  bool _canEscape(BomberSimulation sim, Offset here, int range) {
    final threat = _threat(sim, extra: (at: here, range: range));
    return _reach(
      sim,
      threat,
      delay: level.reaction + 60,
    ).keys.any((k) => !threat.containsKey(k));
  }

  void act(BomberSimulation sim, double dt) {
    if (!sim.alive(uid) || sim.positions[uid] == null) return;
    final p = sim.positions[uid]!;
    final arrived = _next == null || (p - _next!).distance < .06;
    if (arrived && sim.now >= _thinkAt ||
        _next != null && !sim.passable(_next!, uid)) {
      final centre = _center(p);
      _next = null;
      if ((p - centre).distance > .08) {
        _next = centre;
      } else {
        _think(sim);
      }
      // Reacting late is what makes the easy levels beatable, except while
      // already running along a route.
      if (_next == null) _thinkAt = sim.now + level.reaction;
    }
    final goal = _next;
    if (goal == null || (p - goal).distance < .01) {
      sim.move(uid, Offset.zero, dt);
      return;
    }
    final d = goal - p, reach = _speed(sim) * dt;
    sim.move(uid, d / math.max(d.distance, reach) * level.pace, dt);
  }
}
