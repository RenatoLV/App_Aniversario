import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sembast/sembast.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'local_lucky_wallet.dart';
import 'lucky_database.dart';

String luckyDay(DateTime d) =>
    '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

/// The two facts of the casino that the menu shows: chips and the day of the
/// last free spin. Opening the database only for them reads every ticket and
/// spin ever kept, so a copy stays in the preferences.
///
/// It is only for looking: the database decides every payment.
class LuckyMirror {
  static const _key = 'lucky.menu.v1';
  static final wheel = luckyRecords.record('wheel.daily.v1');
  static final changes = ValueNotifier<({int chips, String? wheelDay})?>(null);
  static SharedPreferences? _prefs;
  static Database? _watched;
  static final _watches = <StreamSubscription<Object?>>[];

  static void restore(SharedPreferences prefs) {
    if (identical(_prefs, prefs)) return;
    _prefs = prefs;
    changes.value = null;
    try {
      final saved = jsonDecode(prefs.getString(_key) ?? 'null');
      if (saved is Map && saved['chips'] is int) {
        changes.value = (
          chips: saved['chips'] as int,
          wheelDay: saved['wheel'] as String?,
        );
      }
    } catch (_) {
      // Unreadable: the database fills it again.
    }
  }

  /// Follows [db] from now on, whoever opened it.
  static void watch(Database db) {
    if (identical(_watched, db)) return;
    _watched = db;
    for (final old in _watches) {
      unawaited(old.cancel());
    }
    _watches
      ..clear()
      ..addAll([
        LocalLuckyWallet.record.onSnapshot(db).listen((_) => _queue(db)),
        wheel.onSnapshot(db).listen((_) => _queue(db)),
      ]);
  }

  /// One copy after another, so an older one never lands on top.
  static Future<void> _last = Future.value();
  static void _queue(Database db) => _last = _last.then((_) => _copy(db));

  static Future<void> _copy(Database db) async {
    try {
      final balance = (await LocalLuckyWallet.record.get(db))?['balance'];
      final day = (await wheel.get(db))?['day'];
      if (!identical(_watched, db)) return;
      final next = (
        chips: balance is int ? balance : 500,
        wheelDay: day is String ? day : null,
      );
      if (next == changes.value) return;
      changes.value = next;
      await _prefs?.setString(
        _key,
        jsonEncode({'chips': next.chips, 'wheel': next.wheelDay}),
      );
    } catch (_) {
      // Closed or full: the copy is refreshed next time.
    }
  }
}
