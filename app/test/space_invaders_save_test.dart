import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/progress_sync.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_game.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_painter.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_screen.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'menu_test_profiles.dart';

SpaceInvadersGame gameOf(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<SpaceInvadersPainter>()
    .single
    .game;

Future<GameStore> startRun(WidgetTester tester) async {
  final store = await prepareMenu(tester, const Size(390, 844), 1);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });
  await tester.pumpWidget(MaterialApp(home: SpaceInvadersScreen(store: store)));
  await tester.pump();
  await tester.ensureVisible(find.text('¡Despegar!'));
  await tester.tap(find.text('¡Despegar!'));
  await tester.pump(const Duration(milliseconds: 20));
  await tester.pump(const Duration(milliseconds: 20));
  return store;
}

List<String> savedRewards(GameStore store) => List<String>.from(
  jsonDecode(store.prefs.getString('rincon.v1')!)['gameRewards'] as List,
);

void main() {
  testWidgets('Collected coins pay once without growing the save', (
    tester,
  ) async {
    final store = await startRun(tester);
    final before = store.coins;
    for (var i = 1; i <= 20; i++) {
      final game = gameOf(tester);
      game.enemies.removeWhere((e) => e.kind == SpaceEnemyKind.ufo);
      game.coinDrops
        ..clear()
        ..add(SpaceCoinDrop(x: game.playerX, y: SpaceInvadersGame.playerY));
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.text('${i * 5}'), findsWidgets);
    }
    // They reach the wallet together, here because the run stops.
    expect(store.coins, lessThan(before + 100));
    await tester.tap(find.byTooltip('Pausar'));
    await tester.pump();
    expect(store.coins, before + 100);
    await store.save(mural: false);
    expect(
      jsonDecode(store.prefs.getString('rincon.v1')!)['coins'],
      before + 100,
    );
    expect(savedRewards(store).where((id) => id.startsWith('space:')), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Leaving mid-run keeps the record', (tester) async {
    final store = await startRun(tester);
    gameOf(tester).score = 777;
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(store.prefs.getInt('space.best'), 777);
  });

  testWidgets('Backgrounding and restarting keep the record', (tester) async {
    final store = await startRun(tester);
    gameOf(tester).score = 640;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(store.prefs.getInt('space.best'), 640);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    gameOf(tester).score = 900;
    await tester.tap(find.text('Reiniciar'));
    await tester.pump();
    expect(store.prefs.getInt('space.best'), 900);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Backgrounding an already paused run keeps the record', (
    tester,
  ) async {
    final store = await startRun(tester);
    gameOf(tester).score = 510;
    await tester.tap(find.byTooltip('Pausar'));
    await tester.pump();
    expect(store.prefs.getInt('space.best'), isNull);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(store.prefs.getInt('space.best'), 510);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(const SizedBox());
  });

  test('Old per-coin receipts are dropped and other rewards survive', () async {
    SharedPreferences.setMockInitialValues({
      'rincon.v1': jsonEncode({
        'coins': 90,
        'gameRewards': [
          'space:1766:coin:1',
          'space:1766:wave:1',
          'space:1766:score',
          'achievement:sweet:5',
          'marus:level:1',
        ],
      }),
    });
    final store = GameStore(await SharedPreferences.getInstance());
    addTearDown(store.dispose);
    await store.save(mural: false);
    expect(savedRewards(store), ['achievement:sweet:5', 'marus:level:1']);
    expect(store.coins, 90);
    expect(store.saveError, isNull);
  });

  test(
    'Record, levels and pilot are backed up and isolated by account',
    () async {
      SharedPreferences.setMockInitialValues({
        'firebase.owner': 'alice',
        'space.best': 4200,
        'space.unlocked': 4,
        'space.cat': 'lady',
      });
      final prefs = await SharedPreferences.getInstance();
      final sync = ProgressSync(prefs, () {});
      addTearDown(sync.dispose);
      expect(jsonDecode(sync.snapshot()), {
        'space.best': 4200,
        'space.unlocked': 4,
        'space.cat': 'lady',
      });
      await sync.prepareLocalAccount('bob');
      expect(prefs.getInt('space.best'), isNull);
      await sync.prepareLocalAccount('alice');
      expect(prefs.getInt('space.best'), 4200);
      expect(prefs.getInt('space.unlocked'), 4);
      expect(prefs.getString('space.cat'), 'lady');
    },
  );
}
