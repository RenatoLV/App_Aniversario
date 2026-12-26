import 'package:flutter/foundation.dart';
import 'package:sembast/sembast.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'local_vault_native.dart'
    if (dart.library.js_interop) 'local_vault_web.dart'
    as platform;

/// Large local values: bloc photos and recovery copies. A browser shares about
/// 5 MB of `localStorage` among every page of the site, so there they live in
/// IndexedDB. Phones keep using the preferences file.
abstract class LocalVault {
  Iterable<String> get keys;
  String? read(String key);
  Future<void> write(String key, String value);
  Future<void> remove(String key);

  static const prefixes = [
    'bloc.media.',
    'firebase.recovery.',
    'firebase.notes.recovery.',
  ];
  static bool holds(String key) => prefixes.any(key.startsWith);

  /// Never fails: without IndexedDB everything stays where it was.
  static Future<LocalVault> open(SharedPreferences prefs) async {
    try {
      final db = await platform.openVaultDatabase();
      if (db != null) return await DatabaseVault.load(db, prefs);
    } catch (error) {
      debugPrint('Almacén local: ${error.runtimeType}');
    }
    return PrefsVault(prefs);
  }
}

class PrefsVault implements LocalVault {
  PrefsVault(this.prefs);
  final SharedPreferences prefs;

  @override
  Iterable<String> get keys => prefs.getKeys().where(LocalVault.holds);
  @override
  String? read(String key) => prefs.getString(key);
  @override
  Future<void> write(String key, String value) async {
    if (!await prefs.setString(key, value)) throw StateError('adjunto');
  }

  @override
  Future<void> remove(String key) => prefs.remove(key);
}

class DatabaseVault implements LocalVault {
  DatabaseVault._(this._db, this._values);
  final Database _db;
  final Map<String, String> _values;
  static final _store = StoreRef<String, String>('vault.v1');

  /// Moves the old copies out of the preferences. They all enter the database
  /// together, and only then leave the preferences: a failure halfway keeps
  /// every copy where [PrefsVault] can still read it.
  static Future<DatabaseVault> load(
    Database db,
    SharedPreferences prefs,
  ) async {
    final vault = DatabaseVault._(db, {
      for (final row in await _store.find(db)) row.key: row.value,
    });
    final old = {
      for (final key in prefs.getKeys().where(LocalVault.holds))
        if (prefs.get(key) case final String value) key: value,
    };
    if (old.isEmpty) return vault;
    final missing = {
      for (final MapEntry(:key, :value) in old.entries)
        if (!vault._values.containsKey(key)) key: value,
    };
    await db.transaction((txn) async {
      for (final MapEntry(:key, :value) in missing.entries) {
        await _store.record(key).put(txn, value);
      }
    });
    vault._values.addAll(missing);
    for (final key in old.keys) {
      try {
        await prefs.remove(key);
      } catch (_) {
        // It is already in the database; the next start removes it.
      }
    }
    return vault;
  }

  @override
  Iterable<String> get keys => _values.keys;
  @override
  String? read(String key) => _values[key];
  @override
  Future<void> write(String key, String value) async {
    await _store.record(key).put(_db, value);
    _values[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    await _store.record(key).delete(_db);
    _values.remove(key);
  }
}
