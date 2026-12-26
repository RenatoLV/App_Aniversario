import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'bomber_ai.dart';
import 'bomber_config.dart';

Map<String, dynamic> objectMap(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : {};
double valueNum(dynamic v, [double fallback = 0]) =>
    v is num ? v.toDouble() : fallback;
final _cells = <String, List<int>>{};

/// Column and row of a [cellKey]. A board has a few hundred, asked for many
/// times on every frame.
List<int> cellAt(String key) =>
    _cells[key] ??= List.unmodifiable(key.split('_').map(int.parse));

String cellKey(int x, int y) => '${x}_$y';
int bomberHash(int seed, int x, int y) =>
    (seed ^ ((x + 17) * 73856093) ^ ((y + 31) * 19349663)) & 0xffffffff;
Map<String, dynamic> kittenStats() => {
  'alive': true,
  'range': 2,
  'maxBombs': 1,
  'speed': 1.0,
  'paw': false,
  'shieldUntil': 0,
  'immuneUntil': 0,
  'boxUntil': 0,
  'stunUntil': 0,
};
Map<String, dynamic> makeBomberBoard(
  int seed, {
  int columns = BomberConfig.columns,
  int rows = BomberConfig.rows,
  int mapId = 0,
}) {
  final walls = <String, dynamic>{}, crates = <String, dynamic>{};
  for (var y = 0; y < rows; y++) {
    for (var x = 0; x < columns; x++) {
      final key = cellKey(x, y);
      if (x == 0 ||
          y == 0 ||
          x == columns - 1 ||
          y == rows - 1 ||
          (x.isEven &&
              y.isEven &&
              !(mapId == 1 && (y == 4 || y == rows - 5)) &&
              !(mapId == 3 && (x == 4 || x == columns - 5)))) {
        walls[key] = true;
      } else if (!((x <= 2 && y >= rows - 3) || (x >= columns - 3 && y <= 2)) &&
          bomberHash(
                    seed,
                    math.min(x, columns - 1 - x),
                    math.min(y, rows - 1 - y),
                  ) %
                  100 <
              [62, 48, 72, 57][mapId]) {
        crates[key] = true;
      }
    }
  }
  return {
    'columns': columns,
    'rows': rows,
    'seed': seed,
    'mapId': mapId,
    'walls': walls,
    'crates': crates,
  };
}

/// The plan of sudden death. It must give the same as `closing` in
/// functions/bomber_engine.cjs: both tests hold the same samples.
Map<String, int> bomberClosing(
  int startsAt, {
  int mapId = 0,
  int columns = BomberConfig.columns,
  int rows = BomberConfig.rows,
}) {
  final walls = objectMap(
    makeBomberBoard(0, columns: columns, rows: rows, mapId: mapId)['walls'],
  );
  final pairs = <(String, String)>[];
  for (var ring = 1; ring < math.min(columns, rows) ~/ 2 - 1; ring++) {
    final right = columns - 1 - ring, bottom = rows - 1 - ring;
    final path = [
      for (var x = ring; x < right; x++) (x, ring),
      for (var y = ring; y < bottom; y++) (right, y),
      for (var x = right; x > ring; x--) (x, bottom),
      for (var y = bottom; y > ring; y--) (ring, y),
    ];
    for (var i = 0; i < path.length ~/ 2; i++) {
      final a = path[i], b = path[i + path.length ~/ 2];
      if (walls.containsKey(cellKey(a.$1, a.$2))) continue;
      pairs.add((cellKey(a.$1, a.$2), cellKey(b.$1, b.$2)));
    }
  }
  final first =
      startsAt +
      BomberConfig.duration -
      BomberConfig.suddenDeath +
      BomberConfig.closeWarning;
  int at(int i) =>
      first +
      i * BomberConfig.closeBatches ~/ pairs.length * BomberConfig.closeEvery;
  return {
    for (final (i, pair) in pairs.indexed) ...{pair.$1: at(i), pair.$2: at(i)},
  };
}

/// Logical positions and collisions are independent from the cats' visual poses.
class BomberSimulation extends ChangeNotifier {
  BomberSimulation.training({
    int seed = 42,
    int? now,
    int mapId = 0,
    int rows = BomberConfig.rows,
    BomberCat cat = BomberCat.maru,
    Map<String, dynamic> outfit = const {},
    Map<String, dynamic> rivalOutfit = const {},
    BomberLevel level = BomberLevel.normal,
    List<BomberAi>? bots,
  }) : localId = 'maru',
       online = false,
       bots = bots ?? [BomberAi('lady', level, seed: seed)] {
    final time = now ?? DateTime.now().millisecondsSinceEpoch;
    state = {
      'status': 'playing',
      'createdAt': time,
      'startsAt': time + 3000,
      'board': makeBomberBoard(seed, mapId: mapId, rows: rows),
      'players': {'maru': kittenStats(), 'lady': kittenStats()},
      'bombs': <String, dynamic>{},
      'powers': <String, dynamic>{},
      'events': <String, dynamic>{},
    };
    positions = {
      'maru': Offset(1.5, rows - 1.5),
      'lady': Offset(columns - 1.5, 1.5),
    };
    members = {
      'maru': {'cat': cat.name, 'name': cat.label, 'outfit': outfit},
      'lady': {
        'cat': cat == BomberCat.lady ? 'maru' : 'lady',
        'name': 'Michi ${level.label}',
        'outfit': rivalOutfit,
      },
    };
  }
  BomberSimulation.network(this.localId) : online = true, bots = const [];
  final String localId;
  final bool online;
  final List<BomberAi> bots;
  Map<String, dynamic> state = {}, members = {};
  Map<String, Offset> positions = {}, velocities = {};
  final Map<String, Offset> targets = {};
  final Map<String, int> targetTimes = {};
  final Map<String, String> _exitingCrates = {};
  final Map<String, Set<String>> _walkOffBombs = {};
  Offset input = Offset.zero;

  /// What this player did, for the closing card.
  int bombsPlaced = 0, cratesBroken = 0, powersTaken = 0;
  int clockOffset = 0, now = 0, sequence = 0;

  /// What each cat looks like it is doing; only the painter reads these.
  final Map<String, Offset> facing = {};
  final Map<String, double> strides = {};
  final Map<String, ({Offset at, int time})> deaths = {};
  final Map<String, int> brokenCrates = {};

  /// Online actions shown before the server answers, by bomb id or cell.
  final Map<String, Map<String, dynamic>> _predictedBombs = {};
  final Map<String, Map<String, dynamic>> _localBlasts = {};
  final Map<String, int> _takenPowers = {};
  Offset _heading = Offset.zero;
  Object? _boardRef;
  Set<String> _walls = {}, _crates = {};

  void _readBoard() {
    final ref = state['board'];
    if (identical(ref, _boardRef)) return;
    final known = _boardRef != null, before = _crates;
    _boardRef = ref;
    _walls = objectMap(board['walls']).keys.toSet();
    _crates = objectMap(board['crates']).keys.toSet();
    if (_shut.isNotEmpty) {
      _shut = _shut.difference(_walls);
      _allWalls = {..._walls, ..._shut};
    }
    if (known) {
      for (final k in before.difference(_crates)) {
        brokenCrates[k] = now;
      }
    }
  }

  /// Sudden death: when each square becomes a wall. Opposite squares fall
  /// together so neither corner is worse, and the middle stays open. Online the
  /// server makes the same plan and marks the match; older ones stay empty.
  Map<String, int> get closing {
    if (online && state['suddenDeath'] != true) return const {};
    final starts = valueNum(state['startsAt']).toInt(),
        key = (starts, valueNum(board['mapId']).toInt(), columns, rows);
    if (key != _planKey) {
      _planKey = key;
      _plan = bomberClosing(
        starts,
        mapId: key.$2,
        columns: key.$3,
        rows: key.$4,
      );
    }
    return _plan;
  }

  Object? _planKey;
  Map<String, int> _plan = const {};

  bool get sudden =>
      closing.isNotEmpty &&
      playing &&
      remaining * 1000 <= BomberConfig.suddenDeath;

  /// Online: walls due by the clock that the server has not written yet.
  Set<String> _shut = const {};
  Set<String> _allWalls = const {};
  void _closeLocally(int time) {
    if (!sudden) return;
    final due = {
      for (final e in closing.entries)
        if (e.value <= time && !walls.contains(e.key)) e.key,
    };
    if (due.isEmpty) return;
    _shut = {..._shut, ...due};
    _allWalls = {..._walls, ..._shut};
    if (alive(localId)) _stepOff(localId, due);
    onEffect?.call('wall');
  }

  void _close(int time) {
    if (!sudden) return;
    final due = [
      for (final e in closing.entries)
        if (e.value <= time && !walls.contains(e.key)) e.key,
    ];
    if (due.isEmpty) return;
    final crates = objectMap(board['crates']),
        stones = objectMap(board['walls']),
        items = powers,
        pending = bombs,
        cats = players;
    for (final k in due) {
      stones[k] = true;
      crates.remove(k);
      items.remove(k);
      pending.removeWhere(
        (_, b) =>
            cellKey(
              valueNum(objectMap(b)['x']).toInt(),
              valueNum(objectMap(b)['y']).toInt(),
            ) ==
            k,
      );
    }
    state['board'] = board
      ..['crates'] = crates
      ..['walls'] = stones;
    state['powers'] = items;
    state['bombs'] = pending;
    for (final uid in cats.keys) {
      if (!alive(uid)) continue;
      final p = positions[uid]!, x = p.dx.floor(), y = p.dy.floor();
      if (due.contains(cellKey(x, y))) {
        cats[uid] = stats(uid)..['alive'] = false;
        _fall(uid);
        continue;
      }
      _stepOff(uid, due);
    }
    state['players'] = cats;
    onEffect?.call('wall');
  }

  /// Beside a new wall, even by a corner: step off it or the cat is stuck.
  void _stepOff(String uid, Iterable<String> due) {
    const room = BomberConfig.radius + .001;
    var p = positions[uid]!;
    final x = p.dx.floor(), y = p.dy.floor();
    bool shut(int dx, int dy) => due.contains(cellKey(x + dx, y + dy));
    p = Offset(
      p.dx.clamp(x + (shut(-1, 0) ? room : 0), x + 1 - (shut(1, 0) ? room : 0)),
      p.dy.clamp(y + (shut(0, -1) ? room : 0), y + 1 - (shut(0, 1) ? room : 0)),
    );
    for (final (dx, dy) in const [(-1, -1), (1, -1), (-1, 1), (1, 1)]) {
      if (!shut(dx, dy)) continue;
      // How far the body reaches into the corner tile, on each axis.
      final inX = room - (dx < 0 ? p.dx - x : x + 1 - p.dx),
          inY = room - (dy < 0 ? p.dy - y : y + 1 - p.dy);
      if (inX <= 0 || inY <= 0) continue;
      p = inX < inY ? p.translate(-dx * inX, 0) : p.translate(0, -dy * inY);
    }
    positions[uid] = p;
  }

  Set<String> get walls {
    _readBoard();
    return _shut.isEmpty ? _walls : _allWalls;
  }

  Set<String> get crates {
    _readBoard();
    return _crates;
  }

  String? lastPower;
  int powerAt = 0;
  final Set<String> _heardBombs = {}, _heardExplosions = {};
  final Set<String> collectedCoins = {};
  int coins = 0;

  /// Personal pickups in the open spawn corridors, also for online arenas.
  Set<String> get coinCells {
    final walls = this.walls, crates = this.crates;
    final starts = {(1, rows - 2), (columns - 2, 1)};
    return {
      for (var y = 1; y < rows - 1; y++)
        for (var x = 1; x < columns - 1; x++)
          if (((x <= 2 && y >= rows - 3) || (x >= columns - 3 && y <= 2)) &&
              !starts.contains((x, y)) &&
              !walls.contains(cellKey(x, y)) &&
              !crates.contains(cellKey(x, y)) &&
              !collectedCoins.contains(cellKey(x, y)))
            cellKey(x, y),
    };
  }

  void Function(String)? onEffect;
  int get columns =>
      (board['columns'] as num?)?.toInt() ?? BomberConfig.columns;
  int get rows => (board['rows'] as num?)?.toInt() ?? BomberConfig.rows;
  Map<String, dynamic> get board => objectMap(state['board']);
  Map<String, dynamic> get players => objectMap(state['players']);
  Map<String, dynamic> get bombs => online
      ? ({..._predictedBombs, ...objectMap(state['bombs'])}
          ..removeWhere((id, _) => _localBlasts.containsKey(id)))
      : objectMap(state['bombs']);
  Map<String, dynamic> get powers => online && _takenPowers.isNotEmpty
      ? (objectMap(state['powers'])
          ..removeWhere((k, _) => _takenPowers.containsKey(k)))
      : objectMap(state['powers']);
  Map<String, dynamic> get events => online
      ? {..._localBlasts, ...objectMap(state['events'])}
      : objectMap(state['events']);
  String get status => state['status'] as String? ?? 'waiting';
  String? get rival => players.keys.where((u) => u != localId).firstOrNull;
  bool get playing => status == 'playing' && now >= valueNum(state['startsAt']);
  bool get finished => status == 'finished' || status == 'abandoned';
  int get remaining => math.max(
    0,
    math.min(
      BomberConfig.duration ~/ 1000,
      state['startsAt'] == null
          ? BomberConfig.duration ~/ 1000
          : ((BomberConfig.duration - now + valueNum(state['startsAt'])) / 1000)
                .ceil(),
    ),
  );
  int get countdown =>
      math.max(0, ((valueNum(state['startsAt']) - now) / 1000).ceil());
  Map<String, dynamic> stats(String uid) => objectMap(players[uid]);
  bool alive(String uid) => stats(uid)['alive'] != false;
  bool canBomb(String uid) =>
      playing &&
      alive(uid) &&
      valueNum(stats(uid)['stunUntil']) <= now &&
      bombsReady(uid) > 0;

  /// Counts a bomb until the server removes it, even if its fire is on screen.
  int bombsReady(String uid) =>
      valueNum(stats(uid)['maxBombs'], 1).toInt() -
      {
        ..._predictedBombs,
        ...objectMap(state['bombs']),
      }.values.where((v) => objectMap(v)['owner'] == uid).length;
  Offset get local => positions[localId] ?? Offset(1.5, rows - 1.5);

  /// Accepts the whole room or just the branch that changed.
  void receive(Map<String, dynamic> data, {bool resync = false}) {
    if (data.containsKey('state')) {
      final before = {for (final uid in players.keys) uid: alive(uid)};
      final boxes = _crates;
      state = objectMap(data['state']);
      _readBoard();
      _countCrates(boxes);
      final server = objectMap(state['bombs']),
          fires = objectMap(state['events']);
      _predictedBombs.removeWhere(
        (id, _) => server.containsKey(id) || fires.containsKey(id),
      );
      _localBlasts.removeWhere((id, _) => fires.containsKey(id));
      _takenPowers.removeWhere(
        (k, _) => !objectMap(state['powers']).containsKey(k),
      );
      for (final uid in players.keys) {
        if (before[uid] == true && !alive(uid)) _fall(uid);
      }
    }
    if (data.containsKey('members')) members = objectMap(data['members']);
    for (final entry in objectMap(data['motion']).entries) {
      final known = positions.containsKey(entry.key);
      // My own position is decided here; its echo is already old.
      if (entry.key == localId && known && !resync) continue;
      final m = objectMap(entry.value),
          p = Offset(valueNum(m['x'], 1.5), valueNum(m['y'], 1.5));
      targets[entry.key] = p;
      targetTimes[entry.key] = valueNum(m['at']).toInt();
      velocities[entry.key] = Offset(valueNum(m['vx']), valueNum(m['vy']));
      if (!known || resync) positions[entry.key] = p;
    }
    for (final id in bombs.keys) {
      if (_heardBombs.add(id)) {
        final b = objectMap(bombs[id]);
        for (final uid in positions.keys) {
          final p = positions[uid]!;
          if (Rect.fromLTWH(
            valueNum(b['x']),
            valueNum(b['y']),
            1,
            1,
          ).inflate(BomberConfig.radius).contains(p)) {
            (_walkOffBombs[uid] ??= {}).add(id);
          }
        }
        onEffect?.call('place');
      }
    }
    for (final id in events.keys) {
      if (_heardExplosions.add(id)) {
        onEffect?.call('explosion');
      }
    }
    notifyListeners();
  }

  final Set<String> _countedBlasts = {};
  void _countCrates(Set<String> boxes) {
    for (final e in objectMap(state['events']).entries) {
      final fire = objectMap(e.value);
      if (fire['owner'] != localId || !_countedBlasts.add(e.key)) continue;
      cratesBroken += (fire['cells'] as List? ?? const [])
          .where((k) => boxes.contains(k) && !_crates.contains(k))
          .length;
    }
  }

  void _fall(String uid) {
    deaths[uid] = (at: positions[uid] ?? const Offset(1.5, 1.5), time: now);
    onEffect?.call('hit');
  }

  /// Shows my bomb at once. The server keeps the last word through [receive].
  bool predictBomb(String id) {
    if (!canBomb(localId)) return false;
    final x = local.dx.floor(), y = local.dy.floor(), k = cellKey(x, y);
    if (walls.contains(k) || crates.contains(k) || bombCells.contains(k)) {
      return false;
    }
    _predictedBombs[id] = {
      'owner': localId,
      'x': x,
      'y': y,
      'range': valueNum(stats(localId)['range'], 2).toInt(),
      'createdAt': now,
      'explodeAt': now + BomberConfig.fuse,
    };
    (_walkOffBombs[localId] ??= {}).add(id);
    _heardBombs.add(id);
    bombsPlaced++;
    onEffect?.call('place');
    notifyListeners();
    return true;
  }

  void dropBomb(String id) {
    if (_predictedBombs.remove(id) == null) return;
    bombsPlaced--;
    notifyListeners();
  }

  void takePower(String cell) {
    final type = objectMap(powers[cell])['type'];
    if (type is! String) return;
    _takenPowers[cell] = now;
    powersTaken++;
    lastPower = type;
    powerAt = now;
    onEffect?.call('power');
  }

  void returnPower(String cell) {
    if (_takenPowers.remove(cell) != null) powersTaken--;
  }

  Set<String> get bombCells => {
    for (final v in bombs.values)
      cellKey(
        valueNum(objectMap(v)['x']).toInt(),
        valueNum(objectMap(v)['y']).toInt(),
      ),
  };

  /// A bomb the server should have resolved by [time], such as after a slow
  /// trigger.
  bool overdue(int time) =>
      status == 'settling' ||
      playing && time - valueNum(state['startsAt']) > BomberConfig.duration ||
      _lateWall(time) ||
      objectMap(
        state['bombs'],
      ).values.any((v) => valueNum(objectMap(v)['explodeAt']) + 150 < time);

  /// A wall the server has not raised, or a cat under one it has not judged.
  bool _lateWall(int time) {
    if (!online || !sudden) return false;
    bool under(String uid) {
      final p = positions[uid];
      return p != null &&
          alive(uid) &&
          walls.contains(cellKey(p.dx.floor(), p.dy.floor()));
    }

    return _shut.any((k) => (closing[k] ?? time) + 300 < time) ||
        positions.keys.any(under);
  }

  /// Draws the fire on schedule; damage and prizes still wait for the server.
  void _blastLocally(int time) {
    _predictedBombs.removeWhere(
      (_, b) => valueNum(b['explodeAt']) + 1500 < time,
    );
    _localBlasts.removeWhere((_, e) => valueNum(e['at']) + 3000 < time);
    _takenPowers.removeWhere((_, at) => at + 1500 < time);
    final waiting = objectMap(state['bombs']),
        done = objectMap(state['events']);
    final due = [
      for (final id in waiting.keys)
        if (valueNum(objectMap(waiting[id])['explodeAt']) <= time) id,
    ];
    while (due.isNotEmpty) {
      final id = due.removeLast(), b = objectMap(waiting[id]);
      if (_localBlasts.containsKey(id) || done.containsKey(id)) continue;
      final cells = blast(
        valueNum(b['x']).toInt(),
        valueNum(b['y']).toInt(),
        valueNum(b['range']).toInt(),
      );
      final at = math.min(time, valueNum(b['explodeAt']).toInt());
      _localBlasts[id] = {
        'cells': cells.toList(),
        'at': at,
        'until': at + BomberConfig.fire,
        'owner': b['owner'],
      };
      if (_heardExplosions.add(id)) onEffect?.call('explosion');
      for (final other in waiting.entries) {
        final v = objectMap(other.value);
        if (cells.contains(
          cellKey(valueNum(v['x']).toInt(), valueNum(v['y']).toInt()),
        )) {
          due.add(other.key);
        }
      }
    }
  }

  Set<String> blast(int x, int y, int range) {
    final cells = {cellKey(x, y)}, walls = this.walls, crates = this.crates;
    for (final d in [
      const Offset(1, 0),
      const Offset(-1, 0),
      const Offset(0, 1),
      const Offset(0, -1),
    ]) {
      for (var n = 1; n <= range; n++) {
        final key = cellKey(x + (d.dx * n).toInt(), y + (d.dy * n).toInt());
        if (walls.contains(key)) {
          break;
        }
        cells.add(key);
        if (crates.contains(key)) {
          break;
        }
      }
    }
    return cells;
  }

  bool passable(Offset point, String uid, {bool ignoreBombs = false}) {
    final walls = this.walls,
        crates = this.crates,
        bombs = ignoreBombs ? const <String, dynamic>{} : this.bombs;
    for (final dx in [-BomberConfig.radius, BomberConfig.radius]) {
      for (final dy in [-BomberConfig.radius, BomberConfig.radius]) {
        final x = (point.dx + dx).floor(),
            y = (point.dy + dy).floor(),
            k = cellKey(x, y);
        if (x < 0 || y < 0 || x >= columns || y >= rows || walls.contains(k)) {
          return false;
        }
        if (crates.contains(k) &&
            valueNum(stats(uid)['boxUntil']) <= now &&
            _exitingCrates[uid] != k) {
          return false;
        }
        if (!ignoreBombs) {
          for (final entry in bombs.entries) {
            final b = objectMap(entry.value);
            if (cellKey((b['x'] as num).toInt(), (b['y'] as num).toInt()) ==
                k) {
              // Walk off a newly placed bomb, then it becomes a solid obstacle.
              if (_walkOffBombs[uid]?.contains(entry.key) != true) {
                return false;
              }
            }
          }
        }
      }
    }
    return true;
  }

  void move(String uid, Offset direction, double dt) {
    if (!alive(uid) || valueNum(stats(uid)['stunUntil']) > now) {
      return;
    }
    if (direction.dx != 0 && direction.dy != 0) {
      // Diagonal in a corridor: full speed along the side that is open.
      final from = positions[uid]!;
      final h = passable(from + Offset(direction.dx.sign * .08, 0), uid),
          v = passable(from + Offset(0, direction.dy.sign * .08), uid);
      if (h != v) {
        direction = h
            ? Offset(direction.dx.sign, 0)
            : Offset(0, direction.dy.sign);
      }
    }
    if (direction.distance > 1) {
      direction = direction / direction.distance;
    }
    final speed = BomberConfig.speed * valueNum(stats(uid)['speed'], 1),
        delta = direction * speed * dt;
    var p = positions[uid]!;
    final steps = math.max(1, (delta.distance / .1).ceil());
    for (var i = 0; i < steps; i++) {
      final step = delta / steps.toDouble();
      if (passable(p + step, uid)) {
        p += step;
      } else {
        final horizontal = p + Offset(step.dx, 0),
            vertical = p + Offset(0, step.dy);
        if (step.dx != 0 && passable(horizontal, uid)) {
          p = horizontal;
        }
        if (step.dy != 0 && passable(vertical, uid)) {
          p = vertical;
        }
        // Gently center in a corridor when grazing a corner.
        final center = Offset(p.dx.floor() + .5, p.dy.floor() + .5);
        if (step.dx.abs() > step.dy.abs() && (p.dy - center.dy).abs() < .25) {
          final slide =
              p +
              Offset(
                0,
                (center.dy - p.dy).clamp(
                  -dt * speed / steps,
                  dt * speed / steps,
                ),
              );
          if (passable(slide, uid)) {
            p = slide;
          }
        } else if (step.dy.abs() > 0 && (p.dx - center.dx).abs() < .25) {
          final slide =
              p +
              Offset(
                (center.dx - p.dx).clamp(
                  -dt * speed / steps,
                  dt * speed / steps,
                ),
                0,
              );
          if (passable(slide, uid)) {
            p = slide;
          }
        }
      }
    }
    final before = positions[uid]!;
    positions[uid] = p;
    _walkOffBombs[uid]?.removeWhere((id) {
      final b = objectMap(bombs[id]);
      return b.isEmpty ||
          !Rect.fromLTWH(
            valueNum(b['x']),
            valueNum(b['y']),
            1,
            1,
          ).inflate(BomberConfig.radius).contains(p);
    });
    velocities[uid] = dt > 0 ? (p - before) / dt : Offset.zero;
  }

  static Offset _axis(double dx, double dy) =>
      dx.abs() > dy.abs() ? Offset(dx.sign, 0) : Offset(0, dy.sign);

  /// Four-way steering for corridors: full speed whatever the stick's travel,
  /// and a turn asked for early waits for the next opening.
  void _steer(double dt) {
    final before = local;
    if (input.distance < .15 || dt <= 0) {
      _heading = Offset.zero;
      velocities[localId] = Offset.zero;
      return;
    }
    var main = _axis(input.dx, input.dy);
    final diagonal =
        math.min(input.dx.abs(), input.dy.abs()) >
        .5 * math.max(input.dx.abs(), input.dy.abs());
    var other = main.dx != 0
        ? Offset(0, input.dy.sign)
        : Offset(input.dx.sign, 0);
    // On a diagonal, take whichever turn opens up.
    if (diagonal && main == _heading) (main, other) = (other, main);
    if (!_go(main, dt) && diagonal) _go(other, dt);
    velocities[localId] = (local - before) / dt;
    if (local == before) _heading = Offset.zero;
  }

  bool _go(Offset dir, double dt) {
    final p = local,
        center = Offset(p.dx.floor() + .5, p.dy.floor() + .5),
        gap = center - p,
        speed = BomberConfig.speed * valueNum(stats(localId)['speed'], 1),
        budget = speed * dt;
    final open = passable(center + dir, localId),
        room = gap.dx * dir.dx + gap.dy * dir.dy;
    void advance(Offset way, double distance) {
      if (distance > 0) move(localId, way * (distance / budget), dt);
    }

    if (open || room > .001) {
      final side = dir.dx != 0 ? Offset(0, gap.dy) : Offset(gap.dx, 0),
          align = math.min(side.distance, budget);
      if (align > 0) advance(side / side.distance, align);
      advance(dir, open ? budget - align : math.min(room, budget - align));
      _heading = dir;
      return true;
    }
    final turning =
        _heading != Offset.zero &&
        _heading.dx * dir.dx + _heading.dy * dir.dy == 0;
    if (turning &&
        passable(center + _heading, localId) &&
        passable(center + _heading + dir, localId)) {
      advance(_heading, budget);
      return true;
    }
    return false;
  }

  /// Carries the last known position forward, stopping at walls.
  Offset _project(Offset from, Offset travel, String uid) {
    var p = from;
    final steps = math.max(1, (travel.distance / .1).ceil());
    for (var i = 0; i < steps; i++) {
      final next = p + travel / steps.toDouble();
      if (!passable(next, uid, ignoreBombs: true)) break;
      p = next;
    }
    return p;
  }

  void tick(double dt, int time) {
    now = time;
    dt = dt.clamp(0, .05);
    final before = {...positions};
    if (playing) {
      for (final uid in positions.keys) {
        final p = positions[uid]!, k = cellKey(p.dx.floor(), p.dy.floor());
        if (valueNum(stats(uid)['boxUntil']) <= now && crates.contains(k)) {
          _exitingCrates.putIfAbsent(uid, () => k);
        }
        final exiting = _exitingCrates[uid];
        if (exiting != null) {
          final parts = exiting.split('_').map(int.parse).toList();
          if (!Rect.fromLTWH(
            parts[0].toDouble(),
            parts[1].toDouble(),
            1,
            1,
          ).inflate(BomberConfig.radius).contains(p)) {
            _exitingCrates.remove(uid);
          }
        }
      }
      if (bots.every((b) => b.uid != localId)) _steer(dt);
      if (alive(localId)) {
        final key = cellKey(local.dx.floor(), local.dy.floor());
        if (coinCells.contains(key) && collectedCoins.add(key)) {
          coins += 5;
          onEffect?.call('power');
        }
      }
      if (!online) {
        for (final bot in bots) {
          bot.act(this, dt);
        }
        _close(time);
        resolve(time);
        for (final uid in players.keys) {
          pickup(uid, time);
        }
      } else if (rival != null && targets[rival] != null) {
        final uid = rival!,
            target = targets[uid]!,
            age = ((time - (targetTimes[uid] ?? time)) / 1000).clamp(0.0, .35);
        final predicted = _project(
          target,
          (velocities[uid] ?? Offset.zero) * age,
          uid,
        );
        final p = positions[uid] ?? target;
        positions[uid] = (predicted - p).distance > 2
            ? target
            : Offset.lerp(p, predicted, 1 - math.exp(-dt * 14))!;
      }
      if (online) {
        _closeLocally(time);
        _blastLocally(time);
      }
      for (final uid in positions.keys) {
        final moved = positions[uid]! - (before[uid] ?? positions[uid]!);
        // By speed, not by frame: at 120 Hz each step is half as long.
        if (moved.distance < .12 * dt) continue;
        strides[uid] = (strides[uid] ?? 0) + moved.distance;
        facing[uid] = _axis(moved.dx, moved.dy);
      }
    }
    notifyListeners();
  }

  bool place(String uid, {String? id}) {
    if (!canBomb(uid)) {
      return false;
    }
    final p = positions[uid]!, k = cellKey(p.dx.floor(), p.dy.floor());
    if (walls.contains(k) || crates.contains(k) || bombCells.contains(k)) {
      return false;
    }
    if (uid == localId) bombsPlaced++;
    final bombId = id ?? '${uid}_${sequence++}';
    (_walkOffBombs[uid] ??= {}).add(bombId);
    state['bombs'] = bombs
      ..[bombId] = {
        'owner': uid,
        'x': p.dx.floor(),
        'y': p.dy.floor(),
        'range': valueNum(stats(uid)['range'], 2).toInt(),
        'createdAt': now,
        'explodeAt': now + BomberConfig.fuse,
      };
    onEffect?.call('place');
    notifyListeners();
    return true;
  }

  void resolve(int time) {
    final pending = bombs,
        explosions = events,
        crates = objectMap(board['crates']),
        items = powers;
    final queue = pending.keys
        .where((id) => valueNum(objectMap(pending[id])['explodeAt']) <= time)
        .map(
          (id) => (
            id: id,
            at: valueNum(objectMap(pending[id])['explodeAt']).toInt(),
          ),
        )
        .toList();
    final processed = <String>{};
    while (queue.isNotEmpty) {
      queue.sort((a, b) => a.at.compareTo(b.at));
      final detonation = queue.removeAt(0);
      final id = detonation.id;
      final detonationTime = detonation.at;
      if (!processed.add(id) || !pending.containsKey(id)) {
        continue;
      }
      final b = objectMap(pending[id]),
          cells = blast(
            (b['x'] as num).toInt(),
            (b['y'] as num).toInt(),
            (b['range'] as num).toInt(),
          );
      for (final k in cells) {
        if (crates.remove(k) != null) {
          if (b['owner'] == localId) cratesBroken++;
          final xy = cellAt(k),
              roll = bomberHash((board['seed'] as num).toInt(), xy[0], xy[1]);
          if (roll % 100 < 30) {
            final r = (roll >> 8) % 100,
                type = r < 34
                    ? 'yarn'
                    : r < 59
                    ? 'tuna'
                    : r < 84
                    ? 'fish'
                    : r < 92
                    ? 'box'
                    : r < 98
                    ? 'paw'
                    : 'cake';
            items[k] = {
              'type': type,
              'x': xy[0],
              'y': xy[1],
              'availableAt': detonationTime + 200,
            };
          }
        } else if (items[k] != null &&
            valueNum(objectMap(items[k])['availableAt']) <= detonationTime) {
          items.remove(k);
        }
        for (final other in pending.entries) {
          final v = objectMap(other.value);
          if (other.key != id &&
              cellKey((v['x'] as num).toInt(), (v['y'] as num).toInt()) == k) {
            queue.add((
              id: other.key,
              at: math.min(detonationTime, valueNum(v['explodeAt']).toInt()),
            ));
          }
        }
      }
      explosions[id] = {
        'cells': cells.toList(),
        'at': detonationTime,
        'until': detonationTime + BomberConfig.fire,
        'owner': b['owner'],
      };
      pending.remove(id);
      onEffect?.call('explosion');
      state['board'] = board..['crates'] = crates;
    }
    state['bombs'] = pending;
    state['events'] = explosions;
    state['powers'] = items;
    final flameCells = explosions.values
        .where((v) => valueNum(objectMap(v)['until']) > time)
        .expand((v) => (objectMap(v)['cells'] as List).cast<String>())
        .toSet();
    final updated = players;
    for (final uid in updated.keys) {
      final p = stats(uid), at = positions[uid]!;
      if (!alive(uid) ||
          !flameCells.contains(cellKey(at.dx.floor(), at.dy.floor())) ||
          valueNum(p['immuneUntil']) > time) {
        continue;
      }
      if (p['paw'] == true || valueNum(p['shieldUntil']) > time) {
        if (valueNum(p['shieldUntil']) > time) {
          p['boxUntil'] = time + 2000;
        }
        p['paw'] = false;
        p['shieldUntil'] = 0;
        p['immuneUntil'] = time + 800;
        p['stunUntil'] = time + 300;
      } else {
        p['alive'] = false;
        _fall(uid);
      }
      updated[uid] = p;
    }
    state['players'] = updated;
    final aliveIds = updated.keys.where(alive).toList();
    if (aliveIds.length < 2 ||
        time - valueNum(state['startsAt']) >= BomberConfig.duration) {
      state['status'] = 'finished';
      state['result'] = {
        'winner': aliveIds.length == 1 ? aliveIds.single : 'draw',
        'at': time,
      };
      input = Offset.zero;
    }
    explosions.removeWhere(
      (_, v) => valueNum(objectMap(v)['until']) < time - 3000,
    );
  }

  bool pickup(String uid, int time) {
    final pos = positions[uid]!,
        k = cellKey(pos.dx.floor(), pos.dy.floor()),
        items = powers;
    final item = objectMap(items[k]);
    if (item.isEmpty ||
        !alive(uid) ||
        valueNum(item['availableAt']) > time ||
        (pos - Offset(valueNum(item['x']) + .5, valueNum(item['y']) + .5))
                .distance >
            .6) {
      return false;
    }
    final p = stats(uid), type = item['type'];
    switch (type) {
      case 'yarn':
        p['range'] = math
            .min(BomberConfig.maxRange, valueNum(p['range']) + 1)
            .toInt();
      case 'tuna':
        p['maxBombs'] = math
            .min(BomberConfig.maxBombs, valueNum(p['maxBombs']) + 1)
            .toInt();
      case 'fish':
        p['speed'] = math.min(
          BomberConfig.maxSpeed,
          valueNum(p['speed'], 1) * 1.15,
        );
      case 'box':
        p['boxUntil'] = time + 4000;
      case 'paw':
        p['paw'] = true;
      case 'cake':
        p['shieldUntil'] = time + 5000;
    }
    state['players'] = players..[uid] = p;
    items.remove(k);
    state['powers'] = items;
    if (uid == localId) {
      lastPower = type as String;
      powerAt = time;
      powersTaken++;
      onEffect?.call('power');
    }
    return true;
  }
}
