import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/cat_character.dart';
import 'package:nuestro_rincon/football_game.dart';
import 'package:nuestro_rincon/football_screen.dart';
import 'package:nuestro_rincon/game_result.dart';
import 'package:nuestro_rincon/patio_weather.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('a ball over the paws touches the cat that is drawn there', () {
    final game = FootballGame();
    expect(
      (game.keeper.top, game.keeper.bottom),
      (FootballGame.keeperTop, FootballGame.keeperFeet),
    );
    // At the height of its ears, coming in from the left.
    game
      ..shoot(FootballGame.origin, const Offset(200, 250), .12)
      ..ball = const Offset(140, 150)
      ..velocity = const Offset(400, -20)
      ..tick(1 / 60)
      ..tick(1 / 60);
    expect(game.result, FootballResult.save);
    expect(game.ball.dx, lessThan(game.keeper.left));
    expect(game.velocity.dx, isNegative);
    game.dispose();
  });

  test('the ball gets smaller and leaves the grass only on its way', () {
    final game = FootballGame();
    expect((game.ballScale, game.ballLift), (1, 0));
    game.shoot(FootballGame.origin, const Offset(124, 250), .12);
    game.tick(.1);
    expect(game.ballScale, inExclusiveRange(.7, 1));
    expect(game.ballLift, greaterThan(0));
    game.dispose();
  });

  for (final (size, scale) in [
    (const Size(320, 640), 2.0),
    (const Size(390, 844), 1.0),
    (const Size(844, 390), 1.0),
  ]) {
    testWidgets('shoot-out of five at $size x$scale', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = GameStore(prefs);
      final weather = PatioWeather(prefs);
      await t.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(scale),
          ),
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: FootballScreen(store: store, weather: weather),
          ),
        ),
      );
      await t.pump();
      final toggle = find.byKey(const ValueKey('goal-round-toggle'));
      await t.ensureVisible(toggle);
      await t.pump();
      expect(t.getSize(toggle).height, greaterThanOrEqualTo(48));
      await t.tap(toggle);
      await t.pump();
      expect(find.byKey(const ValueKey('goal-round')), findsOneWidget);
      FootballPainter painter() => t
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((w) => w.painter)
          .whereType<FootballPainter>()
          .single;
      expect(painter().keeper, CatKind.maru);
      final game = painter().game;
      for (var i = 0; i < 5; i++) {
        game.shoot(FootballGame.origin, const Offset(200, 440), 1);
        for (var n = 0; n < 200 && !game.ready; n++) {
          await t.pump(const Duration(milliseconds: 30));
        }
      }
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byType(GameResultCard), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.ensureVisible(find.text('Otra tanda'));
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.text('Otra tanda'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.byType(GameResultCard), findsNothing);
      expect(find.byKey(const ValueKey('goal-round')), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      weather.dispose();
    });
  }
}
