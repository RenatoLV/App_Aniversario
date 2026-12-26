import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../space_invaders_game.dart';
import 'space_ink.dart';

/// Shots, prizes and the small things that fly around.
class SpaceShotsArt {
  /// Allies are slim, bright and have no outline. Enemy fire is round, dark
  /// edged and sits on a red halo, whatever its color: the shape alone says
  /// who fired it.
  static void bullet(
    Canvas canvas,
    SpaceBullet b,
    double t, {
    double fadeOutY = -60,
  }) {
    final color = Color(b.colorHex);
    // Shots pop out instead of appearing full size, and leave the arena
    // getting smaller, as if they went far away.
    var size = t == 0 ? 1.0 : (.45 + b.age * 6).clamp(0.0, 1.0);
    if (b.y < 20) {
      size *= (1 - (20 - b.y) / (20 - fadeOutY)).clamp(0, 1);
    }
    canvas
      ..save()
      ..translate(b.x, b.y)
      ..scale(size);
    if (b.fromPlayer) {
      canvas.rotate(math.atan2(b.vy, b.vx) + math.pi / 2);
      _ally(canvas, b, color, t);
    } else {
      _foe(canvas, b, color);
    }
    canvas.restore();
  }

  static void _tail(Canvas canvas, Color color, double w, double length) =>
      canvas.drawPath(
        Path()
          ..moveTo(-w / 2, 1)
          ..lineTo(w / 2, 1)
          ..lineTo(0, length)
          ..close(),
        Paint()..color = color.withValues(alpha: .38),
      );

  static void _ally(Canvas canvas, SpaceBullet b, Color color, double t) {
    final ink = SpaceInk(canvas);
    switch (b.style) {
      case SpaceShot.heart:
        _tail(canvas, color, 6, 15);
        ink
          ..shape(SpaceInk.heart(Offset.zero, 5.4), color, outline: false)
          ..dot(const Offset(-2, -1.8), 1.2, Colors.white, outline: false);
      case SpaceShot.claw:
        // One curved scratch per shot. Three claws each, in bursts of six,
        // used to fill the screen with what looked like combs.
        final side = b.vx < 0 ? -1.0 : 1.0;
        ink.shape(
          Path()
            ..moveTo(0, -8)
            ..quadraticBezierTo(side * 4.6, 0, 0, 7)
            ..quadraticBezierTo(side * 1.4, 0, 0, -8),
          color,
          outline: false,
        );
      case SpaceShot.feather:
        ink
          ..shape(
            Path()
              ..moveTo(0, 8)
              ..quadraticBezierTo(-4.6, 0, 0, -9)
              ..quadraticBezierTo(4.6, 0, 0, 8),
            const Color(0xffffb26b),
            outline: false,
          )
          ..line(
            Path()
              ..moveTo(0, 10)
              ..lineTo(0, -5),
            SpaceInk.cream,
            1,
          );
      case SpaceShot.laser:
        b.damage >= 3 ? _superLaser(canvas, t) : _laser(canvas, t);
      default:
        _tail(canvas, color, 7, 15);
        ink.paw(Offset.zero, 5.8, Color.lerp(color, Colors.white, .45)!);
    }
  }

  static void _foe(Canvas canvas, SpaceBullet b, Color color) {
    final ink = SpaceInk(canvas, weight: 1.3);
    canvas.drawCircle(
      Offset.zero,
      8.6 + math.sin(b.age * 14) * .8,
      Paint()..color = const Color(0x59ff3355),
    );
    switch (b.style) {
      case SpaceShot.bubble:
        ink
          ..dot(Offset.zero, 5.6, color)
          ..dot(Offset.zero, 3.2, SpaceInk.plum, outline: false)
          ..dot(const Offset(-1.6, -1.8), 1.4, Colors.white, outline: false);
      case SpaceShot.slime:
        final stretch = 9 + math.sin(b.age * 18) * 1.5;
        ink
          ..shape(
            Path()
              ..moveTo(0, -stretch)
              ..quadraticBezierTo(6.6, 1, 0, 6)
              ..quadraticBezierTo(-6.6, 1, 0, -stretch),
            color,
          )
          ..dot(const Offset(-1.3, 1.6), 1.2, Colors.white, outline: false);
      case SpaceShot.dust:
        canvas.rotate(b.age * 5);
        ink
          ..shape(SpaceInk.star(Offset.zero, 8, tips: 8), color)
          ..dot(Offset.zero, 2.2, SpaceInk.plum, outline: false);
      case SpaceShot.snow:
        canvas.rotate(b.age * 3);
        ink.dot(Offset.zero, 5.8, color);
        for (var i = 0; i < 3; i++) {
          canvas.rotate(math.pi / 3);
          ink.line(
            Path()
              ..moveTo(-3.8, 0)
              ..lineTo(3.8, 0),
            const Color(0xff7a5fc0),
            1.2,
          );
        }
      case SpaceShot.crown:
        canvas.rotate(math.sin(b.age * 10) * .3);
        ink.poly(const [
          Offset(-6, 4.5),
          Offset(-7, -4.5),
          Offset(-2.6, -1),
          Offset(0, -7),
          Offset(2.6, -1),
          Offset(7, -4.5),
          Offset(6, 4.5),
        ], color);
      default:
        canvas.rotate(b.age * 9);
        ink.dot(Offset.zero, 5.6, color);
        for (final o in [-2.2, .6]) {
          ink.line(
            Path()..addArc(
              Rect.fromCenter(center: Offset(0, o), width: 10, height: 6.4),
              math.pi,
              math.pi,
            ),
            Colors.white70,
            1,
          );
        }
    }
  }

  /// The red pointer every cat has chased, finally on their side.
  static void _laser(Canvas canvas, double t) {
    final pulse = 1 + math.sin(t * 40) * .15;
    for (final (w, c) in [
      (8.0 * pulse, const Color(0x38ff3d5e)),
      (3.6, const Color(0xffff5a6e)),
      (1.4, Colors.white),
    ]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: w, height: 34),
          Radius.circular(w / 2),
        ),
        Paint()..color = c,
      );
    }
    canvas.drawCircle(
      const Offset(0, -17),
      2.6 * pulse,
      Paint()..color = Colors.white,
    );
  }

  /// Its second level: two golden strands around a white core.
  static void _superLaser(Canvas canvas, double t) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 17, height: 44),
        const Radius.circular(9),
      ),
      Paint()..color = const Color(0x40ffb13d),
    );
    for (final side in [-1.0, 1.0]) {
      final strand = Path();
      for (var i = 0; i <= 11; i++) {
        final y = -22.0 + i * 4;
        final x = side * math.sin(y * .22 + t * 30) * 5.5;
        i == 0 ? strand.moveTo(x, y) : strand.lineTo(x, y);
      }
      canvas.drawPath(
        strand,
        Paint()
          ..color = side < 0 ? const Color(0xffffd34d) : const Color(0xffff5a6e)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: 3, height: 42),
          const Radius.circular(2),
        ),
        Paint()..color = Colors.white,
      )
      ..drawPath(
        SpaceInk.star(const Offset(0, -21), 7, angle: t * 9),
        Paint()..color = const Color(0xfffff3b8),
      );
  }

  /// Flash at the tip of the ship.
  static void muzzle(Canvas canvas, Offset at, double life, Color color) {
    canvas
      ..drawCircle(at, 9 * life, Paint()..color = color.withValues(alpha: .4))
      ..drawPath(
        SpaceInk.star(at, 8 * life + 2, angle: life * 2),
        Paint()..color = Colors.white,
      );
  }

  static void coin(Canvas canvas, SpaceCoinDrop c, double t, int index) {
    final ink = SpaceInk(canvas);
    canvas
      ..save()
      ..translate(c.x, c.y);
    // More valuable coins are bigger and sparkle.
    final special = c.value >= 5;
    if (special) {
      canvas.drawPath(
        SpaceInk.star(const Offset(7, -7), 4 + math.sin(t * 8 + index) * 1.5),
        Paint()..color = const Color(0xfffff6cf),
      );
    }
    canvas.scale(special ? .92 : .76);
    canvas.scale(math.max(.25, math.cos(t * 7.5 + index).abs()), 1);
    ink
      ..dot(Offset.zero, 9, const Color(0xffffcf3d))
      ..dot(Offset.zero, 6.6, const Color(0xffffe58a), outline: false)
      ..paw(const Offset(0, .4), 4.4, const Color(0xffc9801b));
    canvas.restore();
  }

  static void power(Canvas canvas, SpacePowerDrop d, double t) {
    final color = switch (d.type) {
      SpacePowerType.duo => const Color(0xffff7fbf),
      SpacePowerType.spread => const Color(0xffffa94d),
      SpacePowerType.laser => const Color(0xffff5a6e),
      SpacePowerType.rapid => const Color(0xff4fd6e8),
      SpacePowerType.shield => const Color(0xff7b8cff),
    };
    final ink = SpaceInk(canvas);
    canvas
      ..save()
      ..translate(d.x, d.y);
    // Prizes wear a golden ring; danger, a red halo.
    canvas
      ..drawCircle(
        Offset.zero,
        17 + math.sin(t * 6),
        Paint()
          ..color = const Color(0x99ffd34d)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      )
      ..rotate(math.sin(t * 4 + d.x) * .16)
      ..scale(.74);
    // A treat tin with its picture on the lid.
    ink
      ..box(const Rect.fromLTWH(-15, -12, 30, 27), 7, const Color(0xffdfe7f5))
      ..box(const Rect.fromLTWH(-15, -14, 30, 25), 8, color);
    switch (d.type) {
      case SpacePowerType.duo:
        ink
          ..paw(const Offset(-5, -4), 5.4, Colors.white, angle: -.3)
          ..paw(const Offset(5.5, 2.5), 5.4, Colors.white, angle: .3);
      case SpacePowerType.spread:
        for (final a in [-.6, 0.0, .6]) {
          canvas
            ..save()
            ..translate(0, 6)
            ..rotate(a);
          ink.shape(
            Path()
              ..moveTo(0, 0)
              ..quadraticBezierTo(-5, -8, 0, -16)
              ..quadraticBezierTo(5, -8, 0, 0),
            Colors.white,
            outline: false,
          );
          canvas.restore();
        }
      case SpacePowerType.laser:
        ink
          ..dot(const Offset(0, -2), 7, Colors.white, outline: false)
          ..dot(
            const Offset(0, -2),
            4,
            const Color(0xffff2f4d),
            outline: false,
          );
      case SpacePowerType.rapid:
        for (final x in [-6.0, 0.0, 6.0]) {
          ink.line(
            Path()
              ..moveTo(x + 2, -9)
              ..quadraticBezierTo(x - 2, -2, x - 1, 6),
            Colors.white,
            2.8,
          );
        }
      case SpacePowerType.shield:
        ink.shape(
          SpaceInk.heart(const Offset(0, -2), 7.4),
          Colors.white,
          outline: false,
        );
    }
    canvas.restore();
  }

  static void particle(Canvas canvas, SpaceParticle p) {
    final k = (p.life / p.maxLife).clamp(0.0, 1.0);
    final color = Color(p.colorHex).withValues(alpha: k);
    final at = Offset(p.x, p.y);
    final angle = p.spin * (p.maxLife - p.life);
    switch (p.shape) {
      case SpaceSpark.dot:
        canvas.drawCircle(at, p.size * k, Paint()..color = color);
      case SpaceSpark.star:
        canvas.drawPath(
          SpaceInk.star(at, p.size * (1 + k), angle: angle),
          Paint()..color = color,
        );
      case SpaceSpark.paw:
        SpaceInk(canvas).paw(at, p.size * (1 + k), color, angle: angle);
      case SpaceSpark.scrap:
        canvas
          ..save()
          ..translate(p.x, p.y)
          ..rotate(angle)
          ..drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: p.size * 2,
                height: p.size,
              ),
              const Radius.circular(2),
            ),
            Paint()..color = color,
          )
          ..restore();
    }
  }
}
