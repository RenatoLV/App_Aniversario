import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'bomber_config.dart';

// Every piece is drawn in a 100 × 100 tile, so the board, the menu and the
// scoreboard share the same art at any size.
Paint _p(Color color, [double? stroke]) => Paint()
  ..color = color
  ..style = stroke == null ? PaintingStyle.fill : PaintingStyle.stroke
  ..strokeWidth = stroke ?? 0
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;
RRect _rr(double x, double y, double w, double h, double r) =>
    RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));
Color _dark(Color c, double t) => Color.lerp(c, const Color(0xff1b1424), t)!;
Color _light(Color c, double t) => Color.lerp(c, Colors.white, t)!;

void paintPaw(Canvas c, Offset at, double r, Color color) {
  final p = _p(color);
  c.drawOval(
    Rect.fromCenter(
      center: at + Offset(0, r * .35),
      width: r * 1.3,
      height: r * 1.05,
    ),
    p,
  );
  for (final (x, y) in [(-.75, -.2), (-.28, -.68), (.28, -.68), (.75, -.2)]) {
    c.drawCircle(at + Offset(x * r, y * r), r * .27, p);
  }
}

Path _star(Offset at, double r, int points, double inner, [double turn = 0]) {
  final path = Path();
  for (var i = 0; i < points * 2; i++) {
    final a = turn - math.pi / 2 + i * math.pi / points,
        d = i.isEven ? r : r * inner;
    final q = at + Offset(math.cos(a) * d, math.sin(a) * d);
    i == 0 ? path.moveTo(q.dx, q.dy) : path.lineTo(q.dx, q.dy);
  }
  return path..close();
}

void paintFloor(Canvas c, int map, int x, int y, int seed) {
  final arena = bomberArenas[map], even = (x + y).isEven;
  final base = even ? arena.floor : _dark(arena.floor, .07);
  c.drawRect(const Rect.fromLTWH(-.5, -.5, 101, 101), _p(base));
  switch (map) {
    case 0:
      final blade = _p(_light(arena.floor, .2), 3);
      if (seed % 3 == 0) {
        for (final (dx, h) in [(0.0, 12.0), (8.0, 17.0), (16.0, 11.0)]) {
          final at = Offset(20 + seed % 45 + dx, 72);
          c.drawLine(at, at - Offset(-2, h), blade);
        }
      }
      if (seed % 7 == 1) {
        final at = Offset(30.0 + seed % 40, 36);
        for (var i = 0; i < 5; i++) {
          final a = i * math.pi * 2 / 5;
          c.drawCircle(
            at + Offset(math.cos(a) * 7, math.sin(a) * 7),
            5,
            _p(seed.isEven ? const Color(0xffffe3ec) : const Color(0xfffff3c4)),
          );
        }
        c.drawCircle(at, 4, _p(const Color(0xfff2b33d)));
      }
    case 1:
      // Curved roof tiles, offset every other row.
      final seam = _p(_dark(arena.floor, .2), 3);
      for (var i = 0; i < 2; i++) {
        final top = i * 50.0;
        c.drawArc(
          Rect.fromLTWH(-25 + i * 25.0, top - 24, 50, 48),
          .1,
          2.9,
          false,
          seam,
        );
        c.drawArc(
          Rect.fromLTWH(25 + i * 25.0, top - 24, 50, 48),
          .1,
          2.9,
          false,
          seam,
        );
      }
      if (seed % 9 == 2) {
        c.drawPath(
          _star(const Offset(52, 60), 9, 4, .35),
          _p(const Color(0xffcfe3ff).withValues(alpha: .7)),
        );
      }
    case 2:
      c.drawRRect(_rr(5, 5, 90, 90, 12), _p(_light(base, .1)));
      if (seed % 5 == 0) {
        for (final (dx, dy, color) in [
          (28.0, 36.0, 0xffffffff),
          (62.0, 58.0, 0xfffff0a8),
          (44.0, 74.0, 0xffbdeedd),
        ]) {
          c.drawLine(
            Offset(dx, dy),
            Offset(dx + 7, dy + 5),
            _p(Color(color).withValues(alpha: .8), 4),
          );
        }
      }
    default:
      final joint = _p(_dark(arena.floor, .16), 3);
      c.drawRRect(_rr(4, 4, 92, 92, 7), joint);
      if (seed % 4 == 1) {
        c.drawPath(
          Path()
            ..moveTo(14, 30)
            ..lineTo(32, 42)
            ..lineTo(28, 60),
          joint,
        );
      }
      if (seed % 11 == 3) {
        paintPaw(c, const Offset(52, 54), 15, _dark(arena.floor, .14));
      }
  }
}

/// Solid pillars. They rise above their tile, which gives the board depth.
void paintWall(Canvas c, int map, int seed, {required bool border}) {
  final wall = bomberArenas[map].wall;
  c.drawOval(
    const Rect.fromLTWH(0, 74, 104, 34),
    _p(const Color(0xff120c18).withValues(alpha: .25)),
  );
  switch (map) {
    case 0:
      if (border) {
        c.drawRRect(_rr(0, 24, 100, 76, 8), _p(const Color(0xff7d563a)));
        for (var i = 0; i < 3; i++) {
          final x = 4.0 + i * 32;
          final picket = Path()
            ..moveTo(x, 98)
            ..lineTo(x, 4)
            ..lineTo(x + 14, -14)
            ..lineTo(x + 28, 4)
            ..lineTo(x + 28, 98)
            ..close();
          c.drawPath(picket, _p(const Color(0xfff1ead9)));
          c.drawPath(picket, _p(const Color(0xffb7a98e), 3));
        }
        c.drawRRect(_rr(0, 40, 100, 13, 4), _p(const Color(0xffdcd0b6)));
      } else {
        c.drawRRect(_rr(6, 14, 88, 82, 26), _p(const Color(0xff2f6847)));
        for (final (x, y, r) in [
          (28.0, 20.0, 25.0),
          (66.0, 16.0, 28.0),
          (48.0, 6.0, 22.0),
          (24.0, 46.0, 20.0),
          (76.0, 44.0, 20.0),
        ]) {
          c.drawCircle(Offset(x, y), r, _p(const Color(0xff4c9a63)));
        }
        for (final (x, y) in [(40.0, 0.0), (68.0, 8.0), (22.0, 20.0)]) {
          c.drawCircle(Offset(x, y), 8, _p(const Color(0xff7cc583)));
        }
        for (final (x, y) in [(34.0, 34.0), (64.0, 40.0), (52.0, 18.0)]) {
          c.drawCircle(
            Offset(x, y),
            7,
            _p(seed.isEven ? const Color(0xffffb3c7) : const Color(0xfffff0b0)),
          );
          c.drawCircle(Offset(x, y), 2.8, _p(const Color(0xffe58f2d)));
        }
      }
    case 1:
      final brick = border ? const Color(0xff7f8dbb) : const Color(0xffb4685f);
      c.drawRRect(_rr(6, 0, 88, 98, 6), _p(_dark(brick, .3)));
      for (var row = 0; row < 4; row++) {
        for (var i = -1; i < 3; i++) {
          final x = 8 + i * 42.0 + (row.isOdd ? 21 : 0);
          final r = Rect.fromLTWH(
            x,
            18.0 + row * 20,
            38,
            16,
          ).intersect(const Rect.fromLTWH(8, 0, 84, 100));
          if (r.width > 3) {
            c.drawRRect(
              RRect.fromRectAndRadius(r, const Radius.circular(3)),
              _p(Color.lerp(brick, Colors.white, ((row + i) % 3) * .07)!),
            );
          }
        }
      }
      c.drawRRect(_rr(0, -14, 100, 28, 7), _p(_light(brick, .3)));
      c.drawRRect(_rr(0, 6, 100, 8, 4), _p(_dark(brick, .18)));
      if (!border) {
        c.drawOval(
          const Rect.fromLTWH(24, -10, 52, 15),
          _p(const Color(0xff2a2040)),
        );
      }
    case 2:
      if (border) {
        c.drawRRect(_rr(0, 6, 100, 92, 14), _p(const Color(0xffd98aa8)));
        c.drawRRect(_rr(0, -12, 100, 44, 20), _p(const Color(0xfffff1f5)));
        for (final x in [16.0, 50.0, 84.0]) {
          c.drawCircle(Offset(x, 32), 14, _p(const Color(0xfffff1f5)));
        }
        c.drawCircle(
          Offset(50, -2),
          8,
          _p(seed.isEven ? const Color(0xffff8fa5) : const Color(0xff9fe0cb)),
        );
      } else {
        // A jar of jam with a cat label.
        final jam = seed.isEven
            ? const Color(0xffd9476a)
            : const Color(0xffe58a2e);
        c.drawRRect(_rr(8, 8, 84, 90, 20), _p(_light(jam, .55)));
        c.drawRRect(_rr(14, 22, 72, 70, 15), _p(jam));
        c.drawRRect(_rr(22, 42, 56, 34, 7), _p(const Color(0xfffff4df)));
        paintPaw(c, const Offset(50, 60), 11, _dark(jam, .2));
        c.drawRRect(_rr(10, -14, 80, 26, 8), _p(const Color(0xfff7e3c0)));
        c.drawRRect(_rr(10, 2, 80, 10, 4), _p(const Color(0xffd9b98a)));
        c.drawLine(
          const Offset(20, 30),
          const Offset(20, 60),
          _p(Colors.white.withValues(alpha: .6), 5),
        );
      }
    default:
      c.drawRRect(_rr(4, 66, 92, 32, 5), _p(_dark(wall, .28)));
      c.drawRRect(_rr(13, 4, 74, 72, 5), _p(_dark(wall, .12)));
      for (final x in [22.0, 40.0, 58.0, 74.0]) {
        c.drawLine(Offset(x, 16), Offset(x, 68), _p(_dark(wall, .3), 4));
      }
      c.drawRRect(_rr(2, -14, 96, 28, 7), _p(_light(wall, .2)));
      c.drawRRect(_rr(2, 5, 96, 9, 4), _p(_dark(wall, .2)));
      if (!border) {
        c.drawPath(
          Path()
            ..moveTo(35, 32)
            ..lineTo(38, 24)
            ..lineTo(46, 30)
            ..lineTo(54, 30)
            ..lineTo(62, 24)
            ..lineTo(65, 32)
            ..quadraticBezierTo(66, 52, 50, 54)
            ..quadraticBezierTo(34, 52, 35, 32),
          _p(const Color(0xffa9edc7)),
        );
      }
  }
}

/// What the bombs break: a gift box, a suitcase, a cookie or a clay pot.
void paintCrate(Canvas c, int map, int seed) {
  c.drawOval(
    const Rect.fromLTWH(4, 72, 94, 30),
    _p(const Color(0xff120c18).withValues(alpha: .24)),
  );
  final line = _p(const Color(0xff3a2430), 4);
  switch (map) {
    case 0:
      c.drawRRect(_rr(8, 20, 84, 74, 7), _p(const Color(0xffc98d55)));
      c.drawRRect(_rr(8, 2, 84, 30, 7), _p(const Color(0xffe8b67c)));
      c.drawRRect(_rr(41, 2, 18, 92, 2), _p(const Color(0xfff6dcae)));
      c.drawRRect(_rr(8, 2, 84, 92, 7), line);
      c.drawLine(const Offset(8, 32), const Offset(92, 32), line);
      paintPaw(c, const Offset(50, 62), 14, const Color(0xff7c4a2c));
    case 1:
      c.drawPath(
        Path()
          ..moveTo(36, 12)
          ..quadraticBezierTo(36, -8, 50, -8)
          ..quadraticBezierTo(64, -8, 64, 12),
        _p(const Color(0xff4a3866), 8),
      );
      c.drawRRect(_rr(6, 10, 88, 84, 14), _p(const Color(0xff8f6fc4)));
      c.drawRRect(_rr(6, 10, 88, 26, 14), _p(const Color(0xffb193e0)));
      for (final x in [22.0, 68.0]) {
        c.drawRRect(_rr(x, 10, 11, 84, 2), _p(const Color(0xff5d4590)));
        c.drawCircle(Offset(x + 5.5, 50), 5, _p(const Color(0xffffdf87)));
      }
      c.drawRRect(_rr(6, 10, 88, 84, 14), line);
      c.drawPath(
        _star(const Offset(50, 66), 12, 5, .45),
        _p(const Color(0xffffdf87)),
      );
    case 2:
      c.drawCircle(const Offset(50, 54), 43, _p(const Color(0xff9c6233)));
      c.drawCircle(const Offset(50, 46), 43, _p(const Color(0xffe2a965)));
      c.drawCircle(const Offset(50, 46), 43, line);
      c.drawArc(
        const Rect.fromLTWH(16, 12, 68, 68),
        3.5,
        1.4,
        false,
        _p(const Color(0xfff6cf95), 6),
      );
      for (final (x, y, r) in [
        (34.0, 32.0, 8.0),
        (62.0, 28.0, 7.0),
        (52.0, 52.0, 9.0),
        (30.0, 60.0, 6.0),
        (72.0, 56.0, 7.0),
      ]) {
        c.drawCircle(Offset(x, y), r, _p(const Color(0xff5b3322)));
        c.drawCircle(Offset(x - 2, y - 2), r * .3, _p(const Color(0xff9a6547)));
      }
    default:
      final pot = Path()
        ..moveTo(32, 10)
        ..cubicTo(2, 30, 6, 80, 32, 95)
        ..lineTo(68, 95)
        ..cubicTo(94, 80, 98, 30, 68, 10)
        ..close();
      c.drawPath(pot, _p(const Color(0xffc3673f)));
      c.save();
      c.clipPath(pot);
      c.drawRect(
        const Rect.fromLTWH(0, 38, 100, 24),
        _p(const Color(0xfff0c987)),
      );
      for (var i = 0; i < 6; i++) {
        final x = i * 20.0 - 6;
        c.drawPath(
          Path()
            ..moveTo(x, 60)
            ..lineTo(x + 10, 42)
            ..lineTo(x + 20, 60),
          _p(const Color(0xff27786f), 5),
        );
      }
      c.drawRect(
        const Rect.fromLTWH(12, 0, 9, 100),
        _p(Colors.white.withValues(alpha: .22)),
      );
      c.restore();
      c.drawPath(pot, line);
      c.drawRRect(_rr(24, -4, 52, 18, 7), _p(const Color(0xffdf8656)));
      c.drawRRect(_rr(24, -4, 52, 18, 7), line);
  }
}

extension KittenPowerColor on KittenPower {
  Color get color => const [
    Color(0xffff7fa8),
    Color(0xffffc648),
    Color(0xff4fc3f7),
    Color(0xffd59a5b),
    Color(0xff7ed977),
    Color(0xffc79bff),
  ][index];
}

/// The object itself, without its pedestal.
void paintPowerIcon(Canvas c, KittenPower power) {
  const ink = Color(0xff3a2430);
  final line = _p(ink, 4), color = power.color;
  switch (power) {
    case KittenPower.yarn:
      c.drawPath(
        Path()
          ..moveTo(66, 74)
          ..cubicTo(82, 92, 92, 68, 96, 84),
        _p(color, 5),
      );
      c.drawCircle(const Offset(48, 50), 33, _p(color));
      c.save();
      c.clipPath(
        Path()
          ..addOval(Rect.fromCircle(center: const Offset(48, 50), radius: 33)),
      );
      for (var i = 0; i < 4; i++) {
        c.drawOval(
          Rect.fromLTWH(8 + i * 13.0, 12, 42, 80),
          _p(const Color(0xffb93f6d), 3.5),
        );
      }
      c.drawArc(
        const Rect.fromLTWH(8, 34, 84, 50),
        3.3,
        2.6,
        false,
        _p(const Color(0xffffd3e1), 4),
      );
      c.restore();
      c.drawCircle(const Offset(48, 50), 33, line);
    case KittenPower.tuna:
      c.drawOval(
        const Rect.fromLTWH(12, 52, 76, 34),
        _p(const Color(0xff9a8a9c)),
      );
      c.drawRect(const Rect.fromLTWH(12, 36, 76, 33), _p(color));
      c.drawOval(
        const Rect.fromLTWH(12, 20, 76, 32),
        _p(const Color(0xffe6e4ee)),
      );
      c.drawOval(
        const Rect.fromLTWH(22, 25, 56, 21),
        _p(const Color(0xffee9c8a)),
      );
      c.drawPath(
        Path()
          ..moveTo(30, 66)
          ..quadraticBezierTo(46, 54, 60, 66)
          ..lineTo(70, 59)
          ..lineTo(70, 75)
          ..lineTo(60, 68)
          ..quadraticBezierTo(46, 80, 30, 66),
        _p(const Color(0xff31507a)),
      );
      c.drawPath(
        Path()
          ..moveTo(12, 36)
          ..lineTo(12, 69)
          ..arcToPoint(
            const Offset(88, 69),
            radius: const Radius.elliptical(38, 17),
            clockwise: false,
          )
          ..lineTo(88, 36),
        line,
      );
      c.drawOval(const Rect.fromLTWH(12, 20, 76, 32), line);
    case KittenPower.fish:
      for (final (y, w) in [(34.0, 14.0), (50.0, 20.0), (66.0, 14.0)]) {
        c.drawLine(Offset(4, y), Offset(4 + w, y), _p(Colors.white, 5));
      }
      final fish = Path()
        ..moveTo(92, 50)
        ..cubicTo(78, 18, 50, 22, 40, 44)
        ..lineTo(22, 28)
        ..lineTo(26, 50)
        ..lineTo(22, 72)
        ..lineTo(40, 56)
        ..cubicTo(50, 78, 78, 82, 92, 50)
        ..close();
      c.drawPath(fish, _p(color));
      c.drawArc(
        const Rect.fromLTWH(48, 32, 26, 36),
        -1.3,
        2.6,
        false,
        _p(const Color(0xff1f7fb0), 4),
      );
      c.drawPath(fish, line);
      c.drawCircle(const Offset(78, 44), 6, _p(Colors.white));
      c.drawCircle(const Offset(79, 44), 3, _p(ink));
    case KittenPower.box:
      c.drawPath(
        Path()
          ..moveTo(26, 44)
          ..lineTo(28, 16)
          ..lineTo(42, 30)
          ..lineTo(58, 30)
          ..lineTo(72, 16)
          ..lineTo(74, 44)
          ..close(),
        _p(const Color(0xff4b4453)),
      );
      c.drawCircle(const Offset(41, 40), 5.5, _p(const Color(0xffe9f37c)));
      c.drawCircle(const Offset(59, 40), 5.5, _p(const Color(0xffe9f37c)));
      c.drawRRect(_rr(16, 48, 68, 40, 4), _p(color));
      c.drawPath(
        Path()
          ..moveTo(16, 48)
          ..lineTo(4, 60)
          ..moveTo(84, 48)
          ..lineTo(96, 60),
        _p(_dark(color, .2), 9),
      );
      c.drawRRect(_rr(16, 48, 68, 40, 4), line);
      paintPaw(c, const Offset(50, 68), 9, _dark(color, .4));
    case KittenPower.paw:
      for (var i = 0; i < 4; i++) {
        final a = math.pi / 4 + i * math.pi / 2;
        final at = Offset(50 + math.cos(a) * 20, 48 + math.sin(a) * 20);
        c.drawCircle(at, 21, _p(color));
        c.drawCircle(at, 21, line);
      }
      c.drawCircle(const Offset(50, 48), 24, _p(color));
      paintPaw(c, const Offset(50, 49), 17, const Color(0xfffff8dc));
    case KittenPower.cake:
      final slice = Path()
        ..moveTo(12, 50)
        ..lineTo(84, 34)
        ..lineTo(88, 80)
        ..lineTo(14, 86)
        ..close();
      c.drawPath(slice, _p(const Color(0xfff8dfae)));
      c.drawLine(
        const Offset(14, 69),
        const Offset(86, 58),
        _p(const Color(0xffe85d7f), 7),
      );
      c.drawPath(
        Path()
          ..moveTo(12, 50)
          ..quadraticBezierTo(44, 22, 84, 34)
          ..lineTo(84, 44)
          ..quadraticBezierTo(50, 44, 12, 58)
          ..close(),
        _p(color),
      );
      c.drawPath(slice, line);
      c.drawCircle(const Offset(58, 22), 11, _p(const Color(0xffe5385f)));
      c.drawCircle(const Offset(58, 22), 11, line);
      c.drawCircle(const Offset(54, 18), 3, _p(Colors.white));
  }
}

class BomberPowerPainter extends CustomPainter {
  const BomberPowerPainter(this.power, {this.active = true});
  final KittenPower power;
  final bool active;
  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 100, size.height / 100);
    if (!active) {
      c.saveLayer(
        const Rect.fromLTWH(-20, -20, 140, 140),
        Paint()..color = Colors.white.withValues(alpha: .35),
      );
    }
    paintPowerIcon(c, power);
    if (!active) c.restore();
    c.restore();
  }

  @override
  bool shouldRepaint(BomberPowerPainter old) =>
      power != old.power || active != old.active;
}

/// A cat-shaped bomb that gets angrier as the fuse, drawn as a ring, runs out.
void paintBomb(
  Canvas c, {
  required Color collar,
  required double left,
  double time = 0,
  bool ring = true,
}) {
  final hurry = 1 - left,
      pulse = 1 + math.sin(time * (7 + hurry * 20)) * (.03 + hurry * .05),
      hot = left < .3 && math.sin(time * 36) > 0;
  c.save();
  c.translate(50, 56);
  c.scale(pulse, 2 - pulse);
  c.translate(-50, -56);
  final body = hot ? const Color(0xffe0435a) : const Color(0xff2f2a47);
  for (final s in [-1.0, 1.0]) {
    c.drawPath(
      Path()
        ..moveTo(50 + s * 30, 44)
        ..lineTo(50 + s * 27, 14)
        ..lineTo(50 + s * 7, 27)
        ..close(),
      _p(body)
        ..strokeWidth = 5
        ..strokeJoin = StrokeJoin.round,
    );
    c.drawPath(
      Path()
        ..moveTo(50 + s * 25, 34)
        ..lineTo(50 + s * 24, 21)
        ..lineTo(50 + s * 14, 28)
        ..close(),
      _p(collar),
    );
  }
  c.drawCircle(const Offset(50, 56), 34, _p(body));
  c.drawArc(
    const Rect.fromLTWH(22, 28, 56, 56),
    3.5,
    .9,
    false,
    _p(Colors.white.withValues(alpha: .55), 6),
  );
  c.drawArc(
    const Rect.fromLTWH(18, 24, 64, 64),
    .55,
    2.04,
    false,
    _p(collar, 7),
  );
  for (final s in [-1.0, 1.0]) {
    c.drawOval(
      Rect.fromCenter(center: Offset(50 + s * 13, 55), width: 11, height: 13),
      _p(Colors.white),
    );
    c.drawCircle(Offset(50 + s * 12, 56), 3.2, _p(const Color(0xff1a1424)));
    c.drawLine(
      Offset(50 + s * 21, 45 - hurry * 4),
      Offset(50 + s * 7, 46 + hurry * 4),
      _p(body, 6),
    );
  }
  c.restore();
  final fuse = Path()
    ..moveTo(50, 24)
    ..quadraticBezierTo(54, 6, 68, 8);
  c.drawPath(fuse, _p(const Color(0xffb98a5c), 5));
  final spark = 9 + math.sin(time * 40) * 3;
  c.drawPath(
    _star(const Offset(70, 7), spark + 4, 6, .5, time * 6),
    _p(const Color(0xffff9d3c)),
  );
  c.drawPath(
    _star(const Offset(70, 7), spark * .6, 6, .5, -time * 6),
    _p(const Color(0xfffff6c2)),
  );
  if (ring) {
    c.drawArc(
      const Rect.fromLTWH(2, 8, 96, 96),
      -math.pi / 2,
      math.pi * 2 * left.clamp(0, 1),
      false,
      _p(left < .3 ? const Color(0xffff5a5a) : collar, 5),
    );
  }
}

class BomberBombSymbol extends CustomPainter {
  const BomberBombSymbol({this.collar = const Color(0xffffdc89)});
  final Color collar;
  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 100, size.height / 100);
    paintBomb(c, collar: collar, left: 1, ring: false);
    c.restore();
  }

  @override
  bool shouldRepaint(BomberBombSymbol old) => collar != old.collar;
}
