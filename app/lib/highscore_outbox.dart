import 'dart:async';
import 'dart:convert';
import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:shared_preferences/shared_preferences.dart';

/// Saved bests are the durable queue; acknowledgements advance only on success.
class HighscoreOutbox {
  HighscoreOutbox(this.prefs);
  final SharedPreferences prefs;

  Map _object(String key) => jsonDecode(prefs.getString(key) ?? '{}') as Map;
  int _field(String key, String field) => _object(key)[field] as int? ?? 0;

  Map<String, int Function()> get _readers => {
    'blocks-v1': () => _field('rincon.v1', 'best'),
    'wordlady': () => _field('wordle.v1', 'wins'),
    'candy-churu-cat': () =>
        prefs.getInt('sweet.best') ?? _field('sweet.v1', 'score'),
    'ascenso-maruzon': () => prefs.getInt('leap.best') ?? 0,
    'miau-invaders': () => prefs.getInt('space.best') ?? 0,
    'marus-zombies': () {
      final stars = _object('marusZombies.v1')['stars'];
      return stars is Map
          ? stars.values.whereType<int>().fold(0, (sum, n) => sum + n)
          : 0;
    },
    'football': () => _field('rincon.v1', 'footballBestStreak'),
    'bomber-miau': () {
      final save = _object('rincon.v1'),
          rewards = save['gameRewards'],
          claim = save['bomberClaim'];
      final wins = claim is Map ? claim['wins'] : null;
      // Until the store saves again, older wins are still separate receipts.
      return (wins is int ? wins : 0) +
          (rewards is List
              ? rewards
                    .whereType<String>()
                    .where(
                      (id) => id.startsWith('bomber:') && id.endsWith(':win'),
                    )
                    .length
              : 0);
    },
  };

  static bool _offline(Object error) =>
      error is TimeoutException ||
      error is FirebaseException && error.code == 'unavailable';

  Map<String, int> get scores =>
      _readers.map((id, read) => MapEntry(id, read()));

  /// Same values, skipping the games whose save cannot be read.
  Map<String, int> get safeScores {
    final result = <String, int>{};
    for (final entry in _readers.entries) {
      try {
        result[entry.key] = entry.value();
      } catch (_) {
        // The game itself recovers or resets its own save.
      }
    }
    return result;
  }

  Future<void> flush(
    String uid,
    Future<void> Function(String, int) submit, {
    required bool Function() isCurrentAccount,
  }) async {
    Object? failure;
    for (final entry in _readers.entries) {
      if (!isCurrentAccount()) return;
      // v3 vuelve a enviar todo una vez: corrige récords con el nombre de Google.
      final key = 'firebase.score.global.v3.$uid.${entry.key}';
      try {
        final value = entry.value();
        if (value <= (prefs.getInt(key) ?? 0)) continue;
        await submit(entry.key, value).timeout(const Duration(seconds: 15));
        if (!isCurrentAccount()) return;
        await prefs.setInt(key, value);
      } catch (error) {
        // One pending game must not prevent uploading the others...
        failure ??= error;
        // ...but without a connection every one of them would time out.
        if (_offline(error)) break;
      }
    }
    if (failure != null) throw failure;
  }
}
