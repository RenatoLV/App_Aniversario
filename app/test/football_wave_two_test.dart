import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/football_game.dart';
import 'package:nuestro_rincon/football_screen.dart';
import 'package:nuestro_rincon/patio_weather.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'football_keeper_test.dart' show left, play, right;
import 'menu_test_profiles.dart';
import 'wave_two_shots.dart';

FootballGame gameOf(WidgetTester t) => t
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((w) => w.painter)
    .whereType<FootballPainter>()
    .single
    .game;

void main() {
  test('No shot keeps the player waiting', () {
    var slowest = 0.0;
    for (var dx = -190.0; dx <= 190; dx += 9) {
      for (final dy in [-12.0, -40.0, -58.0, -70.0, -120.0, -266.0]) {
        for (final seconds in [.12, 1.0]) {
          final game = FootballGame();
          if (!game.shoot(
            FootballGame.origin,
            FootballGame.origin + Offset(dx, dy),
            seconds,
          )) {
            continue;
          }
          var time = 0.0;
          while (!game.rearm() && time < 7) {
            game.tick(1 / 60);
            time += 1 / 60;
          }
          slowest = max(slowest, time);
          game.dispose();
        }
      }
    }
    expect(slowest, lessThan(2.9)); // It was up to 5.75.
  });

  test('The next ball is ready a moment after the result, not before', () {
    final game = FootballGame()..keeperX = -500;
    game.shoot(FootballGame.origin, left, .12);
    while (game.result == null) {
      game.tick(1 / 120);
    }
    expect(game.rearm(), isFalse);
    game.tick(.1);
    expect(game.rearm(), isFalse);
    for (var i = 0; i < 4; i++) {
      game.tick(.07);
    }
    expect(game.rearm(), isTrue);
    expect(game.ball, FootballGame.origin);
    expect(game.shoot(FootballGame.origin, right, .12), isTrue);
    game.dispose();
  });

  test('Only repeated goals pay less: a saved shot does not', () {
    final memory = FootballKeeperMemory()
      ..record(FootballZone.left, goal: false)
      ..record(FootballZone.left, goal: false);
    expect(memory.repeats(FootballZone.left), 0);
    memory.record(FootballZone.left);
    expect(memory.repeats(FootballZone.left), 1);
    memory.record(FootballZone.right, goal: false);
    expect(memory.repeats(FootballZone.left), 1);
    memory.record(FootballZone.right);
    expect(memory.repeats(FootballZone.left), 0);
  });

  test('A fixed rhythm of straight and curved shots is learnt', () {
    for (final every in [2, 3, 4]) {
      final rhythm = play((_) => left, curve: (n) => n % every == 0 ? -.4 : 0);
      expect(rhythm.goals, lessThan(200), reason: 'every $every');
    }
    // A bend that he could not see coming is still worth it.
    final rng = Random(5);
    final bends = List.generate(400, (_) => rng.nextInt(4) == 0);
    final loose = play((_) => left, curve: (n) => bends[n] ? -.4 : 0);
    expect(loose.goals, greaterThan(play((_) => left).goals + 25));
  });

  test('The preview ends on the goal line, where the shot crosses it', () {
    final game = FootballGame()..keeperX = -500;
    game.point(left);
    final way = left - FootballGame.origin;
    final end = FootballGame.origin + way / way.distance * game.aimLength;
    expect(end.dy, closeTo(FootballGame.goalY, .01));
    game.shoot(FootballGame.origin, left, .12);
    while (game.result == null) {
      game.tick(1 / 120);
    }
    expect(game.ball.dx, closeTo(end.dx, 6));
    final weak = FootballGame()
      ..point(FootballGame.origin + const Offset(0, -20));
    expect(weak.aimLength, lessThan(160));
    game.dispose();
    weak.dispose();
  });

  for (final (size, scale) in menuProfiles) {
    testWidgets('Rules are readable while playing at $size x$scale', (t) async {
      final store = await prepareMenu(t, size, scale);
      final weather = PatioWeather(await SharedPreferences.getInstance());
      await t.pumpWidget(
        MaterialApp(
          home: FootballScreen(store: store, weather: weather),
        ),
      );
      await t.pump();
      final field = t.getRect(find.byKey(const ValueKey('goal-field')));
      final game = gameOf(t);
      Offset at(Offset p) => field.topLeft + p * (field.width / 400);
      Future<void> frames(int n) async {
        for (var i = 0; i < n; i++) {
          await t.pump(const Duration(milliseconds: 16));
        }
      }

      // From beside the ball, bending, twice to the same corner.
      Future<void> shoot({String? shot, double bulge = -45}) async {
        const from = Offset(245, 540);
        final finger = await t.startGesture(at(from));
        for (var i = 1; i <= 8; i++) {
          await t.pump(const Duration(milliseconds: 15));
          await finger.moveTo(
            at(
              from +
                  (left - FootballGame.origin) * (i / 8) +
                  Offset(bulge * sin(pi * i / 8), 0),
            ),
          );
        }
        await t.pump();
        expect(game.aim, isNotNull);
        expect(game.glance, lessThan(-.2));
        if (shot != null) await waveShot(t, '$shot-aim-${size.width.toInt()}');
        await finger.up();
        await frames(8);
        if (shot != null) await waveShot(t, '$shot-fly-${size.width.toInt()}');
        while (game.result == null) {
          await frames(1);
        }
        await t.pump();
      }

      await shoot(shot: 'goal');
      expect(game.result, FootballResult.goal);
      expect(find.text('¡Golazo con curva! +25 monedas'), findsOneWidget);
      await frames(24); // .38 s: no need to wait for the whole party.
      await shoot();
      expect(game.attempts, 2);
      expect(game.result, FootballResult.goal);
      expect(
        find.text(
          '¡Golazo con curva! +12 por repetir esquina · Cambia y gana +25',
        ),
        findsOneWidget,
      );
      await waveShot(t, 'goal-repeat-${size.width.toInt()}');
      expect(find.byTooltip('Sonido y música'), findsOneWidget);
      await t.tap(find.byTooltip('Cómo jugar'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('no bajan el premio'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      weather.dispose();
      store.dispose();
    });
  }
}
