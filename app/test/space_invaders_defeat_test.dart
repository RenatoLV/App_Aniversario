import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_game.dart';
import 'menu_test_profiles.dart';
import 'space_invaders_campaign_test.dart' show capture, gameOf, openScreen;

/// Loses the last heart to a real shot.
Future<void> lose(WidgetTester tester) async {
  final game = gameOf(tester)
    ..lives = 1
    ..shield = false;
  game.bullets.add(
    SpaceBullet(
      x: game.playerX,
      y: SpaceInvadersGame.playerY,
      vx: 0,
      vy: 1,
      fromPlayer: false,
    ),
  );
  await tester.pump(const Duration(milliseconds: 20));
  expect(game.defeat, SpaceDefeat.shot);
}

Future<void> start(WidgetTester tester) async {
  await tester.ensureVisible(find.text('¡Despegar!'));
  await tester.tap(find.text('¡Despegar!'));
  await tester.pump(const Duration(milliseconds: 20));
}

void main() {
  for (final (size, scale) in menuProfiles) {
    testWidgets('Losing to a boss tells how close it was at $size x$scale', (
      tester,
    ) async {
      final store = await prepareMenu(tester, size, scale);
      addTearDown(store.dispose);
      await store.prefs.setInt('space.best', 16000);
      await openScreen(tester, store);
      final before = store.coins;
      await start(tester);
      final game = gameOf(tester)
        ..spawnStage(4, 3)
        ..skipEntrances()
        ..score = 17000
        ..coinsCollected = 388
        ..bestCombo = 14;
      final boss = game.activeBoss!;
      boss.hp = (boss.maxHp * .4).round();
      await lose(tester);
      await tester.pump(const Duration(milliseconds: 400));
      await capture(tester, '${size.width.toInt()}-defeat-start');
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();

      expect(find.text('¡Nuevo récord!'), findsOneWidget);
      expect(find.text('17.000'), findsWidgets);
      expect(find.text('1.000 más que tu récord anterior'), findsOneWidget);
      expect(find.textContaining('solo le quedaba 40 % de vida'), findsOneWidget);
      // Shows what was really paid, not only what was picked up.
      expect(find.text('+${store.coins - before}'), findsOneWidget);
      expect(store.coins - before, greaterThan(388));
      await capture(tester, '${size.width.toInt()}-defeat');

      for (final label in ['Reintentar nivel 4', 'Elegir nivel', 'Volver']) {
        final button = find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        );
        // In sight without scrolling.
        expect(button.hitTestable(), findsOneWidget, reason: label);
        expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
      }
      expect(tester.takeException(), isNull);

      // Started from level 1, but it goes back to where the run was lost.
      await tester.tap(find.text('Reintentar nivel 4'));
      await tester.pump(const Duration(milliseconds: 20));
      expect((gameOf(tester).level, gameOf(tester).lives), (4, 3));
      expect(gameOf(tester).score, 0);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('A landing is explained, since hearts may be left', (
    tester,
  ) async {
    final store = await prepareMenu(tester, const Size(390, 844), 1);
    addTearDown(store.dispose);
    await store.prefs.setInt('space.best', 500);
    await openScreen(tester, store, still: true);
    await start(tester);
    final game = gameOf(tester)
      ..skipEntrances()
      ..score = 380;
    for (final enemy in game.enemies) {
      enemy.y = 430;
    }
    game.enemies.last.x = SpaceInvadersGame.arenaWidth;
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 20));
    expect(game.defeat, SpaceDefeat.landed);
    expect(find.text('¡Aterrizaron!'), findsOneWidget);
    expect(find.textContaining('aunque te queden corazones'), findsOneWidget);
    expect(find.textContaining('para tu récord'), findsOneWidget);
    await capture(tester, '390-landed');
    await tester.pumpWidget(const SizedBox());
  });
}
