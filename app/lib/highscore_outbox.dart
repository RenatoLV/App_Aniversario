import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Saved bests are the durable queue; acknowledgements advance only on success.
class HighscoreOutbox {
  HighscoreOutbox(this.prefs);
  final SharedPreferences prefs;

  int _field(String key, String field) =>
      (jsonDecode(prefs.getString(key) ?? '{}') as Map)[field] as int? ?? 0;

  Map<String, int Function()> get _readers => {
    'blocks-v1': () => _field('rincon.v1', 'best'),
    'wordlady': () => _field('wordle.v1', 'wins'),
    'candy-churu-cat': () =>
        prefs.getInt('sweet.best') ?? _field('sweet.v1', 'score'),
    'ascenso-maruzon': () => prefs.getInt('leap.best') ?? 0,
  };

  Map<String, int> get scores =>
      _readers.map((id, read) => MapEntry(id, read()));

  Future<void> flush(
    String uid,
    Future<void> Function(String, int) submit, {
    required bool Function() isCurrentAccount,
  }) async {
    Object? failure;
    for (final entry in _readers.entries) {
      if (!isCurrentAccount()) return;
      final key = 'firebase.score.global.v2.$uid.${entry.key}';
      try {
        final value = entry.value();
        if (value <= (prefs.getInt(key) ?? 0)) continue;
        await submit(entry.key, value).timeout(const Duration(seconds: 15));
        if (!isCurrentAccount()) return;
        await prefs.setInt(key, value);
      } catch (error) {
        // One pending game must not prevent uploading the other three.
        failure ??= error;
      }
    }
    if (failure != null) throw failure;
  }
}
