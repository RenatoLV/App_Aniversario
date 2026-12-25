import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/game_audio.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_game.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_screen.dart';
import 'menu_test_profiles.dart';

void advance(SpaceInvadersGame game, double seconds) {
  final steps = (seconds / 0.05).ceil();
  for (var i = 0; i < steps; i++) {
    game.step(0.05);
  }
}

void main() {
  group('SpaceInvadersGame engine', () {
    test('Duo power brings out partner cat and stacks overdrive weapons', () {
      final game = SpaceInvadersGame(leadCat: SpaceCat.maru, seed: 7);
      expect(game.duoActive, isFalse);
      expect(game.tryFire(), isTrue);
      expect(game.bullets.where((b) => b.fromPlayer).length, 1);

      game.bullets.clear();
      game.applyPower(SpacePowerType.duo);
      expect(game.duoActive, isTrue);
      expect(game.partnerCat, SpaceCat.lady);

      // Step cooldown away, then upgrade to triple spread while Duo is active.
      advance(game, 0.4);
      game.applyPower(SpacePowerType.spread);
      expect(game.tryFire(), isTrue);
      expect(game.bullets.where((b) => b.fromPlayer).length, 6);

      // Picking spread again upgrades to 5-way Overdrive (10 shots with Duo!).
      game.bullets.clear();
      advance(game, 0.4);
      game.applyPower(SpacePowerType.spread);
      expect(game.weaponLevel, 2);
      expect(game.tryFire(), isTrue);
      expect(game.bullets.where((b) => b.fromPlayer).length, 10);

      // Upgrade to piercing laser with Duo still active -> 2 piercing beams.
      game.bullets.clear();
      advance(game, 0.4);
      game.applyPower(SpacePowerType.laser);
      expect(game.tryFire(), isTrue);
      final lasers = game.bullets.where((b) => b.fromPlayer).toList();
      expect(lasers.length, 2);
      expect(lasers.every((b) => b.piercing && b.damage == 2), isTrue);
    });

    test(
      'Coins drop and are collected in flight; bosses spawn on wave 3 and advance levels',
      () {
        final game = SpaceInvadersGame(seed: 11);
        expect(game.level, 1);
        expect(game.waveInLevel, 1);

        // Coin drop collection emits SpaceEvent.coin and increments coinsCollected.
        game.coinDrops.add(
          SpaceCoinDrop(x: game.playerX, y: SpaceInvadersGame.playerY),
        );
        game.step(0.02);
        expect(game.coinsCollected, 5);
        expect(game.pendingEvents, contains(SpaceEvent.coin));

        // Clear wave 1 -> wave 2 -> wave 3 (Boss).
        game.enemies.clear();
        game.step(0.02);
        expect(game.waveInLevel, 2);
        game.enemies.clear();
        game.step(0.02);
        expect(game.waveInLevel, 3);
        expect(game.activeBoss, isNotNull);
        expect(game.activeBoss!.kind, SpaceEnemyKind.megaYarn);
        expect(game.pendingEvents, contains(SpaceEvent.bossWarn));

        // Defeating the boss spawns coins, sets bossDown, and advances to Level 2.
        game.skipEntrances();
        final boss = game.activeBoss!;
        boss.hp = 1;
        game.bullets.add(
          SpaceBullet(x: boss.x, y: boss.y, vx: 0, vy: -200, fromPlayer: true),
        );
        game.step(0.02);
        expect(game.pendingEvents, contains(SpaceEvent.bossDown));
        expect(game.coinDrops.length, 8);
        advance(game, SpaceBossFall.seconds + .1); // It explodes first.
        expect(game.level, 2);
        expect(game.waveInLevel, 1);
      },
    );

    test(
      'Each level introduces distinct enemies (splitter, diver, shielded, bomber) and unique bosses',
      () {
        for (var lvl = 1; lvl <= 5; lvl++) {
          final game = SpaceInvadersGame(startingLevel: lvl, seed: 3);
          expect(game.levelDef.level, lvl);
          game.spawnStage(lvl, 3);
          expect(game.activeBoss?.kind, spaceLevels[lvl - 1].bossKind);
        }

        // Splitter enemy splits into 2 miniYarn when defeated.
        final g2 = SpaceInvadersGame(startingLevel: 2, seed: 5)
          ..skipEntrances();
        final splitter = g2.enemies.firstWhere(
          (e) => e.kind == SpaceEnemyKind.splitter,
        );
        splitter.hp = 1;
        g2.bullets.add(
          SpaceBullet(
            x: splitter.x,
            y: splitter.y,
            vx: 0,
            vy: -100,
            fromPlayer: true,
          ),
        );
        final beforeMini = g2.enemies
            .where((e) => e.kind == SpaceEnemyKind.miniYarn)
            .length;
        g2.step(0.02);
        final afterMini = g2.enemies
            .where((e) => e.kind == SpaceEnemyKind.miniYarn)
            .length;
        expect(afterMini, beforeMini + 2);
      },
    );
  });

  group('SpaceInvadersScreen audio, levels and accessibility', () {
    test('Audio scene mapping is wired', () {
      expect(GameAudioRouteObserver.scenes['/space-invaders'], 'space');
    });

    for (final (size, scale) in menuProfiles) {
      testWidgets(
        'Fits $size at ${scale}x text without overflow and shows boss & level selector',
        (tester) async {
          final store = await prepareMenu(tester, size, scale);
          await store.prefs.setInt('space.unlocked', 3);
          addTearDown(store.dispose);

          await tester.pumpWidget(
            MaterialApp(home: SpaceInvadersScreen(store: store)),
          );
          await tester.pump();

          expect(find.text('Defiende la galaxia'), findsOneWidget);
          expect(find.text('Nv 1'), findsOneWidget);
          expect(find.text('Nv 3'), findsOneWidget);

          await tester.ensureVisible(find.text('Nv 2'));
          await tester.tap(find.text('Nv 2'));
          await tester.pump();
          expect(find.textContaining('Cinturón de Croquetas'), findsOneWidget);

          await tester.ensureVisible(find.text('Lady'));
          await tester.tap(find.text('Lady'));
          await tester.pump();
          await tester.ensureVisible(find.text('¡Despegar!'));
          await tester.tap(find.text('¡Despegar!'));
          await tester.pump(const Duration(milliseconds: 50));

          expect(find.text('Nv 2-1'), findsOneWidget);
          expect(
            tester.widget<Text>(find.byKey(const ValueKey('space-coins'))).data,
            '0',
          );

          for (final tooltip in [
            'Cómo jugar',
            'Mover a la izquierda',
            'Mover a la derecha',
            'Disparar',
          ]) {
            final finder = find.byTooltip(tooltip);
            expect(finder, findsOneWidget);
            final rect = tester.getRect(finder);
            expect(rect.width, greaterThanOrEqualTo(48));
            expect(rect.height, greaterThanOrEqualTo(48));
          }

          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  });
}
