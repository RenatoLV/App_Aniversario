import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_game.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_painter.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_screen.dart';
import 'menu_test_profiles.dart';

SpaceBullet shotAt(SpaceEnemy e) =>
    SpaceBullet(x: e.x, y: e.y, vx: 0, vy: -1, fromPlayer: true);

void run(SpaceInvadersGame game, double seconds, {bool firing = false}) {
  for (var i = 0; i < seconds * 60; i++) {
    game.step(1 / 60, firing: firing);
  }
}

SpaceInvadersGame gameOf(WidgetTester tester) =>
    (tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (w) =>
                        w is CustomPaint && w.painter is SpaceInvadersPainter,
                  ),
                )
                .painter!
            as SpaceInvadersPainter)
        .game;

void main() {
  test('Every boss makes an entrance and cannot be hurt nor shoot in it', () {
    for (var level = 1; level <= 5; level++) {
      final game = SpaceInvadersGame(startingLevel: level, seed: level)
        ..spawnStage(level, 3);
      final boss = game.activeBoss!;
      run(game, 1);
      expect(game.bossArrival, 0, reason: 'only the alarm sounds');
      expect(game.tryFire(), isFalse);
      run(game, 1);
      game.bullets.add(shotAt(boss));
      run(game, .2);
      expect(boss.hp, boss.maxHp);
      game.bullets.removeWhere((b) => b.fromPlayer);
      expect(game.bullets.where((b) => !b.fromPlayer), isEmpty);
      run(game, 1);
      expect(game.pendingEvents, contains(SpaceEvent.bossLand));
      run(game, .8);
      expect(game.bossIntro, 0);
      game.bullets
        ..clear()
        ..add(shotAt(boss));
      game.step(1 / 60);
      expect(boss.hp, boss.maxHp - 1);
    }
  });

  test('A boss loses its temper once, at half life', () {
    final game = SpaceInvadersGame(seed: 2)
      ..spawnStage(1, 3)
      ..skipEntrances();
    final boss = game.activeBoss!..hp = 21;
    game.bullets.add(shotAt(boss));
    game.step(1 / 60);
    expect(game.bossRage, 0);
    game.bullets.add(shotAt(boss));
    game.step(1 / 60);
    expect(game.bossRage, greaterThan(0));
    game.pendingEvents.clear();
    game.bullets.add(shotAt(boss));
    game.step(1 / 60);
    expect(game.pendingEvents, isNot(contains(SpaceEvent.bossRage)));
  });

  test('The mothership warns before its beam hurts', () {
    final game = SpaceInvadersGame(startingLevel: 3, seed: 2)
      ..spawnStage(3, 3)
      ..skipEntrances()
      ..beamX = 180
      ..beamWarn = 1.1;
    run(game, 1);
    expect(game.lives, 3);
    run(game, .3);
    expect(game.lives, 2);
  });

  test(
    'A beaten boss explodes, takes its shots and then the level goes on',
    () {
      final game = SpaceInvadersGame(seed: 2)
        ..spawnStage(1, 3)
        ..skipEntrances();
      final boss = game.activeBoss!..hp = 1;
      game.bullets
        ..add(SpaceBullet(x: 20, y: 200, vx: 0, vy: 60, fromPlayer: false))
        ..add(shotAt(boss));
      game.step(1 / 60);
      expect(game.bossFall, isNotNull);
      expect(game.bullets.where((b) => !b.fromPlayer), isEmpty);
      expect(game.level, 1);
      run(game, 2);
      expect(game.bossFall, isNull);
      expect(game.level, 2);
    },
  );

  test('Leaving during the last explosion keeps the campaign', () {
    final game = SpaceInvadersGame(startingLevel: 5, seed: 2)
      ..spawnStage(5, 3)
      ..skipEntrances();
    final boss = game.activeBoss!..hp = 1;
    game.bullets.add(shotAt(boss));
    game.step(1 / 60);
    expect(game.bossFall, isNotNull);
    expect(game.campaignCompleted, isTrue);
  });

  test('The paw charges with 15 landed shots, clears enemy fire and hits everyone', () {
    final game = SpaceInvadersGame(seed: 2)..skipEntrances();
    expect(game.tryMiau(), isFalse);
    final first = game.enemies.first..hp = 1;
    game.bullets.add(shotAt(first));
    game.step(1 / 60);
    expect(game.miauCharge, greaterThan(0));
    expect(game.combo, 1);

    // Time and missed shots do not charge it.
    final charge = game.miauCharge;
    game.bullets.add(
      SpaceBullet(x: 2, y: 440, vx: 0, vy: -400, fromPlayer: true),
    );
    for (var i = 0; i < 90; i++) {
      game.step(1 / 60);
    }
    expect(game.miauCharge, charge);

    // One triple shot counts once, however many bullets land.
    game.applyPower(SpacePowerType.spread);
    final volley = SpaceVolley();
    final target = game.enemies.firstWhere((e) => e.isFormation)..hp = 99;
    game.bullets.addAll([
      for (var i = 0; i < 3; i++)
        SpaceBullet(
          x: target.x,
          y: target.y,
          vx: 0,
          vy: -1,
          fromPlayer: true,
          volley: volley,
        ),
    ]);
    game.step(1 / 60);
    expect(game.miauCharge, closeTo(2 / 15, .001));

    for (var i = 2; i < 15; i++) {
      expect(game.miauReady, isFalse);
      // At the rhythm of a real weapon.
      for (var wait = 0; wait < 14; wait++) {
        game
          ..lives = 3
          ..step(1 / 60);
      }
      game.bullets.add(shotAt(target));
      game.step(1 / 60);
    }
    expect(game.miauReady, isTrue);
    target.hp = 5;
    game.bullets.add(
      SpaceBullet(x: 20, y: 200, vx: 0, vy: 60, fromPlayer: false),
    );
    expect(game.tryMiau(), isTrue);
    expect(game.bullets.where((b) => !b.fromPlayer), isEmpty);
    expect(game.enemies.where((e) => e.isFormation), isEmpty);
    expect(game.miauCharge, 0);
    expect(game.popups.where((p) => p.size == 20), hasLength(1));
  });

  for (final (size, scale) in menuProfiles) {
    testWidgets('Controls stay in one row and the paw works at $size', (
      tester,
    ) async {
      final store = await prepareMenu(tester, size, scale);
      addTearDown(store.dispose);
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(home: SpaceInvadersScreen(store: store)),
      );
      await tester.ensureVisible(find.text('Lanza corazones'));
      await tester.tap(find.text('Lanza corazones'));
      await tester.pump();
      expect(gameOf(tester).leadCat, SpaceCat.lady);
      await tester.ensureVisible(find.text('¡Despegar!'));
      await tester.tap(find.text('¡Despegar!'));
      await tester.pump(const Duration(milliseconds: 20));
      final game = gameOf(tester)..skipEntrances();
      final paw = find.byIcon(Icons.pets_rounded);
      expect(
        tester.getCenter(paw).dy,
        closeTo(
          tester
              .getCenter(find.byIcon(Icons.keyboard_double_arrow_up_rounded))
              .dy,
          3,
        ),
      );
      expect(
        tester.getCenter(paw).dy,
        closeTo(
          tester.getCenter(find.byIcon(Icons.chevron_left_rounded)).dy,
          3,
        ),
      );
      game.miauCharge = 1;
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.byTooltip('Zarpazo cósmico listo'), findsOneWidget);
      await tester.tap(paw);
      expect(game.pawTimer, greaterThan(0));
      await tester.pump(const Duration(milliseconds: 20));

      // Both boss scenes paint without trouble, also with the bar opening.
      game.spawnStage(3, 3);
      for (var i = 0; i < 110; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(game.bossIntro, 0);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }

  testWidgets('Reduced motion shows every scene too', (tester) async {
    final store = await prepareMenu(tester, const Size(390, 844), 1);
    addTearDown(store.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            disableAnimations: true,
          ),
          child: SpaceInvadersScreen(store: store),
        ),
      ),
    );
    await tester.tap(find.text('¡Despegar!'));
    await tester.pump(const Duration(milliseconds: 20));
    final game = gameOf(tester);
    for (var level = 1; level <= 5; level++) {
      game.spawnStage(level, 3);
      for (var i = 0; i < 105; i++) {
        game.lives = 3;
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(tester.takeException(), isNull);
    }
  });
}
