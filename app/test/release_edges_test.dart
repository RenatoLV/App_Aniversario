import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/bomber/bomber_match.dart';
import 'package:nuestro_rincon/bomber/bomber_simulation.dart';
import 'package:nuestro_rincon/leap_screen.dart';
import 'package:nuestro_rincon/local_vault.dart';
import 'package:nuestro_rincon/progress_sync.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferences that refuse the coins, like a phone without free space.
class _Refusing implements SharedPreferences {
  _Refusing(this._inner);
  final SharedPreferences _inner;
  bool refuse = true;
  @override
  Future<bool> setString(String key, String value) async =>
      refuse && key == 'rincon.v1' ? false : _inner.setString(key, value);
  @override
  Object? get(String key) => _inner.get(key);
  @override
  String? getString(String key) => _inner.getString(key);
  @override
  bool? getBool(String key) => _inner.getBool(key);
  @override
  int? getInt(String key) => _inner.getInt(key);
  @override
  double? getDouble(String key) => _inner.getDouble(key);
  @override
  List<String>? getStringList(String key) => _inner.getStringList(key);
  @override
  Set<String> getKeys() => _inner.getKeys();
  @override
  bool containsKey(String key) => _inner.containsKey(key);
  @override
  Future<bool> remove(String key) => _inner.remove(key);
  @override
  Future<void> reload() async {}
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

ProgressSummary _summary({int cards = 5, int bomber = 0, int space = 0}) =>
    ProgressSummary(
      cards: cards,
      candyLevel: 1,
      zombieLevels: 0,
      wordladyWins: 0,
      blockRecord: 0,
      bomberWins: bomber,
      spaceRecord: space,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('A paid trail that was not stored can be retried without coins', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({
      'rincon.v1': jsonEncode({
        'coins': 0,
        'gameRewards': ['trail:starlight'],
      }),
    });
    final store = GameStore(await SharedPreferences.getInstance());
    await t.pumpWidget(MaterialApp(home: LeapScreen(store: store)));
    await t.pump(const Duration(milliseconds: 300));
    final shop = find.textContaining('Tienda de estelas ·');
    await t.ensureVisible(shop);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(shop);
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    Future<bool> enabled(String price) async {
      final button = find.ancestor(
        of: find.textContaining(price),
        matching: find.byType(FilledButton),
      );
      await t.scrollUntilVisible(
        button,
        60,
        scrollable: find
            .descendant(
              of: find.byType(BottomSheet),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      return t.widget<FilledButton>(button).onPressed != null;
    }

    expect(await enabled('600'), isTrue, reason: 'ya se pagó');
    expect(await enabled('1.200'), isFalse);
    await t.pumpWidget(const SizedBox());
    store.dispose();
  });

  test('Old football receipts are trimmed as soon as the app opens', () async {
    SharedPreferences.setMockInitialValues({
      'rincon.v1': jsonEncode({
        'coins': 1,
        'footballClaims': {for (var i = 0; i < 400; i++) 'goal:$i': 3},
      }),
    });
    final prefs = await SharedPreferences.getInstance();
    final store = GameStore(prefs);
    await store.save();
    final core = jsonDecode(prefs.getString('rincon.v1')!) as Map;
    expect((core['footballClaims'] as Map).length, lessThan(5));
    store.dispose();
  });

  test('Saving a note does not hide that the coins were not saved', () async {
    SharedPreferences.setMockInitialValues({});
    final disk = _Refusing(await SharedPreferences.getInstance());
    final store = GameStore(disk)..coins = 9;
    await store.save();
    expect(store.saveError, isNotNull);
    await store.save(progress: false);
    expect(store.saveError, isNotNull);
    disk.refuse = false;
    await store.save();
    expect(store.saveError, isNull);
    store.dispose();
  });

  test('Bomber wins and the space record count when comparing saves', () {
    expect(_summary(bomber: 3).advancesBeyond(_summary()), isTrue);
    expect(_summary(space: 900).advancesBeyond(_summary()), isTrue);
    expect(_summary(cards: 6).advancesBeyond(_summary(bomber: 3)), isFalse);
  });

  testWidgets('Coming back with the options open keeps Bomber paused', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final store = GameStore(await SharedPreferences.getInstance());
    await t.pumpWidget(
      MaterialApp(
        home: BomberGameScreen(
          sim: BomberSimulation.training(now: 0),
          store: store,
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 100));
    bool paused() =>
        (t.state(find.byType(BomberGameScreen)) as dynamic).paused as bool;
    await t.tap(find.byTooltip('Opciones y cómo jugar'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(paused(), isTrue);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(paused(), isTrue);
    final resume = find.text('Reanudar');
    await t.ensureVisible(resume);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(resume);
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(paused(), isFalse);
    await t.pumpWidget(const SizedBox());
    store.dispose();
  });

  test(
    'If the move to the database breaks, no photo leaves its place',
    () async {
      SharedPreferences.setMockInitialValues({
        'bloc.media.a': 'AQID',
        'bloc.media.b': 'BAUG',
      });
      final prefs = await SharedPreferences.getInstance();
      final db = await newDatabaseFactoryMemory().openDatabase('vault');
      var writes = 0;
      StoreRef<String, String>('vault.v1').addOnChangesListener(db, (_, _) {
        if (++writes == 2) throw StateError('QuotaExceededError');
      });
      await expectLater(DatabaseVault.load(db, prefs), throwsStateError);
      expect(prefs.getString('bloc.media.a'), 'AQID');
      expect(prefs.getString('bloc.media.b'), 'BAUG');
    },
  );
}
