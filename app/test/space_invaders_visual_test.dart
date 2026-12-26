import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/cat_care.dart';
import 'package:nuestro_rincon/space_invaders/art/space_foes_art.dart';
import 'package:nuestro_rincon/space_invaders/art/space_ship_art.dart';
import 'package:nuestro_rincon/space_invaders/art/space_shots_art.dart';
import 'package:nuestro_rincon/space_invaders/space_hud.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_game.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_painter.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_screen.dart';
import 'menu_test_profiles.dart';

const arena = SpaceInvadersGame.arenaWidth;
const halfShip = SpaceInvadersGame.shipHalfW;

/// What a drawing really covers, in arena units around its origin.
Future<Rect> inkOf(void Function(Canvas) draw) async {
  const side = 400, center = 100.0, zoom = 2.0;
  final recorder = ui.PictureRecorder();
  draw(
    Canvas(recorder)
      ..scale(zoom)
      ..translate(center, center),
  );
  final image = await recorder.endRecording().toImage(side, side);
  final data = (await image.toByteData())!;
  var left = side, top = side, right = 0, bottom = 0;
  for (var y = 0; y < side; y++) {
    for (var x = 0; x < side; x++) {
      if (data.getUint8((y * side + x) * 4 + 3) < 100) continue;
      left = math.min(left, x);
      right = math.max(right, x + 1);
      top = math.min(top, y);
      bottom = math.max(bottom, y + 1);
    }
  }
  image.dispose();
  return Rect.fromLTRB(
    left / zoom - center,
    top / zoom - center,
    right / zoom - center,
    bottom / zoom - center,
  );
}

void main() {
  test('Neither ship leaves the arena nor covers the other', () {
    final game = SpaceInvadersGame(seed: 3)
      ..skipEntrances()
      ..applyPower(SpacePowerType.duo);
    const partnerHalf = halfShip * SpaceInvadersPainter.partnerScale;
    for (final x in [-500.0, 90.0, 180.0, 230.0, 900.0]) {
      game.moveTo(x);
      for (var i = 0; i < 40; i++) {
        game
          ..enemies.clear()
          ..step(1 / 60);
      }
      expect(game.playerX - halfShip, greaterThanOrEqualTo(0));
      expect(game.playerX + halfShip, lessThanOrEqualTo(arena));
      expect(game.partnerX - partnerHalf, greaterThanOrEqualTo(0));
      expect(game.partnerX + partnerHalf, lessThanOrEqualTo(arena));
      expect(
        (game.partnerX - game.playerX).abs(),
        greaterThanOrEqualTo(halfShip + partnerHalf - .2),
      );
      game.duoTimer = 10;
    }
  });

  testWidgets('The ship is drawn inside its limits, at a sixth of the arena', (
    tester,
  ) async {
    await tester.runAsync(() async {
      for (final cat in SpaceCat.values) {
        for (final lean in [-1.0, 0.0, 1.0]) {
          final ink = await inkOf(
            (c) =>
                SpaceShipArt.paint(c, cat, const CatOutfit(), t: 0, lean: lean),
          );
          expect(ink.left, greaterThanOrEqualTo(-halfShip - 1));
          expect(ink.right, lessThanOrEqualTo(halfShip + 1));
          if (lean == 0) expect(ink.width / arena, inInclusiveRange(.15, .18));
        }
      }
    });
  });

  testWidgets('Bosses take a fifth to a quarter, like their hit box', (
    tester,
  ) async {
    await tester.runAsync(() async {
      for (final level in spaceLevels) {
        final game = SpaceInvadersGame(seed: 1)..spawnStage(level.level, 3);
        final ink = await inkOf(
          (c) => SpaceFoesArt.boss(
            c..scale(SpaceInvadersPainter.bossScale),
            level.bossKind,
            t: 0,
            angry: false,
          ),
        );
        expect(
          ink.width / arena,
          inInclusiveRange(.19, .26),
          reason: level.bossName,
        );
        expect(ink.width, closeTo(game.activeBoss!.width, 16));
      }
    });
  });

  testWidgets('A burst of claws leaves gaps instead of drawing combs', (
    tester,
  ) async {
    final game = SpaceInvadersGame(seed: 3)
      ..skipEntrances()
      ..applyPower(SpacePowerType.rapid)
      ..applyPower(SpacePowerType.rapid)
      ..tryFire();
    final claws = game.bullets.where((b) => b.fromPlayer).toList();
    expect(claws, hasLength(3));
    await tester.runAsync(() async {
      final ink = await inkOf(
        (c) => SpaceShotsArt.bullet(
          c,
          SpaceBullet(
            x: 0,
            y: 0,
            vx: 0,
            vy: -435,
            fromPlayer: true,
            style: SpaceShot.claw,
          )..y = 0,
          0,
        ),
      );
      final gap = (claws[1].x - claws[0].x).abs();
      expect(ink.width, lessThan(gap * .75));
      // Rows 48 apart: most of the column must stay empty.
      expect(ink.height, lessThan(435 * .11 * .4));
    });
  });

  test('Divers spread to both sides instead of piling up on the right', () {
    final game = SpaceInvadersGame(startingLevel: 3, seed: 5)..skipEntrances();
    final divers = game.enemies
        .where((e) => e.kind == SpaceEnemyKind.diver)
        .toList();
    expect(divers.length, greaterThan(1));
    for (final d in divers) {
      d.diveTimer = 0;
    }
    final start = {for (final d in divers) d: d.x};
    var sum = 0.0, count = 0;
    for (var i = 0; i < 84; i++) {
      game.step(1 / 60);
      for (final d in divers) {
        sum += d.x - start[d]!;
        count++;
      }
    }
    expect((sum / count).abs(), lessThan(12));
  });

  test('Effects never pile up', () {
    final game = SpaceInvadersGame(startingLevel: 5, seed: 9)..skipEntrances();
    for (var i = 0; i < 60 * 40; i++) {
      game
        ..lives = 3
        ..step(1 / 60, moveInput: math.sin(i / 50).sign, firing: true);
      if (i % 200 == 0) game.applyPower(SpacePowerType.rapid);
      game.pendingEvents.clear();
      expect(game.particles.length, lessThan(220));
      expect(game.popups.length, lessThan(14));
    }
  });

  test('The whole arena is visible on every screen', () {
    for (final size in const [
      Size(320, 480),
      Size(390, 700),
      Size(360, 800),
      Size(800, 1080),
      Size(1200, 600),
    ]) {
      final view = SpaceInvadersPainter.viewOf(size).inflate(.01);
      expect(view.contains(Offset.zero), isTrue, reason: '$size');
      expect(
        view.contains(const Offset(arena, SpaceInvadersGame.arenaHeight)),
        isTrue,
        reason: '$size',
      );
    }
  });

  for (final (size, scale) in [...menuProfiles, (const Size(800, 1280), 1.0)]) {
    testWidgets('Bars stay small and hold huge numbers at $size x$scale', (
      tester,
    ) async {
      final store = await prepareMenu(tester, size, scale);
      addTearDown(store.dispose);
      await tester.pumpWidget(
        MaterialApp(home: SpaceInvadersScreen(store: store)),
      );
      await tester.pump();
      await tester.ensureVisible(find.text('¡Despegar!'));
      await tester.tap(find.text('¡Despegar!'));
      await tester.pump(const Duration(milliseconds: 20));
      final painter = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((p) => p.painter)
          .whereType<SpaceInvadersPainter>()
          .single;
      painter.game
        ..spawnStage(4, 3)
        ..skipEntrances()
        ..score = 98765432
        ..coinsCollected = 1234567
        ..shield = true
        ..applyPower(SpacePowerType.duo)
        ..applyPower(SpacePowerType.spread)
        ..applyPower(SpacePowerType.spread);
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      expect(find.text('98.765.432'), findsOneWidget);
      expect(find.text('Trineo Mecánico Churu'), findsOneWidget);
      final hud = tester.getSize(find.byType(SpaceHudBar)).height;
      final controls = tester.getSize(find.byType(SpaceControlsBar)).height;
      final field = tester
          .getSize(find.byKey(const ValueKey('space-invaders-arena')))
          .height;
      expect(hud / size.height, lessThan(.12));
      expect(controls / size.height, lessThan(.12));
      expect(field / size.height, greaterThan(.76));
      await tester.pumpWidget(const SizedBox());
    });
  }
}
