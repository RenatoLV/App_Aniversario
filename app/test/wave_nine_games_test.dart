import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/football_game.dart';
import 'package:nuestro_rincon/football_screen.dart';
import 'package:nuestro_rincon/marus_zombies/mz_catalog.dart';
import 'package:nuestro_rincon/marus_zombies/mz_levels.dart';
import 'package:nuestro_rincon/marus_zombies/mz_simulation.dart';
import 'package:nuestro_rincon/patio_weather.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_game.dart';
import 'menu_test_profiles.dart';

SpaceInvadersGame _boss(int level) => SpaceInvadersGame(startingLevel: level)
  ..spawnStage(level, 3)
  ..skipEntrances();

void main() {
  group('Marus vs Zombies', () {
    MzSimulation sim(int id) => MzSimulation(MzLevel(id));

    test('the first sandstorm comes at 45 s', () {
      final s = sim(12);
      for (var i = 0; i < 44 * 10; i++) {
        s.advance(.1);
        s.lost = false;
      }
      expect(s.warnings.where((w) => w.type == 'sand'), isEmpty);
      for (var i = 0; i < 20; i++) {
        s.advance(.1);
      }
      expect(s.warnings.where((w) => w.type == 'sand'), isNotEmpty);
    });

    test('landing is not freezing', () {
      final s = sim(20)..spawn(MzEnemy.corsair, 2);
      final e = s.invaders.last;
      expect(e.frozenUntil, 0);
      expect(e.still(s.time), isTrue);
      final x = e.x;
      s.advance(1);
      expect(e.x, x);
      final copy = MzSimulation.fromJson(s.toJson()).invaders.last;
      expect(copy.landingUntil, e.landingUntil);
      s.advance(1.5);
      expect(e.x, lessThan(x));
      // Real ice still works on it, and lasts what it says.
      s.freeze(e, 3);
      expect(e.frozenUntil, greaterThan(s.time + 2.9));
    });

    test('the third star of the first mission starts open', () {
      final s = sim(0);
      expect(s.objectiveOpen, isTrue);
      expect(s.objectiveStar, isFalse);
      s.losses = 1;
      expect(s.objectiveOpen, isFalse);
    });
  });

  group('Miau Invaders', () {
    test('the beam only hurts where it is drawn', () {
      final game = _boss(3);
      game.bossIntro = 0;
      final boss = game.activeBoss!..x = 60;
      game
        ..enemies.removeWhere((e) => !e.isBoss)
        ..beamX = 300
        ..beamWarn = 0
        ..beamOn = .8
        ..lives = 3;
      final top = boss.y + 18;
      final way =
          (SpaceInvadersGame.playerY - top) /
          (SpaceInvadersGame.arenaHeight - top);
      // Under the tip, but the beam passes to the left of it at this height.
      final drawn = 60 + 240 * way;
      expect(300 - drawn, greaterThan(8));
      game.playerX = drawn + (8 + 16 * way) + 2;
      final lives = game.lives, shield = game.shield;
      game.step(1 / 60);
      expect((game.lives, game.shield), (lives, shield));
    });

    test('helpers leave with their boss and the paw waits', () {
      final game = _boss(1)..bossIntro = 0;
      game.enemies.add(
        SpaceEnemy(
          x: 80,
          y: 90,
          kind: SpaceEnemyKind.miniYarn,
          hp: 1,
          maxHp: 1,
          width: 20,
          height: 18,
        ),
      );
      game.bossFall = SpaceBossFall(kind: game.activeBoss!.kind, x: 180, y: 90);
      game.step(1 / 60);
      expect(game.enemies, isEmpty);
      game.miauCharge = 100;
      expect(game.tryMiau(), isFalse);
    });
  });

  group('Fútbol', () {
    test('a ball that kisses the inside of the post still counts', () {
      var kissed = 0;
      for (var aim = 66.0; aim < 90; aim += 1) {
        final game = FootballGame(random: math.Random(1))
          ..shoot(const Offset(200, 516), Offset(aim, 140), .15)
          ..keeperX = 330;
        for (var i = 0; i < 90 && game.result == null; i++) {
          game
            ..keeperX = 330
            ..tick(1 / 60);
        }
        if (game.touchedPost && game.result == FootballResult.goal) kissed++;
      }
      expect(kissed, greaterThan(0));
    });

    test('a new shoot-out never reuses the number of a paid goal', () {
      final seen = <int>[];
      final game = FootballGame(
        random: math.Random(1),
        onResult: (_, _, attempt) => seen.add(attempt),
      );
      for (var i = 0; i < 4; i++) {
        if (i == 2) game.restartCount();
        game.shoot(const Offset(200, 516), const Offset(120, 300), .2);
        for (var k = 0; k < 400; k++) {
          game.tick(1 / 60);
        }
      }
      expect(seen, [1, 2, 3, 4]);
      expect(game.target, isNull); // Third shot of this round comes next.
    });

    for (final (size, scale) in const [
      (Size(320, 640), 2.0),
      (Size(390, 844), 1.0),
    ]) {
      testWidgets('leaving a shoot-out asks first at $size', (t) async {
        final store = await prepareMenu(t, size, scale);
        addTearDown(store.dispose);
        await t.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: FootballScreen(
              store: store,
              weather: PatioWeather(store.prefs),
            ),
          ),
        );
        await t.pump();
        final toggle = find.byKey(const ValueKey('goal-round-toggle'));
        await t.ensureVisible(toggle);
        await t.pump();
        await t.tap(toggle);
        await t.pump();
        final state = t.state(find.byType(FootballScreen)) as dynamic;
        final game = state.game as FootballGame;
        game.shoot(const Offset(200, 516), const Offset(200, 300), .2);
        await t.pump();
        state.setState(() {});
        await t.pump();
        // In flight nobody can change the duel.
        expect(t.widget<ChoiceChip>(toggle).onSelected, isNull);
        for (var i = 0; i < 200; i++) {
          game.tick(1 / 60);
        }
        state.setState(() {});
        await t.pump(const Duration(milliseconds: 50));
        await t.ensureVisible(toggle);
        await t.pump();
        await t.tap(toggle);
        await t.pump();
        await t.pump(const Duration(milliseconds: 300));
        expect(t.takeException(), isNull);
        expect(find.byKey(const ValueKey('goal-leave-round')), findsOneWidget);
        await t.tap(find.text('Seguir jugando'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 300));
        expect(find.byKey(const ValueKey('goal-round')), findsOneWidget);
        await t.pumpWidget(const SizedBox());
      });
    }
  });
}
