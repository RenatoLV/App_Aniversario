import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/local_vault.dart';
import 'package:nuestro_rincon/progress_sync.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A browser whose storage has no room left for photos.
class _FullVault extends PrefsVault {
  _FullVault(super.prefs);
  @override
  Future<void> write(String key, String value) =>
      throw StateError('QuotaExceededError');
}

Future<SharedPreferences> _prefs([Map<String, Object> values = const {}]) {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

Map<String, dynamic> _core(SharedPreferences prefs) =>
    jsonDecode(prefs.getString('rincon.v1')!) as Map<String, dynamic>;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('A photo that does not fit never blocks coins or purchases', () async {
    final prefs = await _prefs();
    final store = GameStore(prefs, vault: _FullVault(prefs))..coins = 100;
    store.notes.add(PocketNote('foto', .1, .1, imageBase64: 'AQID'));
    await store.save();
    expect(store.muralError, isNotNull);
    expect(store.saveError, isNull);
    expect(_core(prefs)['coins'], 100);
    expect(await store.debitOnce('compra', 40), isTrue);
    expect(_core(prefs)['coins'], 60);
    store.dispose();
  });

  test('Old saves keep their notes if the photo cannot be moved', () async {
    final raw = jsonEncode({
      'coins': 10,
      'notes': [PocketNote('foto', .1, .1, imageBase64: 'AQID').toJson()],
    });
    final prefs = await _prefs({'rincon.v1': raw});
    final store = GameStore(prefs, vault: _FullVault(prefs));
    await store.save();
    expect(store.saveError, isNotNull);
    expect(prefs.getString('rincon.v1'), raw);
    store.dispose();
  });

  test('Photos and recovery copies move to the database once', () async {
    final prefs = await _prefs({
      'bloc.media.a': 'AQID',
      'firebase.recovery.1': '{}',
      'rincon.v1': '{"coins":5}',
    });
    final db = await newDatabaseFactoryMemory().openDatabase('vault');
    final vault = await DatabaseVault.load(db, prefs);
    expect(vault.read('bloc.media.a'), 'AQID');
    expect(prefs.containsKey('bloc.media.a'), isFalse);
    expect(prefs.containsKey('firebase.recovery.1'), isFalse);
    expect(prefs.getString('rincon.v1'), isNotNull);
    final again = await DatabaseVault.load(db, prefs);
    expect(again.read('bloc.media.a'), 'AQID');
  });

  test('Photos of another account on this device are kept', () async {
    final prefs = await _prefs({
      'bloc.media.ana-1': 'AQID',
      'bloc.media.suelta-1': 'BAUG',
      'firebase.account.ana': jsonEncode({
        'rincon.bloc.v1': jsonEncode({
          'notes': [
            {'text': '', 'x': 0, 'y': 0, 'imageKey': 'bloc.media.ana-1'},
          ],
        }),
      }),
    });
    final store = GameStore(prefs);
    await store.save();
    expect(prefs.containsKey('bloc.media.ana-1'), isTrue);
    expect(prefs.containsKey('bloc.media.suelta-1'), isFalse);
    store.dispose();
  });

  test('A damaged mural no longer stops the cleaning of photos', () async {
    final prefs = await _prefs({
      'rincon.v1': '{"coins":5}',
      '${GameStore.muralKey}.recovery': '{"imageKey":"bloc.media.rota-1"',
      'bloc.media.rota-1': 'AQID',
      'bloc.media.vieja-1': 'BAUG',
    });
    final store = GameStore(prefs);
    await store.save();
    expect(prefs.containsKey('bloc.media.rota-1'), isTrue);
    expect(prefs.containsKey('bloc.media.vieja-1'), isFalse);
    store.dispose();
  });

  test('Receipts stop growing and the current ones still count', () async {
    final prefs = await _prefs({
      'rincon.v1': jsonEncode({
        'coins': 100000,
        'gameRewards': [
          GameStore.maruversaryGiftId,
          for (var i = 0; i < 400; i++) 'wordle.hint:$i:0',
          for (var i = 0; i < 400; i++) 'chips:yo:$i',
        ],
        'wordleRewards': [for (var i = 0; i < 400; i++) '$i'],
        'footballClaims': {for (var i = 0; i < 400; i++) 'goal:$i': 3},
      }),
    });
    final store = GameStore(prefs);
    for (var i = 400; i < 440; i++) {
      expect(await store.buyWordleHint('$i', 1), isTrue);
      await store.rewardWordle('$i');
      await store.recordFootballGoal('goal:$i:1', 1);
    }
    final core = _core(prefs);
    expect((core['gameRewards'] as List).length, lessThan(20));
    expect((core['wordleRewards'] as List).length, lessThan(10));
    expect((core['footballClaims'] as Map).length, lessThan(5));
    expect(store.maruversaryGiftClaimed, isTrue);
    // The last round and the last purchase cannot be charged or paid twice.
    final coins = store.coins;
    expect(store.hasDebit('wordle.hint:439:1'), isTrue);
    expect(store.hasDebit('chips:yo:399'), isTrue);
    await store.rewardWordle('439');
    await store.recordFootballGoal('goal:439:1', 1);
    expect(store.coins, coins);
    store.dispose();
  });

  test('Save comparison shows coins, Bomber and Miau Invaders', () {
    final summary = ProgressSummary.fromPayload(
      jsonEncode({
        'rincon.v1': jsonEncode({
          'coins': 70,
          'bomberClaim': {'wins': 3},
        }),
        'space.best': 4200,
      }),
    );
    expect(summary.coins, 70);
    expect(summary.bomberWins, 3);
    expect(summary.spaceRecord, 4200);
  });
}
