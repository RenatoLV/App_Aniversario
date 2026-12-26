import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'backend.dart';
import 'highscore_outbox.dart';
import 'app_state.dart';
import 'local_vault.dart';
import 'trade_merge.dart';

enum ProgressDecision { keep, restore, upload, conflict }

ProgressDecision compareProgress(String local, String? base, String? remote) {
  if (remote == null) return ProgressDecision.upload;
  if (local == remote) return ProgressDecision.keep;
  if (local == base || local == '{}') return ProgressDecision.restore;
  if (remote == base) return ProgressDecision.upload;
  return ProgressDecision.conflict;
}

class ProgressSummary {
  const ProgressSummary({
    required this.cards,
    required this.candyLevel,
    required this.zombieLevels,
    required this.wordladyWins,
    required this.blockRecord,
    this.coins = 0,
    this.bomberWins = 0,
    this.spaceRecord = 0,
    this.leapRecord = 0,
    this.footballGoals = 0,
    this.clothes = 0,
  });

  factory ProgressSummary.fromPayload(String payload) {
    Map<String, dynamic> object(Object? raw) {
      if (raw is! String) return const {};
      try {
        final decoded = jsonDecode(raw);
        return decoded is Map<String, dynamic> ? decoded : const {};
      } on FormatException {
        return const {};
      }
    }

    int count(Object? value, {int fallback = 0}) =>
        value is int && value >= fallback ? value : fallback;
    int positiveEntries(Object? value) => value is Map
        ? value.values.where((entry) => entry is int && entry > 0).length
        : 0;

    final save = object(payload);
    final core = object(save['rincon.v1']);
    return ProgressSummary(
      cards: positiveEntries(core['cards']),
      // Replaying an old level is not losing the furthest one.
      candyLevel: math.max(
        count(object(save['sweet.v1'])['level'], fallback: 1),
        count(object(save['sweet.v1'])['highest'], fallback: 1),
      ),
      zombieLevels: positiveEntries(object(save['marusZombies.v1'])['stars']),
      wordladyWins: count(object(save['wordle.v1'])['wins']),
      blockRecord: count(core['best']),
      coins: count(core['coins']),
      bomberWins: count(
        core['bomberClaim'] is Map ? core['bomberClaim']['wins'] : null,
      ),
      spaceRecord: count(save['space.best']),
      leapRecord: count(save['leap.best']),
      footballGoals: count(core['footballGoals']),
      clothes: switch (core['catCare']) {
        {'ownedClothes': final List owned} => owned.length,
        _ => 0,
      },
    );
  }

  final int cards, candyLevel, zombieLevels, wordladyWins, blockRecord;
  final int coins, bomberWins, spaceRecord;
  final int leapRecord, footballGoals, clothes;

  bool advancesBeyond(ProgressSummary other) {
    final differences = [
      cards - other.cards,
      candyLevel - other.candyLevel,
      zombieLevels - other.zombieLevels,
      wordladyWins - other.wordladyWins,
      blockRecord - other.blockRecord,
      // Coins are left out: spending them is not losing progress.
      bomberWins - other.bomberWins,
      spaceRecord - other.spaceRecord,
      leapRecord - other.leapRecord,
      footballGoals - other.footballGoals,
      clothes - other.clothes,
    ];
    return differences.every((difference) => difference >= 0) &&
        differences.any((difference) => difference > 0);
  }
}

class ProgressReview {
  ProgressReview({
    required this.localPayload,
    required this.remotePayload,
    required this.revision,
    this.updatedAt,
  }) : local = ProgressSummary.fromPayload(localPayload),
       remote = ProgressSummary.fromPayload(remotePayload);

  final String localPayload, remotePayload;
  final int revision;
  final DateTime? updatedAt;
  final ProgressSummary local, remote;
}

/// Local preferences remain the durable offline save. A revision check prevents
/// two devices from silently replacing each other's progress.
class ProgressSync extends ChangeNotifier {
  ProgressSync(
    this.prefs,
    this.onRestore, {
    this.beforeRestore,
    LocalVault? vault,
  }) : vault = vault ?? PrefsVault(prefs);
  final LocalVault vault;
  final SharedPreferences prefs;
  final VoidCallback onRestore;
  final Future<void> Function()? beforeRestore;
  static const keys = [
    'rincon.v1',
    'wordle.v1',
    'wordle.hintDay',
    'wordle.hintsUsed',
    'sweet.v1',
    'sweet.best',
    'leap.best',
    'leap.last',
    'leap.trail',
    'leap.trails',
    'marusZombies.v1',
    'space.best',
    'space.unlocked',
    'space.cat',
  ];

  /// What the server accepts for one save.
  static const _maxPayload = 850000;
  Timer? _timer;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _subscription;
  String? _user;
  bool _busy = false;
  bool _remoteChanged = true;

  /// Última revisión ya leída o escrita aquí: su eco no obliga a releerla.
  int? _seenRevision;
  DateTime? _lastUpload;
  DateTime? _scoresRetryAt;
  Future<void>? _starting;
  bool _stopping = false;

  /// Jugando, el guardado cambia a cada momento; se sube agrupado.
  static const uploadInterval = Duration(minutes: 1);
  bool allowRestore = true;
  Completer<void>? _idle;
  String status = 'Guardado en este dispositivo';
  ProgressReview? _review;
  ProgressReview? get review => _review;
  DocumentReference<Map<String, dynamic>> get _ref => Backend.db
      .collection('players')
      .doc(_user)
      .collection('progress')
      .doc('current');

  String snapshot() {
    final data = <String, dynamic>{};
    for (final key in keys) {
      final value = prefs.get(key);
      if (value == null) continue;
      if (key == 'rincon.v1') {
        final core = jsonDecode(value as String) as Map<String, dynamic>;
        core.remove('notes');
        core.remove('dirtyNotes');
        data[key] = jsonEncode(core);
      } else {
        data[key] = value;
      }
    }
    return jsonEncode(data);
  }

  Future<void> prepareLocalAccount(String uid) async {
    await beforeRestore?.call();
    final owner = prefs.getString('firebase.owner');
    if (owner != null && owner != uid) {
      await prefs.setString(
        'firebase.account.$owner',
        jsonEncode({
          for (final key in [...keys, 'firebase.noteSpace', 'rincon.bloc.v1'])
            if (prefs.get(key) != null) key: prefs.get(key),
        }),
      );
      final archived =
          jsonDecode(prefs.getString('firebase.account.$uid') ?? '{}')
              as Map<String, dynamic>;
      for (final key in [...keys, 'firebase.noteSpace', 'rincon.bloc.v1']) {
        final value = archived[key];
        if (value is String) {
          await prefs.setString(key, value);
        } else if (value is int) {
          await prefs.setInt(key, value);
        } else if (value is List && value.every((item) => item is String)) {
          await prefs.setStringList(key, value.cast<String>());
        } else {
          await prefs.remove(key);
        }
      }
      onRestore();
    }
    await prefs.setString('firebase.owner', uid);
  }

  Future<void> start() =>
      _starting ??= _start().whenComplete(() => _starting = null);

  Future<void> _start() async {
    final uid = Backend.uid;
    if (uid == null || _user == uid) return;
    _timer?.cancel();
    await _subscription?.cancel();
    await prepareLocalAccount(uid);
    if (Backend.uid != uid) return;
    _user = uid;
    _stopping = false;
    _remoteChanged = true;
    _settled = null;
    _seenRevision = null;
    _lastUpload = null;
    _scoresRetryAt = null;
    _subscription = _ref.snapshots().listen(
      (doc) {
        if ((doc.data()?['revision'] ?? 0) == _seenRevision) return;
        _remoteChanged = true;
        sync();
      },
      onError: (_) {
        status = 'Guardado local · esperando conexión';
        notifyListeners();
      },
    );
    _timer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (appOnScreen) _tick();
    });
    unawaited(sync());
  }

  /// What the last clean check covered. Preferences return the same object until
  /// something is written, so comparing costs nothing.
  List<Object?>? _settled;
  List<Object?> get _raw => [for (final key in keys) prefs.get(key)];

  void _tick() {
    final settled = _settled;
    if (!_remoteChanged && settled != null) {
      final now = _raw;
      var same = true;
      for (var i = 0; same && i < now.length; i++) {
        same = identical(now[i], settled[i]) || now[i] == settled[i];
      }
      if (same) return;
    }
    final last = _lastUpload;
    if (!_remoteChanged &&
        last != null &&
        DateTime.now().difference(last) < uploadInterval) {
      return;
    }
    sync();
  }

  Future<bool> sync() async {
    if (_user == null || Backend.uid != _user || _busy || _stopping) {
      return false;
    }
    _busy = true;
    _idle = Completer<void>();
    final user = _user!;
    bool scoresPending = false;
    _settled = null;
    List<Object?>? raw;
    try {
      // A record just made may still be on its way to the preferences.
      try {
        await beforeRestore?.call();
      } catch (_) {} // The store already reports a save that failed.
      if (!_currentAccount(user)) return false;
      raw = _raw;
      final local = snapshot();
      final base = prefs.getString('firebase.base.$user');
      final retryAt = _scoresRetryAt;
      if (retryAt != null && DateTime.now().isBefore(retryAt)) {
        scoresPending = true;
      } else {
        try {
          await _syncScores();
          _scoresRetryAt = null;
        } catch (_) {
          scoresPending = true;
          _scoresRetryAt = DateTime.now().add(uploadInterval);
        }
      }
      if (!_currentAccount(user)) return false;
      if (_review?.localPayload == local && !_remoteChanged) return false;
      if (!_remoteChanged && local == base) {
        status = 'Progreso sincronizado';
        return false;
      }
      _remoteChanged = false;
      // Server reads ensure a stale cache cannot authorize an overwrite.
      final remote =
          (await _ref
                  .get(const GetOptions(source: Source.server))
                  .timeout(const Duration(seconds: 12)))
              .data();
      if (!_currentAccount(user)) return false;
      if (snapshot() != local) {
        _remoteChanged = true;
        return false;
      }
      _seenRevision = remote?['revision'] as int? ?? 0;
      final payload = remote?['payload'] as String?;
      switch (compareProgress(local, base, payload)) {
        case ProgressDecision.conflict:
        case ProgressDecision.restore:
          final revision = remote?['revision'] as int? ?? 0;
          // An unchanged snapshot must not create a second invitation.
          if (_review?.revision != revision ||
              _review?.remotePayload != payload ||
              _review?.localPayload != local) {
            _review = ProgressReview(
              localPayload: local,
              remotePayload: payload!,
              revision: revision,
              updatedAt: (remote?['updatedAt'] as Timestamp?)?.toDate(),
            );
          }
          status = 'Hay un guardado de tu cuenta para revisar';
        case ProgressDecision.upload:
          if (_review != null) return false;
          await _write(local, remote?['revision'] as int? ?? 0);
          status = 'Progreso sincronizado';
        case ProgressDecision.keep:
          _review = null;
          if (!await prefs.setString('firebase.base.$user', local)) {
            throw StateError('Guardado pendiente');
          }
          status = 'Progreso sincronizado';
      }
      return _review == null;
    } catch (error) {
      _remoteChanged = true;
      status =
          error is StateError && error.message == 'Guardado demasiado grande'
          ? 'El progreso supera el tamaño de sincronización. Tu copia local está guardada.'
          : 'Guardado local · sincronización pendiente';
      return false;
    } finally {
      if (scoresPending && _review == null) {
        status = 'Guardado local · récords pendientes de sincronizar';
      } else if (status == 'Progreso sincronizado') {
        _settled = raw;
      }
      _busy = false;
      _idle?.complete();
      _idle = null;
      notifyListeners();
    }
  }

  bool _currentAccount(String user) =>
      !_stopping && _user == user && Backend.uid == user;

  Future<void> _untilIdle() async {
    while (_busy) {
      await _idle?.future;
    }
  }

  /// Sends the records now, without waiting out an earlier failure.
  Future<bool> syncScoresNow() async {
    await _untilIdle();
    _scoresRetryAt = null;
    return sync();
  }

  /// Brings the cards the server has just moved. Returns false when something
  /// also changed here: the person then chooses in the usual review.
  Future<bool> pullAfterTrade() async {
    await _untilIdle();
    _remoteChanged = true;
    final confirmed = await sync();
    await _untilIdle();
    final found = _review, user = _user;
    if (found == null) return confirmed;
    if (user == null ||
        !allowRestore ||
        found.localPayload != prefs.getString('firebase.base.$user')) {
      return false;
    }
    _busy = true;
    _idle = Completer<void>();
    try {
      await _restore(found.remotePayload, expectedLocal: found.localPayload);
      _review = null;
      status = 'Progreso sincronizado';
      return true;
    } catch (_) {
      return false;
    } finally {
      _busy = false;
      _idle?.complete();
      _idle = null;
      notifyListeners();
    }
  }

  Future<void> flushForTrade() async {
    if (Backend.uid == null) throw StateError('Inicia sesión con Google.');
    await start();
    await _untilIdle();
    _remoteChanged = true;
    final confirmed = await sync();
    if (!confirmed ||
        _review != null ||
        prefs.getString('firebase.base.$_user') != snapshot()) {
      throw StateError(
        'Sincroniza o recupera tu progreso antes de intercambiar.',
      );
    }
  }

  Future<void> _write(
    String payload,
    int revision, {
    bool rememberBase = true,
  }) async {
    final user = _user;
    if (user == null || !_currentAccount(user)) {
      throw StateError('La sesión cambió');
    }
    final ref = _ref;
    if (utf8.encode(payload).length >= _maxPayload) {
      throw StateError('Guardado demasiado grande');
    }
    // El eco puede llegar antes de que termine la transacción.
    _seenRevision = revision + 1;
    try {
      await _commit(ref, user, payload, revision);
    } catch (_) {
      _seenRevision = null;
      rethrow;
    }
    _lastUpload = DateTime.now();
    if (rememberBase && _currentAccount(user)) {
      await _confirmed(prefs.setString('firebase.base.$user', payload));
    }
  }

  Future<void> _commit(
    DocumentReference<Map<String, dynamic>> ref,
    String user,
    String payload,
    int revision,
  ) async {
    await Backend.db.runTransaction(
      (tx) async {
        final current = (await tx.get(ref)).data();
        if (!_currentAccount(user)) throw StateError('La sesión cambió');
        if ((current?['revision'] ?? 0) != revision) {
          throw StateError('Nueva revisión remota');
        }
        tx.set(ref, {
          'payload': payload,
          'revision': revision + 1,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      },
      timeout: const Duration(seconds: 12),
      maxAttempts: 3,
    );
  }

  Future<void> _confirmed(Future<bool> write) async {
    if (!await write) {
      await prefs.reload();
      throw StateError('No se pudo confirmar el guardado local.');
    }
  }

  Future<void> _put(String key, Object? value) => _confirmed(switch (value) {
    null => prefs.remove(key),
    final String text => prefs.setString(key, text),
    final int number => prefs.setInt(key, number),
    final List list when list.every((entry) => entry is String) =>
      prefs.setStringList(key, list.cast<String>()),
    _ => throw const FormatException('Guardado incompatible'),
  });

  Future<void> _syncScores() async {
    final user = _user!;
    await HighscoreOutbox(prefs).flush(
      user,
      Backend.submitHighscore,
      isCurrentAccount: () =>
          !_stopping && _user == user && Backend.uid == user,
    );
  }

  Future<void> _restore(String payload, {String? expectedLocal}) async {
    final user = _user;
    await beforeRestore?.call();
    if (user == null || !_currentAccount(user)) {
      throw StateError('La sesión cambió');
    }
    if (!allowRestore) {
      throw StateError('Recuperación aplazada hasta volver al menú');
    }
    if (expectedLocal != null && snapshot() != expectedLocal) {
      throw StateError('El progreso local cambió durante la recuperación');
    }
    final data = jsonDecode(payload) as Map<String, dynamic>;
    final coreJson = data['rincon.v1'];
    if (coreJson is String && !prefs.containsKey('rincon.bloc.v1')) {
      final core = jsonDecode(coreJson) as Map<String, dynamic>;
      final current =
          jsonDecode(prefs.getString('rincon.v1') ?? '{}')
              as Map<String, dynamic>;
      core['notes'] = current['notes'] ?? [];
      core['dirtyNotes'] = current['dirtyNotes'] ?? [];
      data['rincon.v1'] = jsonEncode(core);
    }
    final baseKey = 'firebase.base.$user';
    final previous = {
      for (final key in [...keys, baseKey]) key: prefs.get(key),
    };
    await _keepRecoveryCopy(snapshot());
    if (!_currentAccount(user) ||
        (expectedLocal != null && snapshot() != expectedLocal)) {
      throw StateError('El progreso cambió durante la recuperación');
    }
    try {
      for (final key in keys) {
        if (!_currentAccount(user)) throw StateError('La sesión cambió');
        // Older backups never included Miau Invaders.
        if (key.startsWith('space.') && !data.containsKey(key)) continue;
        await _put(key, data[key]);
      }
      if (!_currentAccount(user)) throw StateError('La sesión cambió');
      await _put(baseKey, payload);
    } catch (_) {
      if (prefs.getString('firebase.owner') == user) {
        for (final entry in previous.entries) {
          await _put(entry.key, entry.value);
        }
      }
      rethrow;
    }
    onRestore();
  }

  /// Only the two latest copies: they are whole saves and filled the device.
  Future<void> _keepRecoveryCopy(String save) async {
    const prefix = 'firebase.recovery.';
    await vault.write('$prefix${DateTime.now().millisecondsSinceEpoch}', save);
    final copies = vault.keys.where((key) => key.startsWith(prefix)).toList()
      ..sort();
    for (final old in copies.reversed.skip(2)) {
      await vault.remove(old);
    }
  }

  Future<bool> resolve(
    ProgressReview expected, {
    required bool keepLocal,
  }) async {
    if (_busy) await _idle?.future;
    final user = _user;
    if (user == null ||
        !_currentAccount(user) ||
        !identical(_review, expected) ||
        _busy ||
        !allowRestore) {
      return false;
    }
    _busy = true;
    _idle = Completer<void>();
    var refresh = false;
    try {
      final remote =
          (await _ref
                  .get(const GetOptions(source: Source.server))
                  .timeout(const Duration(seconds: 12)))
              .data();
      if (!_currentAccount(user)) return false;
      final local = snapshot();
      if (remote?['payload'] != expected.remotePayload ||
          (remote?['revision'] ?? 0) != expected.revision ||
          local != expected.localPayload) {
        _review = null;
        _remoteChanged = true;
        refresh = true;
        status = 'Los guardados cambiaron. Revísalos antes de elegir.';
        return false;
      }
      final archive = Backend.db.batch();
      final pair = _ref.collection('recovery').doc().id;
      final serverPayload = expected.remotePayload;
      for (final copy in [
        // A local save too big for the cloud must not block recovering from it:
        // [_restore] keeps that copy on this device.
        if (keepLocal || utf8.encode(local).length < _maxPayload)
          ('local', local),
        ('remote', serverPayload),
      ]) {
        archive.set(_ref.collection('recovery').doc('$pair-${copy.$1}'), {
          'payload': copy.$2,
          'conflictId': pair,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      await archive.commit().timeout(const Duration(seconds: 12));
      if (!_currentAccount(user) || !allowRestore || snapshot() != local) {
        throw StateError('El progreso cambió');
      }
      if (keepLocal) {
        final merged = mergeTradeReceipts(local, serverPayload);
        await _write(merged, expected.revision, rememberBase: merged == local);
        if (merged != local) await _restore(merged, expectedLocal: local);
      } else {
        await _restore(serverPayload, expectedLocal: local);
      }
      _review = null;
      status = 'Progreso sincronizado · copia de recuperación conservada';
      return true;
    } catch (_) {
      status =
          'No se pudo resolver aún. Conservamos ambos avances; revisa la conexión.';
      return false;
    } finally {
      _busy = false;
      _idle?.complete();
      _idle = null;
      notifyListeners();
      if (refresh) unawaited(sync());
    }
  }

  Future<void> stop() async {
    // A start still running would undo this right after.
    try {
      await _starting;
    } catch (_) {}
    _stopping = true;
    _timer?.cancel();
    await _subscription?.cancel();
    await _idle?.future;
    _user = null;
    _review = null;
    status = 'Guardado en este dispositivo';
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _subscription?.cancel();
    super.dispose();
  }
}
