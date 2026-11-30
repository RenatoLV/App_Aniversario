import 'dart:convert';
import 'dart:math' as math;
import 'package:shared_preferences/shared_preferences.dart';
import 'mz_catalog.dart';
import 'mz_models.dart';
import 'mz_simulation.dart';
import 'mz_levels.dart';

/// Inventory and suspended combat share one durable value. A paid action can
/// therefore never be restored without its corresponding debit.
class MzProgress {
  MzProgress(this.prefs) {
    reload();
  }
  static const key = 'marusZombies.v1';
  final SharedPreferences prefs;
  Map<String, dynamic> _data = {};
  Future<void> _pending = Future.value();
  String? recovery;
  int get cookies => (_data['cookies'] as int?) ?? 0;
  int get mints => (_data['mints'] as int?) ?? 0;
  static const coinsPerKill = 2,
      firstVictoryCoins = 100,
      replayVictoryCoins = 25;
  int get coinsEarned => (_data['coinsEarned'] as int?) ?? 0;

  Map<String, dynamic> _coinState(
    MzLevel level,
    int kills,
    bool won, {
    bool fresh = false,
    bool finished = false,
  }) {
    fresh =
        fresh ||
        _data['coinLevel'] != '${level.mode.name}:${level.seed}:${level.id}';
    final previousKills = fresh ? 0 : (_data['coinKills'] as int? ?? 0);
    final alreadyFinished = !fresh && _data['coinFinished'] == true;
    final killGain = math.max(0, kills - previousKills) * coinsPerKill;
    final victoryGain = finished && won && !alreadyFinished
        ? (level.mode == MzMode.campaign &&
                  (stars['${level.id}'] as int? ?? 0) == 0
              ? firstVictoryCoins
              : replayVictoryCoins)
        : 0;
    return {
      'coinsEarned': coinsEarned + killGain + victoryGain,
      'coinLevel': '${level.mode.name}:${level.seed}:${level.id}',
      'coinKills': math.max(previousKills, kills),
      'coinFinished': alreadyFinished || finished,
    };
  }

  bool get lion => _data['lion'] == true;
  bool get autoCollect => _data['auto'] == true;
  bool get reducedMotion => _data['reduced'] == true;
  int get survivalBest => (_data['survivalBest'] as int?) ?? 0;
  Map<String, dynamic> get stars => mzMap(_data['stars'] ?? {});
  int get highest {
    var id = 0;
    while (id < 50 && (stars['$id'] as int? ?? 0) > 0) {
      id++;
    }
    return id;
  }

  // Keep the original milestone counter for existing cards and ancestral unlocks.
  int get cemeteryHighest {
    var n = 0;
    while (n < 10 && (stars['${50 + n}'] as int? ?? 0) > 0) {
      n++;
    }
    return n;
  }

  int get campaignCompleted =>
      mzCampaign.where((l) => (stars['${l.id}'] as int? ?? 0) > 0).length;
  bool levelUnlocked(MzLevel level) {
    if ((stars['${level.id}'] as int? ?? 0) > 0) return true;
    if (level.world == MzWorld.cemetery) {
      return highest >= 10 && level.number <= cemeteryHighest + 1;
    }
    if (level.id >= 10 && highest == 10 && cemeteryHighest < 10) return false;
    return level.id <= highest;
  }

  bool worldUnlocked(MzWorld world) =>
      mzLevelsForWorld(world).any(levelUnlocked);
  int completedToward(int lastId) => mzCampaign
      .take(mzCampaignNumber(lastId))
      .where((l) => (stars['${l.id}'] as int? ?? 0) > 0)
      .length;

  List<MzCat> get deck => ((_data['deck'] as List?) ?? [0, 1, 2])
      .whereType<int>()
      .where((i) => i >= 0 && i < MzCat.values.length)
      .map((i) => MzCat.values[i])
      .toList();
  Map<String, dynamic>? get run =>
      _data['run'] == null ? null : mzMap(_data['run']);
  List<int> get pendingWorlds =>
      ((_data['pendingWorlds'] as List?) ?? []).cast<int>();
  void reload() {
    final raw = prefs.getString(key);
    recovery = null;
    try {
      _data = mzMap(jsonDecode(raw ?? '{}'));
      for (final name in [
        'cookies',
        'mints',
        'coinsEarned',
        'expenses',
        'coinKills',
        'survivalBest',
      ]) {
        final v = _data[name];
        if (v != null && (v is! int || v < 0)) {
          _data.remove(name);
          recovery = 'Se recuperó la campaña con sus datos válidos.';
        }
      }
      for (final name in ['stars', 'claims', 'run']) {
        if (_data[name] != null && _data[name] is! Map) {
          _data.remove(name);
          recovery = 'Se recuperó la campaña con sus datos válidos.';
          if (name == 'run') {
            _data['cookies'] = cookies + (_data['expenses'] as int? ?? 0);
            _data['expenses'] = 0;
          }
        }
      }
      final starMap = stars;
      starMap.removeWhere((k, v) {
        final invalid = v is! int || v < 0 || v > 3;
        if (invalid) recovery = 'Se recuperaron las estrellas válidas.';
        return invalid;
      });
      if (_data.containsKey('stars')) _data['stars'] = starMap;
      for (final name in ['deck', 'pendingWorlds']) {
        final value = _data[name];
        if (value == null) continue;
        if (value is! List) {
          _data.remove(name);
          recovery = 'Se recuperó la selección de campaña.';
          continue;
        }
        final limit = name == 'deck'
            ? MzCat.values.length
            : MzWorld.values.length;
        final valid = value
            .whereType<int>()
            .where((i) => i >= 0 && i < limit)
            .toList();
        if (valid.length != value.length) {
          _data[name] = valid;
          recovery = 'Se recuperó la selección de campaña.';
        }
      }
    } catch (_) {
      _data = {};
      recovery = 'El guardado no se pudo leer. Se conserva una copia.';
    }
    if (raw != null && recovery != null) prefs.setString('$key.recovery', raw);
  }

  Future<void> _write(Map<String, dynamic> Function() update) {
    final task = _pending.then((_) async {
      final next = update();
      try {
        if (!await prefs.setString(key, jsonEncode(next))) {
          throw StateError('No se pudo guardar la partida.');
        }
      } catch (_) {
        // SharedPreferences updates its local cache before the backend accepts
        // the write. Reopening the module must read the committed snapshot,
        // not an uncommitted paid action left in that cache.
        try {
          await prefs.reload();
        } catch (_) {
          // Preserve the original write error if the backend is also unreadable.
        }
        rethrow;
      }
      _data = next;
    });
    _pending = task.catchError((Object _) {});
    return task;
  }

  Future<void> configure({List<MzCat>? deck, bool? auto, bool? reduced}) =>
      _write(
        () => {
          ..._data,
          if (deck != null) 'deck': deck.map((d) => d.index).toList(),
          'auto': ?auto,
          'reduced': ?reduced,
        },
      );
  Future<void> checkpoint(MzSimulation sim, {int spent = 0}) {
    if (spent < 0 || spent > cookies) {
      throw StateError('Galletitas insuficientes.');
    }
    final snapshot = sim.toJson();
    final level = sim.level,
        kills = sim.kills,
        won = sim.won,
        ended = sim.ended;
    return _write(() {
      if (spent > cookies) throw StateError('Galletitas insuficientes.');
      return {
        ..._data,
        'cookies': cookies - spent,
        ..._coinState(level, kills, won, fresh: run == null && !ended),
        'run': snapshot,
        'expenses': (_data['expenses'] as int? ?? 0) + spent,
      };
    });
  }

  Future<void> abandon() =>
      _write(() => {..._data, 'run': null, 'expenses': 0});
  Future<void> unlockLion() async {
    if (lion || mints < 100 || highest < 30) return;
    await _write(
      () => lion ? {..._data} : {..._data, 'lion': true, 'mints': mints - 100},
    );
  }

  MzSimulation? resume() {
    if (run == null) return null;
    try {
      return MzSimulation.fromJson(run!);
    } catch (_) {
      recovery =
          'La partida suspendida necesita reiniciarse. Sus galletitas se devolverán.';
      return null;
    }
  }

  Future<void> recoverIncompatible() async {
    if (run != null && resume() == null) {
      await _write(
        () => {
          ..._data,
          'run': null,
          'cookies': cookies + (_data['expenses'] as int? ?? 0),
          'expenses': 0,
        },
      );
    }
  }

  Future<void> complete(MzSimulation sim) =>
      !sim.ended ? Future.value() : _write(() => _completion(sim));
  Map<String, dynamic> _completion(MzSimulation sim) {
    final nextStars = {...stars}, claims = mzMap(_data['claims'] ?? {});
    var gain = 0, mintGain = 0;
    final pending = [...pendingWorlds];
    var best = survivalBest;
    if (sim.won && sim.level.mode == MzMode.campaign) {
      final id = '${sim.level.id}';
      final int old = nextStars[id] as int? ?? 0;
      final improved = math.max(old, sim.stars);
      nextStars[id] = improved;
      if (old == 0) {
        gain += 100;
        if (sim.level.finale) {
          mintGain += 10;
          pending.add(sim.level.world.index);
        }
      }
      gain += (math.max(0, improved - math.max(1, old)) * 25).toInt();
    } else if (sim.won && sim.level.mode == MzMode.challenge) {
      final id = 'challenge:${sim.level.seed}';
      if (claims[id] != true) {
        claims[id] = true;
        gain += 100;
        mintGain += 5;
      }
    } else if (sim.level.mode == MzMode.survival) {
      best = math.max(best, sim.wave);
      for (var w = 5; w <= sim.wave; w += 5) {
        final id = 'survival:$w';
        if (claims[id] != true) {
          claims[id] = true;
          gain += 100;
          mintGain += 5;
        }
      }
    }
    return {
      ..._data,
      'stars': nextStars,
      ..._coinState(sim.level, sim.kills, sim.won, finished: true),
      'claims': claims,
      'cookies': cookies + gain,
      'mints': mints + mintGain,
      'run': null,
      'expenses': 0,
      'survivalBest': best,
      'pendingWorlds': pending.toSet().toList(),
    };
  }

  Future<void> acknowledgeWorld(int world) => _write(
    () => {
      ..._data,
      'pendingWorlds': pendingWorlds.where((w) => w != world).toList(),
    },
  );
}
