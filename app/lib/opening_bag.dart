import 'dart:async';
import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

/// Every option comes out once before any repeats, never twice in a row.
/// With [prefs] and [key] the round goes on after closing the app.
class OpeningBag<T> {
  OpeningBag(this.values, {math.Random? random, this.prefs, this.key})
    : _random = random ?? math.Random() {
    final saved = key == null ? null : prefs?.getStringList(key!);
    if (saved == null || saved.isEmpty) return;
    T? find(String name) {
      for (final value in values) {
        if ('$value' == name) return value;
      }
      return null; // Removed in an update.
    }

    _last = find(saved.first);
    _left.addAll(saved.skip(1).map(find).whereType<T>());
  }

  final List<T> values;
  final SharedPreferences? prefs;
  final String? key;
  final math.Random _random;
  final _left = <T>[];
  T? _last;

  /// [avoid] is something just seen elsewhere, such as a song that two games
  /// share. It waits for its turn unless it is the only option.
  T next({T? avoid}) {
    bool fresh(T value) => value != _last && value != avoid;
    if (!_left.any(fresh)) {
      final rest = values.where((v) => !_left.contains(v)).toList()
        ..shuffle(_random);
      _left.insertAll(0, rest);
    }
    var at = _left.lastIndexWhere(fresh);
    if (at < 0) at = _left.lastIndexWhere((value) => value != _last);
    if (at < 0) at = _left.length - 1;
    final chosen = _last = _left.removeAt(at);
    if (key != null && prefs != null) {
      unawaited(
        prefs!.setStringList(key!, ['$chosen', for (final v in _left) '$v']),
      );
    }
    return chosen;
  }
}
