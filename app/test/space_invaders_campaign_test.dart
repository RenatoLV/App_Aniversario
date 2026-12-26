import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_game.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_painter.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_screen.dart';
import 'package:nuestro_rincon/store.dart';
import 'menu_test_profiles.dart';

/// `--dart-define=SPACE_CAPTURE=<folder>` writes PNGs for visual review.
const captureTo = String.fromEnvironment('SPACE_CAPTURE');

Future<void> capture(WidgetTester tester, String name) async {
  if (captureTo.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('shot')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$captureTo/$name.png').writeAsBytes(png!.buffer.asUint8List());
    image.dispose();
  });
}

SpaceInvadersGame gameOf(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<SpaceInvadersPainter>()
    .single
    .game;

Future<void> openScreen(
  WidgetTester tester,
  GameStore store, {
  bool still = false,
}) async {
  await tester.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('shot'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Nunito'),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: still),
          child: child!,
        ),
        home: SpaceInvadersScreen(store: store),
      ),
    ),
  );
  await tester.pump();
}

/// Leaves a run one frame after the last boss falls; returns the coins held
/// just before that (the jump to the boss itself pays for a wave).
Future<int> beatLastBoss(WidgetTester tester, GameStore store) async {
  await tester.ensureVisible(find.text('¡Despegar!'));
  await tester.tap(find.text('¡Despegar!'));
  await tester.pump(const Duration(milliseconds: 20));
  final game = gameOf(tester)..spawnStage(5, 3);
  await tester.pump(const Duration(milliseconds: 20));
  final before = store.coins;
  game.enemies.clear();
  await tester.pump(const Duration(milliseconds: 20));
  expect(game.campaignCompleted, isTrue);
  return before;
}

Future<void> celebrate(WidgetTester tester) async {
  for (var i = 0; i < 100 && !gameOf(tester).victory; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
  await tester.pump(const Duration(milliseconds: 40));
}

int bunkerHp(SpaceInvadersGame game) =>
    game.bunkers.fold(0, (sum, block) => sum + block.hp);

void main() {
  test('Own shots fly through the bunker and hit the enemy behind it', () {
    final game = SpaceInvadersGame(seed: 4)..skipEntrances();
    final full = bunkerHp(game);
    final target = game.enemies.first;
    game.enemies
      ..clear()
      ..add(target);
    target
      ..x = game.playerX
      ..y = 330
      ..hp = 1;
    expect(game.tryFire(), isTrue);
    for (var i = 0; i < 60 && game.enemies.contains(target); i++) {
      game.bullets.removeWhere((b) => !b.fromPlayer);
      game.step(1 / 60);
    }
    expect(game.enemies.contains(target), isFalse);
    expect(bunkerHp(game), full);
  });

  test('Enemy shots still wear the bunkers down', () {
    final game = SpaceInvadersGame(seed: 4);
    final full = bunkerHp(game);
    game.bullets.add(
      SpaceBullet(x: 180, y: 370, vx: 0, vy: 200, fromPlayer: false),
    );
    for (var i = 0; i < 20; i++) {
      game.step(1 / 60);
    }
    expect(bunkerHp(game), lessThan(full));
  });

  test('The last boss ends the campaign, keeps his coins and can go on', () {
    final game = SpaceInvadersGame(startingLevel: 5, seed: 9)..spawnStage(5, 3);
    game.enemies.clear();
    game.coinDrops.add(SpaceCoinDrop(x: 20, y: 60, vy: 1));
    game.step(.02);
    expect(game.campaignCompleted, isTrue);
    expect(game.victory, isFalse); // Fireworks first.
    expect((game.level, game.wave), (5, 16));
    for (var i = 0; i < 200; i++) {
      game.step(.02);
    }
    expect(game.victory, isTrue);
    expect(game.coinsCollected, 5);
    expect(game.enemies, isEmpty);
    expect(game.over, isFalse);

    game.continueAfterVictory();
    expect(game.victory, isFalse);
    expect((game.level, game.waveInLevel, game.wave), (6, 1, 16));
    expect(game.enemies, isNotEmpty);
  });

  for (final (size, scale) in menuProfiles) {
    testWidgets('Ending pays once and stays usable at $size x$scale', (
      tester,
    ) async {
      final store = await prepareMenu(tester, size, scale);
      addTearDown(store.dispose);
      final tag = '${size.width.toInt()}';
      await openScreen(tester, store);
      final before = await beatLastBoss(tester, store);
      // Paid when the boss falls: 60 for him and 1000 for the campaign.
      expect(store.coins, before + 1060);
      expect(
        store.achievementUnlocked(GameStore.spaceCampaignAchievement),
        isTrue,
      );
      await tester.pump(const Duration(milliseconds: 500));
      await capture(tester, '$tag-fireworks');
      gameOf(tester).score = 3000;
      await celebrate(tester);
      expect(find.text('¡Galaxia a salvo!'), findsOneWidget);
      expect(find.text('+1000 monedas'), findsOneWidget);
      expect(find.text('¡Fin de la misión!'), findsNothing);
      expect(store.prefs.getInt('space.best'), 3000);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await capture(tester, '$tag-victory');
      for (final label in ['Volver', 'Elegir nivel', 'Seguir sin fin']) {
        final button = find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        );
        await tester.ensureVisible(button);
        expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
      }
      expect(tester.takeException(), isNull);

      // Going on keeps the run; losing later does not pay the bonus again.
      final paid = store.coins;
      await tester.tap(find.text('Seguir sin fin'));
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.text('¡Galaxia a salvo!'), findsNothing);
      expect(gameOf(tester).level, 6);
      gameOf(tester)
        ..coinDrops.clear()
        ..over = true;
      await tester.pump(const Duration(milliseconds: 20));
      gameOf(tester).over = false;
      await tester.pump(const Duration(milliseconds: 20));
      gameOf(tester).over = true;
      await tester.pump(const Duration(milliseconds: 20));
      expect(store.coins, paid);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'Repeating the campaign pays the smaller prize and shows it done',
    (tester) async {
      final store = await prepareMenu(tester, const Size(390, 844), 1);
      addTearDown(store.dispose);
      await store.unlockAchievement(GameStore.spaceCampaignAchievement);
      await openScreen(tester, store, still: true);
      expect(find.text('Campaña completada'), findsOneWidget);
      final before = await beatLastBoss(tester, store);
      expect(store.coins, before + 60 + GameStore.spaceRepeatVictoryCoins);
      await celebrate(tester);
      expect(find.text('+150 monedas'), findsOneWidget);
      await tester.tap(find.text('Elegir nivel'));
      await tester.pump();
      expect(find.text('Defiende la galaxia'), findsOneWidget);
      await capture(tester, '390-start');
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Leaving during the fireworks keeps the prize', (tester) async {
    final store = await prepareMenu(tester, const Size(390, 844), 1);
    addTearDown(store.dispose);
    await openScreen(tester, store);
    final before = await beatLastBoss(tester, store);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    // The prize, the last wave and the bonus of the score so far.
    expect(store.coins, before + 1060 + 50);
    expect(tester.takeException(), isNull);
  });
}
