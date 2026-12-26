import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/coin_badge.dart';
import 'package:nuestro_rincon/cat_character.dart';
import 'package:nuestro_rincon/leap.dart';
import 'package:nuestro_rincon/leap_screen.dart';
import 'menu_test_profiles.dart';
import 'wave_two_shots.dart';

LeapGame facing(double height, {double x = 180}) => LeapGame()
  ..platforms.clear()
  ..platforms.add(LeapPlatform(999, x, height, 60, LeapPlatformKind.storm))
  ..x = 180
  ..y = height - 60
  ..camera = height - 300
  ..maxHeight = height - 60;

/// Pixels of the world, without the clock-driven parts moving between calls.
Future<Uint8List> pixels(LeapGame game, {String trail = 'none'}) async {
  final recorder = ui.PictureRecorder();
  LeapWorldPainter(
    game,
    CatKind.maru,
    trail: trail,
  ).paint(Canvas(recorder), const Size(360, 640));
  final image = await recorder.endRecording().toImage(360, 640);
  final data = await image.toByteData();
  image.dispose();
  return data!.buffer.asUint8List();
}

LeapGame gameOf(WidgetTester t) => t
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((w) => w.painter)
    .whereType<LeapWorldPainter>()
    .single
    .game;

void main() {
  test('A rocket breaks the storms on its way', () {
    final game = facing(500)
      ..rocketTime = 2
      ..vy = 760;
    for (var i = 0; i < 20; i++) {
      game.step(1 / 60, 0, 640);
    }
    expect(game.over, isFalse);
    expect(game.boosting, isTrue);
    expect(game.stormsBroken, 1);
    expect(game.platforms.where((p) => p.id == 999), isEmpty);
    expect(game.stormBursts, isNotEmpty);
  });

  test('Without a rocket each hazard still hurts and says its name', () {
    final reasons = <String>{};
    for (final (height, words) in [
      (900.0, 'cristales'),
      (LeapGame.meadowHeight + 900, 'cristales'),
      (LeapGame.neighborhoodHeight + 900, 'cables'),
      (LeapGame.cityHeight + 900, 'cables'),
      (LeapGame.skyscraperHeight + 900, 'nube eléctrica'),
      (LeapGame.upperSkyHeight + 900, 'portal'),
      (LeapGame.spaceHeight + 900, 'nave'),
      (LeapGame.heavenHeight + 900, 'portal'),
    ]) {
      final game = facing(height)..vy = 480;
      for (var i = 0; i < 30 && !game.over; i++) {
        game.step(1 / 60, 0, 640);
      }
      expect(game.over, isTrue, reason: '$height');
      expect(game.endReason, contains(words));
      reasons.add(game.endReason);
    }
    expect(reasons.length, greaterThanOrEqualTo(5));
  });

  test('The hitbox follows the drawing of each hazard', () {
    for (final height in [900.0, LeapGame.spaceHeight + 900]) {
      // Beside it, clearly without touching.
      final beside = facing(height)
        ..x = 180 + 30 + LeapGame.catWidth * .28 + 3
        ..vy = 480;
      for (var i = 0; i < 10; i++) {
        beside.step(1 / 60, 0, 640);
      }
      expect(beside.over, isFalse);
      // Its lowest drawn point is at most 8 below; heads there do not touch.
      final below = facing(height)
        ..y = height - LeapGame.catHeight - 24
        ..vy = 0;
      below.step(1 / 120, 0, 640);
      expect(below.over, isFalse, reason: '$height');
    }
  });

  test('Upper sky and heaven draw portals, not storm clouds', () async {
    for (final height in [
      LeapGame.upperSkyHeight + 900,
      LeapGame.heavenHeight + 900,
    ]) {
      final bytes = await pixels(facing(height));
      // The dark heart of the portal, where the platform is.
      final at = ((640 - 300 - 8) * 360 + 180) * 4;
      final (r, g, b) = (bytes[at], bytes[at + 1], bytes[at + 2]);
      expect(r, lessThan(90), reason: '$height $r $g $b');
      expect(g, lessThan(70));
    }
  });

  test('It snows outdoors only: never in the cave or in space', () async {
    int white(Uint8List a) {
      var n = 0;
      for (var i = 0; i < a.length; i += 4) {
        if (a[i] > 225 && a[i + 1] > 225 && a[i + 2] > 225) n++;
      }
      return n;
    }

    // Two instants apart only move the snow: whatever changes is snow (or
    // stars, that stay in place).
    expect(LeapWorldPainter.snowAt(500), 0);
    expect(LeapWorldPainter.snowAt(LeapGame.meadowHeight + 600), 1);
    expect(LeapWorldPainter.snowAt(LeapGame.cityHeight + 600), 1);
    expect(LeapWorldPainter.snowAt(LeapGame.spaceHeight + 100), 0);
    expect(LeapWorldPainter.snowAt(LeapGame.heavenHeight + 600), 0);
    final cave = LeapGame()..pickups.clear();
    expect(white(await pixels(cave)), lessThan(400));
  });

  test('Galaxy is a spiral of its own, not stardust in other colors', () async {
    LeapGame jumping() => LeapGame(random: math.Random(3))
      ..platforms.clear()
      ..pickups.clear()
      ..clock = 3
      ..y = 300
      ..vy = 300;
    final galaxy = LeapWorldPainter.galaxyArm(3);
    expect(galaxy.length, greaterThan(20));
    // Two arms: radius grows with the angle and both sides are covered.
    final radii = [for (final p in galaxy) p.$1.distance];
    expect(radii.reduce(math.max), greaterThan(24));
    expect(galaxy.where((p) => p.$1.dx < -8), isNotEmpty);
    expect(galaxy.where((p) => p.$1.dx > 8), isNotEmpty);
    expect(
      await pixels(jumping(), trail: 'galaxy'),
      isNot(await pixels(jumping(), trail: 'starlight')),
    );
  });

  test('The umbrella can be folded', () {
    final game = LeapGame()
      ..umbrellaTime = 6
      ..y = 600
      ..vy = -100
      // Without a random step to bounce on.
      ..platforms.clear();
    expect(game.umbrellaOpen, isTrue);
    expect(game.closeUmbrella(), isTrue);
    expect(game.umbrellaTime, 0);
    expect(game.closeUmbrella(), isFalse);
    game.step(.1, 0, 640);
    expect(game.vy, lessThan(-135));
  });

  for (final (size, scale) in menuProfiles) {
    testWidgets('Controls behave at $size x$scale', (t) async {
      final store = await prepareMenu(t, size, scale);
      addTearDown(store.dispose);
      await t.pumpWidget(MaterialApp(home: LeapScreen(store: store)));
      final go = find.text('¡A saltar!');
      await t.ensureVisible(go);
      await t.pump();
      await t.tap(go);
      await t.pump();
      await t.pump(const Duration(milliseconds: 16));
      final game = gameOf(t);
      // A small drag to the left that starts on the right half never goes
      // right first.
      final from = Offset(size.width * .75, size.height * .5);
      final finger = await t.startGesture(from);
      await t.pump(const Duration(milliseconds: 16));
      await t.pump(const Duration(milliseconds: 16));
      expect(game.vx.abs(), lessThan(1));
      await finger.moveBy(const Offset(-30, 0));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(game.vx, lessThan(-20));
      await finger.up();
      // Holding one side still steers.
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      final hold = await t.startGesture(from);
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(game.vx, greaterThan(50));
      await hold.up();

      game
        ..umbrellaTime = 7
        ..y = 400
        ..vy = -50;
      await t.pump(const Duration(milliseconds: 120));
      final fold = find.byKey(const ValueKey('leap-fold-umbrella'));
      expect(fold, findsOneWidget);
      expect(t.getSize(fold).height, greaterThanOrEqualTo(48));
      await waveShot(t, 'leap-umbrella-${size.width.toInt()}');
      await t.tap(fold);
      await t.pump(const Duration(milliseconds: 16));
      expect(game.umbrellaTime, 0);
      game
        ..umbrellaTime = 7
        ..vy = -50;
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      expect(game.umbrellaTime, 0);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('The trail shop shows the balance at $size x$scale', (t) async {
      final store = await prepareMenu(t, size, scale);
      addTearDown(store.dispose);
      await t.pumpWidget(MaterialApp(home: LeapScreen(store: store)));
      final shop = find.textContaining('Tienda de estelas');
      await t.ensureVisible(shop);
      await t.pump();
      await t.tap(shop);
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 400));
      expect(
        find.bySemanticsLabel('Tienes ${coinsText(store.coins)}'),
        findsOneWidget,
      );
      await waveShot(t, 'leap-shop-${size.width.toInt()}');
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('The rocket picture leaves the way up in sight', (t) async {
    final store = await prepareMenu(t, const Size(390, 844), 1);
    addTearDown(store.dispose);
    await t.pumpWidget(MaterialApp(home: LeapScreen(store: store)));
    await t.tap(find.text('¡A saltar!'));
    await t.pump();
    final picture = t.getRect(find.byKey(const ValueKey('leap-rocket-card')));
    expect(picture.width, lessThanOrEqualTo(76));
    expect(picture.right < 110 || picture.left > 280, isTrue);
    await t.pumpWidget(const SizedBox());
  });
}
