import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_game.dart';
import 'menu_test_profiles.dart';
import 'space_invaders_campaign_test.dart' show gameOf, openScreen;
import 'space_invaders_defeat_test.dart' show lose, start;

void main() {
  test('The same weapon again evolves, even after the first one ran out', () {
    final game = SpaceInvadersGame(seed: 4)..skipEntrances();
    game.applyPower(SpacePowerType.laser);
    expect(game.weaponLevel, 1);
    for (var i = 0; i < 60 * 9; i++) {
      game
        ..lives = 3
        ..step(1 / 60);
    }
    expect(game.weaponTimer, 0);
    game.applyPower(SpacePowerType.laser);
    expect(game.weaponLevel, 2);
    // Spent: the next one starts over, and so does a different weapon.
    for (var i = 0; i < 60 * 5; i++) {
      game
        ..lives = 3
        ..step(1 / 60);
    }
    game.applyPower(SpacePowerType.laser);
    expect(game.weaponLevel, 1);
    game.applyPower(SpacePowerType.rapid);
    expect(game.weaponLevel, 1);
    game
      ..startLevel(2)
      ..weaponTimer = 0
      ..applyPower(SpacePowerType.rapid);
    expect(game.weaponLevel, 1);
  });

  test('An angry boss drops the weapon that is waiting to evolve', () {
    for (var seed = 0; seed < 8; seed++) {
      final game = SpaceInvadersGame(seed: seed)
        ..applyPower(SpacePowerType.laser)
        ..spawnStage(1, 3)
        ..skipEntrances();
      final boss = game.activeBoss!..hp = game.activeBoss!.maxHp ~/ 2 + 1;
      game
        ..drops.clear()
        ..bullets.add(
          SpaceBullet(x: boss.x, y: boss.y, vx: 0, vy: -1, fromPlayer: true),
        )
        ..step(1 / 60);
      expect(game.drops.single.type, SpacePowerType.laser);
    }
  });

  test('Divers wait in the formation and leave one by one', () {
    for (final level in [3, 4, 5]) {
      final game = SpaceInvadersGame(startingLevel: level, seed: 5)
        ..skipEntrances();
      final divers = game.enemies
          .where((e) => e.kind == SpaceEnemyKind.diver)
          .toList();
      final left = <SpaceEnemy, double>{};
      for (var t = 0.0; t < 9; t += 1 / 60) {
        game
          ..lives = 3
          ..step(1 / 60);
        for (final d in divers) {
          if (!d.isFormation) left.putIfAbsent(d, () => t);
        }
        if (t < 1.5) expect(divers.every((d) => d.isFormation), isTrue);
      }
      expect(left, hasLength(divers.length));
      final times = left.values.toList()..sort();
      for (var i = 1; i < times.length; i++) {
        expect(times[i] - times[i - 1], greaterThan(.5));
      }
    }
  });

  test('Rapid fire on a boss does not fill two paws in four seconds', () {
    for (final level in [1, 2]) {
      final game = SpaceInvadersGame(seed: 6)
        ..spawnStage(3, 3)
        ..skipEntrances();
      var paws = 0;
      for (var i = 0; i < 60 * 4; i++) {
        game
          ..lives = 3
          ..activeBoss!.hp = game.activeBoss!.maxHp
          ..weapon = SpaceWeapon.rapid
          ..weaponLevel = level
          ..weaponTimer = 4
          ..playerX = game.activeBoss!.x
          ..step(1 / 60, firing: true);
        if (game.miauReady && game.tryMiau()) paws++;
      }
      expect(paws, lessThan(2), reason: 'weapon level $level');
    }
  });

  test('With normal shots, fifteen that land are still one paw', () {
    final game = SpaceInvadersGame(seed: 6)
      ..spawnStage(3, 3)
      ..skipEntrances();
    game.activeBoss!.vx = 0;
    var frames = 0;
    while (!game.miauReady && frames < 60 * 20) {
      game
        ..lives = 3
        ..activeBoss!.hp = game.activeBoss!.maxHp
        ..playerX = game.activeBoss!.x
        ..step(1 / 60, firing: true);
      frames++;
    }
    expect(frames / 60, lessThan(8));
  });

  testWidgets('The keyboard keeps working after every button', (t) async {
    final store = await prepareMenu(t, const Size(1000, 800), 1);
    addTearDown(store.dispose);
    await openScreen(t, store, still: true);
    await start(t);
    Future<void> moves(String after) async {
      final from = gameOf(t).playerX;
      await t.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 20));
      }
      await t.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
      expect(gameOf(t).playerX, lessThan(from), reason: after);
      gameOf(t).playerX = 180;
    }

    await moves('start');
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pump();
    expect(find.text('Partida en pausa'), findsOneWidget);
    await t.tap(find.text('Seguir jugando'));
    await t.pump();
    await moves('pause');
    await t.tap(find.byTooltip('Cómo jugar'));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('Listo'));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    await moves('help');
    await t.tap(find.text('Auto'));
    await t.pump();
    await moves('auto');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Endless levels are retried where they were lost', (t) async {
    final store = await prepareMenu(t, const Size(390, 844), 1);
    addTearDown(store.dispose);
    await store.prefs.setInt('space.unlocked', 5);
    await openScreen(t, store, still: true);
    await t.tap(find.text('Nv 2'));
    await t.pump();
    await start(t);
    final before = store.coins;
    gameOf(t)
      ..startLevel(7)
      ..skipEntrances();
    await t.pump(const Duration(milliseconds: 20));
    // The counter on top is what this run really paid.
    expect(
      t.widget<Text>(find.byKey(const ValueKey('space-coins'))).data,
      '${store.coins - before}',
    );
    expect(store.coins, greaterThan(before));
    await lose(t);
    await t.pump(const Duration(seconds: 3));
    await t.pump();
    await t.tap(find.text('Reintentar nivel 7'));
    await t.pump(const Duration(milliseconds: 20));
    expect(gameOf(t).level, 7);
    await lose(t);
    await t.pump(const Duration(seconds: 3));
    await t.pump();
    await t.tap(find.text('Elegir nivel'));
    await t.pump();
    expect(
      t.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Nv 5')).selected,
      isTrue,
    );
    expect(gameOf(t).level, 5);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
