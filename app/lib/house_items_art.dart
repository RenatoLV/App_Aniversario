import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'house_items.dart';
import 'paw_art.dart';

/// A pen over a box 100 units tall, so every object reads as a few strokes.
class _Pen {
  final Canvas c;
  const _Pen(this.c);
  Paint ink(Color color, [double? line]) => Paint()
    ..color = color
    ..style = line == null ? PaintingStyle.fill : PaintingStyle.stroke
    ..strokeWidth = line ?? 1
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  void box(double l, double t, double w, double h, Color k, [double r = 3]) =>
      c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(r)),
        ink(k),
      );
  void oval(
    double x,
    double y,
    double rx,
    double ry,
    Color k, [
    double? line,
  ]) => c.drawOval(
    Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2),
    ink(k, line),
  );
  void dot(double x, double y, double r, Color k) =>
      c.drawCircle(Offset(x, y), r, ink(k));
  void line(
    double x,
    double y,
    double x2,
    double y2,
    Color k, [
    double w = 2,
  ]) => c.drawLine(Offset(x, y), Offset(x2, y2), ink(k, w));
  void poly(List<double> p, Color k, [double? line]) {
    final path = Path()..moveTo(p[0], p[1]);
    for (var i = 2; i < p.length; i += 2) {
      path.lineTo(p[i], p[i + 1]);
    }
    c.drawPath(path..close(), ink(k, line));
  }

  /// A curve through a control point.
  void bend(
    double x,
    double y,
    double cx,
    double cy,
    double x2,
    double y2,
    Color k, [
    double w = 2,
  ]) => c.drawPath(
    Path()
      ..moveTo(x, y)
      ..quadraticBezierTo(cx, cy, x2, y2),
    ink(k, w),
  );
  void leaf(double x, double y, double len, double angle, Color k) {
    c.save();
    c.translate(x, y);
    c.rotate(angle);
    c.drawPath(
      Path()
        ..moveTo(0, 0)
        ..cubicTo(-len * .42, -len * .3, -len * .3, -len * .8, 0, -len)
        ..cubicTo(len * .3, -len * .8, len * .42, -len * .3, 0, 0),
      ink(k),
    );
    c.restore();
  }

  void heart(double x, double y, double r, Color k, [double? line]) =>
      c.drawPath(
        Path()
          ..moveTo(x, y + r)
          ..cubicTo(
            x - r * 1.7,
            y - r * .1,
            x - r * .9,
            y - r * 1.2,
            x,
            y - r * .35,
          )
          ..cubicTo(x + r * .9, y - r * 1.2, x + r * 1.7, y - r * .1, x, y + r),
        ink(k, line),
      );
  void star(double x, double y, double r, Color k, [double? line]) => poly(
    [
      for (var i = 0; i < 10; i++) ...[
        x + math.sin(i * math.pi / 5) * (i.isEven ? r : r * .48),
        y - math.cos(i * math.pi / 5) * (i.isEven ? r : r * .48),
      ],
    ],
    k,
    line,
  );
  void paw(double x, double y, double size, Color k) =>
      paintPawMark(c, Offset(x, y), size, k);
  void eyes(double x, double y, double gap, [double r = 1.8]) {
    dot(x - gap, y, r, _dark);
    dot(x + gap, y, r, _dark);
  }

  void glow(double x, double y, double r, Color k, double strength) =>
      c.drawCircle(
        Offset(x, y),
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              k.withValues(alpha: strength),
              k.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: Offset(x, y), radius: r)),
      );
  void pot(double x, double top, double w, double h, Color k) {
    poly([
      x - w / 2, top, x + w / 2, top, //
      x + w * .38, top + h, x - w * .38, top + h,
    ], k);
    box(x - w * .56, top - 3, w * 1.12, 7, Color.lerp(k, Colors.white, .25)!);
  }
}

const _dark = Color(0xff4a3a35),
    _wood = Color(0xffb98a62),
    _deep = Color(0xff8c6448),
    _pale = Color(0xffe3c39c),
    _cream = Color(0xfffff5e2),
    _green = Color(0xff6f9f80),
    _lime = Color(0xff94bd8d),
    _pine = Color(0xff4f7a62),
    _pink = Color(0xffe9a3b4),
    _red = Color(0xffd2564f),
    _blue = Color(0xff7fb2d0),
    _gold = Color(0xffffc95c),
    _lila = Color(0xffa99bd0),
    _shade = Color(0x22382420);

/// Draws an object in its box. [accent] is the room's color, or null, and
/// [night] how dark it is, for the ones that give light.
void paintHouseItem(
  Canvas canvas,
  Rect at,
  String id, {
  Color? accent,
  double night = 0,
  bool flip = false,
}) {
  final kind = houseItemById(id);
  if (kind == null || at.isEmpty) return;
  canvas.save();
  canvas.translate(at.left, at.top);
  if (flip) {
    canvas.translate(at.width, 0);
    canvas.scale(-1, 1);
  }
  canvas.scale(at.height / 100);
  final p = _Pen(canvas), w = 100 * kind.aspect, m = w / 2;
  final base = accent ?? const Color(0xffd7967c);
  final soft = Color.lerp(base, Colors.white, .4)!;
  final deep = Color.lerp(base, _dark, .25)!;
  final light = .16 + night * .5;
  if (kind.place != ItemPlace.wall && id != 'viprug') {
    p.oval(m, 97, w * .46, 3.5, _shade);
  }
  switch (id) {
    case 'sofa':
      p.box(12, 92, 7, 8, _deep);
      p.box(w - 19, 92, 7, 8, _deep);
      p.box(12, 18, w - 24, 60, base, 16);
      p.box(18, 26, w / 2 - 20, 40, soft, 9);
      p.box(w / 2 + 2, 26, w / 2 - 20, 40, soft, 9);
      p.box(14, 58, w - 28, 34, base, 8);
      p.box(20, 56, w / 2 - 22, 18, soft, 7);
      p.box(w / 2 + 2, 56, w / 2 - 22, 18, soft, 7);
      p.box(2, 42, 22, 52, deep, 10);
      p.box(w - 24, 42, 22, 52, deep, 10);
      p.heart(m, 45, 10, _pink);
    case 'armchair':
      p.box(16, 90, 7, 10, _deep);
      p.box(w - 23, 90, 7, 10, _deep);
      p.box(12, 6, w - 24, 80, base, 24);
      p.box(20, 14, w - 40, 46, soft, 17);
      p.box(16, 58, w - 32, 34, soft, 8);
      p.box(2, 44, 20, 50, deep, 10);
      p.box(w - 22, 44, 20, 50, deep, 10);
      p.paw(m, 36, 22, base);
    case 'pouf':
      p.box(4, 14, w - 8, 82, base, 34);
      for (var i = 1; i < 6; i++) {
        final x = w * i / 6;
        p.bend(m, 14, x + (x - m) * .5, 55, x, 95, deep, 2.5);
      }
      p.oval(m, 20, m - 16, 13, soft);
      p.dot(m, 18, 5, deep);
    case 'stool':
      p.poly([22, 30, 34, 30, 26, 98, 13, 98], _deep);
      p.poly([w - 22, 30, w - 34, 30, w - 26, 98, w - 13, 98], _deep);
      p.box(20, 64, w - 40, 8, _wood);
      p.oval(m, 28, m - 5, 15, _wood);
      p.oval(m, 22, m - 5, 15, soft);
      p.paw(m, 22, 20, base);
    case 'table':
      p.poly([20, 34, 32, 34, 28, 98, 18, 98], _deep);
      p.poly([w - 20, 34, w - 32, 34, w - 28, 98, w - 18, 98], _deep);
      p.box(3, 24, w - 6, 14, _wood, 6);
      p.box(3, 22, w - 6, 7, _pale, 4);
      p.poly([m - 34, 23, m + 34, 23, m + 22, 46, m - 22, 46], _cream);
      p.heart(m, 34, 6, base);
    case 'bookcase':
      p.box(2, 0, w - 4, 97, _deep, 4);
      const books = [_red, _blue, _gold, _green, _lila, _pink, _cream];
      for (var row = 0; row < 4; row++) {
        final top = 4 + row * 23.0;
        p.box(6, top, w - 12, 19, const Color(0xff6b4b39), 1);
        var x = 8.0;
        for (var i = 0; x < w - 14 && !(row == 1 && i > 5); i++) {
          final bw = 4 + (i * 7 + row * 3) % 4, bh = 12.0 + (i * 5 + row) % 6;
          p.box(x, top + 19 - bh, bw + 0, bh, books[(i + row * 2) % 7], 1);
          x += bw + 1;
        }
        if (row == 1) {
          p.pot(w - 17, top + 11, 11, 8, base);
          p.leaf(w - 17, top + 9, 10, -.5, _lime);
          p.leaf(w - 17, top + 9, 10, .5, _green);
        }
      }
    case 'tv':
      p.poly([14, 72, w - 14, 72, w - 6, 97, 6, 97], _wood);
      p.box(12, 80, w - 24, 5, _pale, 2);
      p.line(m, 16, m - 20, 1, _dark, 2.4);
      p.line(m, 16, m + 20, 1, _dark, 2.4);
      p.box(8, 14, w - 16, 58, base, 11);
      p.box(15, 20, w - 46, 45, const Color(0xff9fd8d0), 8);
      p.paw(15 + (w - 46) / 2, 43, 28, _cream);
      p.dot(w - 20, 32, 5, _cream);
      p.dot(w - 20, 47, 5, _cream);
    case 'record':
      p.box(6, 42, w - 12, 50, _wood, 5);
      p.line(16, 92, 12, 99, _deep, 5);
      p.line(w - 16, 92, w - 12, 99, _deep, 5);
      for (var i = 0; i < 9; i++) {
        p.box(14 + i * 9.0, 55, 6, 30, [_red, _blue, _gold, soft][i % 4], 1);
      }
      p.poly([12, 6, w - 26, 6, w - 12, 40, 6, 40], const Color(0x88cfe8ee));
      p.oval(m - 8, 34, 34, 9, _dark);
      p.oval(m - 8, 34, 11, 3, base);
      p.line(w - 18, 20, m + 12, 32, _cream, 3);
    case 'chest':
      p.box(4, 34, w - 8, 62, _wood, 5);
      p.box(2, 8, w - 4, 42, _deep, 18);
      p.box(2, 38, w - 4, 10, _pale, 2);
      for (final x in [20.0, w - 32]) {
        p.box(x, 9, 11, 87, _gold, 2);
      }
      p.box(m - 11, 36, 22, 24, _gold, 5);
      p.heart(m, 48, 6, _deep);
    case 'heater':
      p.box(m - 7, 0, 14, 24, _dark, 3);
      p.box(6, 18, w - 12, 72, const Color(0xff6d6470), 12);
      p.box(12, 90, 9, 9, _dark);
      p.box(w - 21, 90, 9, 9, _dark);
      p.glow(m, 58, 56, const Color(0xffff9b4a), light);
      p.box(16, 34, w - 32, 44, const Color(0xff35262a), 9);
      p.leaf(m - 9, 76, 28, -.2, const Color(0xffff8a3c));
      p.leaf(m + 10, 76, 25, .22, const Color(0xffff8a3c));
      p.leaf(m, 77, 36, 0, _gold);
      p.leaf(m, 77, 17, 0, _cream);
    case 'scratcher':
      p.box(4, 88, w - 8, 9, base, 4);
      p.box(m - 9, 14, 18, 75, _pale, 5);
      for (var y = 18.0; y < 88; y += 5) {
        p.line(m - 8, y + 2, m + 8, y, _wood, 1.6);
      }
      p.oval(m, 12, 19, 9, soft);
      p.line(m + 15, 14, m + 19, 40, _dark, 1);
      p.dot(m + 19, 44, 5, _pink);
    case 'tower':
      p.box(4, 91, w - 8, 7, base, 3);
      for (final (x, top) in [(17.0, 30.0), (w - 26, 10.0)]) {
        p.box(x, top, 10, 82 - (top - 10), _pale, 2);
        for (var y = top + 3; y < 90; y += 4) {
          p.line(x, y + 1, x + 10, y, _wood, 1.2);
        }
      }
      p.box(4, 56, w - 8, 36, base, 6);
      p.oval(m, 74, 14, 14, const Color(0xff5b4541));
      p.box(2, 52, w - 4, 7, soft, 3);
      p.box(3, 28, 38, 7, soft, 3);
      p.box(w - 42, 4, 40, 9, soft, 5);
      p.line(w - 38, 12, w - 38, 26, _dark, 1);
      p.dot(w - 38, 28, 3.5, _red);
    case 'tent':
      p.poly([m, 6, w - 4, 96, 4, 96], base);
      p.poly([m, 6, m + 25, 96, m - 25, 96], const Color(0xff6b5049));
      p.poly([m, 6, m - 4, 50, m - 30, 96, m - 40, 96], soft);
      p.poly([m, 6, m + 4, 50, m + 30, 96, m + 40, 96], soft);
      p.line(m - 7, 0, m, 8, _deep, 3);
      p.line(m + 7, 0, m, 8, _deep, 3);
      p.oval(m, 92, 22, 5, _cream);
      for (final (x, y) in [(20.0, 82.0), (w - 20, 82.0), (31.0, 60.0)]) {
        p.star(x, y, 4, _cream);
      }
    case 'box':
      p.poly([14, 32, w - 14, 32, w - 14, 97, 14, 97], const Color(0xffcf9f6c));
      p.poly([14, 32, w - 14, 32, w - 24, 48, 24, 48], const Color(0xff9a7049));
      p.poly([14, 32, 0, 12, 14, 8, 28, 28], _pale);
      p.poly([w - 14, 32, w, 12, w - 14, 8, w - 28, 28], _pale);
      p.box(m - 7, 48, 14, 49, const Color(0x55fff0d0), 0);
      p.paw(m, 72, 26, const Color(0xaa7d5636));
    case 'aquarium':
      p.box(4, 8, w - 8, 88, const Color(0xffa5dbe6), 10);
      p.box(4, 78, w - 8, 18, _pale, 8);
      p.bend(26, 80, 16, 58, 27, 38, _green, 4);
      p.bend(36, 80, 45, 62, 35, 50, _lime, 4);
      for (final (x, y, k) in [(m + 8, 40.0, _gold), (m + 26, 60.0, _red)]) {
        p.poly([x + 8, y, x + 19, y - 8, x + 19, y + 8], k);
        p.oval(x, y, 11, 7, k);
        p.dot(x - 5, y - 1, 1.6, _dark);
      }
      for (final (x, y) in [(m - 6, 26.0), (m - 2, 34.0), (w - 22, 24.0)]) {
        p.oval(x, y, 3, 3, _cream, 1.4);
      }
      p.box(2, 4, w - 4, 8, deep, 3);
    case 'clock':
      p.poly([8, 30, 12, 2, 34, 18], base);
      p.poly([w - 8, 30, w - 12, 2, w - 34, 18], base);
      p.oval(m, 46, m - 3, 36, base);
      p.oval(m, 46, m - 13, 27, _cream);
      for (var i = 0; i < 12; i++) {
        final a = i * math.pi / 6;
        p.dot(m + math.sin(a) * 23, 46 - math.cos(a) * 23, 1.6, deep);
      }
      p.line(m, 46, m, 30, _dark, 3);
      p.line(m, 46, m + 12, 51, _dark, 3);
      p.bend(m, 82, m + 8, 90, m - 3, 98, deep, 6);
    case 'shelf':
      const books = [_red, _gold, _blue, _green, _lila];
      for (var i = 0; i < 11; i++) {
        final h = 38.0 + (i * 13) % 24;
        p.box(18 + i * 10.0, 78 - h, 9, h, books[i % 5], 1.5);
      }
      p.poly([132, 78, 146, 34, 155, 37, 142, 78], _pink);
      p.pot(w - 34, 56, 24, 22, base);
      p.leaf(w - 34, 54, 30, -.5, _green);
      p.leaf(w - 34, 54, 34, .3, _lime);
      p.box(4, 78, w - 8, 10, _wood, 3);
      p.poly([24, 88, 34, 88, 24, 99], _deep);
      p.poly([w - 24, 88, w - 34, 88, w - 24, 99], _deep);
    case 'plantshelf':
      for (final (i, x) in [28.0, 72.0, 118.0, 160.0].indexed) {
        for (final a in [-.6, -.1, .5]) {
          p.leaf(x, 52, 34.0 + i % 2 * 9, a, i.isEven ? _green : _lime);
        }
        p.pot(x, 50, 24, 20, [base, _blue, _gold, _pink][i]);
      }
      p.box(4, 70, w - 8, 9, _wood, 3);
      p.bend(118, 60, 134, 72, 128, 98, _pine, 2.5);
      p.leaf(128, 98, 13, 2.4, _lime);
      p.leaf(131, 84, 13, 1.6, _green);
    case 'mirror':
      p.oval(m, 50, m - 2, 48, _wood);
      p.oval(m, 50, m - 8, 42, const Color(0xffd6ecf0));
      p.line(m - 14, 58, m + 10, 24, const Color(0x99ffffff), 6);
      p.line(m - 4, 70, m + 16, 42, const Color(0x99ffffff), 3);
      for (final a in [-.9, -.4, .1, .6]) {
        p.leaf(m, 97, 15, a - .1, _lime);
      }
      p.dot(m, 95, 5, _pink);
    case 'photos':
      p.bend(4, 10, m, 40, w - 4, 10, _deep, 2.5);
      for (final (i, (x, y, a)) in const [
        (34.0, 22.0, -.08),
        (82.0, 28.0, .05),
        (132.0, 29.0, -.04),
        (184.0, 26.0, .08),
      ].indexed) {
        canvas.save();
        canvas.translate(x + 14, y);
        canvas.rotate(a);
        p.box(-20, 0, 40, 52, Colors.white, 2);
        p.box(-16, 5, 32, 32, [_blue, soft, _gold, _lila][i], 1);
        if (i.isEven) {
          p.paw(0, 21, 20, _cream);
        } else {
          p.heart(0, 21, 9, _red);
        }
        p.box(-3, -6, 6, 13, _pale, 2);
        canvas.restore();
      }
    case 'heartframe':
      p.heart(m, 50, 47, _wood);
      p.heart(m, 49, 38, _cream);
      p.paw(m - 14, 46, 24, base);
      p.paw(m + 15, 50, 21, _pink);
    case 'moon':
      p.glow(m, 50, 50, _gold, light * .7);
      canvas.drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addOval(Rect.fromCircle(center: Offset(m, 50), radius: 42)),
          Path()
            ..addOval(Rect.fromCircle(center: Offset(m + 20, 40), radius: 34)),
        ),
        p.ink(_gold),
      );
      p.star(m + 22, 34, 11, _cream);
      p.star(m + 34, 62, 6, _cream);
    case 'rainbow':
      for (final (i, k) in [_red, _gold, _green, _blue, _lila].indexed) {
        canvas.drawArc(
          Rect.fromCircle(center: Offset(m, 88), radius: 72 - i * 10.0),
          math.pi,
          math.pi,
          false,
          p.ink(Color.lerp(k, Colors.white, .2)!, 10),
        );
      }
      for (final x in [22.0, w - 22]) {
        p.dot(x - 11, 84, 11, Colors.white);
        p.dot(x + 11, 84, 11, Colors.white);
        p.dot(x, 78, 14, Colors.white);
      }
    case 'macrame':
      p.box(2, 8, w - 4, 6, _wood, 3);
      p.bend(16, 8, m, -10, w - 16, 8, _pale, 2);
      for (var i = 0; i < 13; i++) {
        final x = 10 + i * (w - 20) / 12, d = (6 - (i - 6).abs()) * 6.0;
        p.line(x, 14, x, 56 + d, _cream, 4);
        p.dot(x, 58 + d, 3, soft);
      }
      for (var y = 26.0; y < 50; y += 11) {
        p.poly([m, y - 7, m + 20, y + 4, m, y + 15, m - 20, y + 4], base, 2.4);
      }
    case 'catcher':
      p.line(m, 0, m, 8, _deep, 2);
      p.oval(m, 32, 26, 26, base, 5);
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4, b = a + math.pi * .75;
        p.line(
          m + math.cos(a) * 25,
          32 + math.sin(a) * 25,
          m + math.cos(b) * 25,
          32 + math.sin(b) * 25,
          _cream,
          1.3,
        );
      }
      p.dot(m, 32, 5, _blue);
      for (final (x, y, k) in [
        (m - 18, 80.0, _pink),
        (m, 94.0, _cream),
        (m + 18, 80.0, _blue),
      ]) {
        p.line(x, 54, x, y - 18, _deep, 1.4);
        p.leaf(x, y, 24, 0, k);
      }
    case 'fishposter':
      p.box(1, 0, w - 2, 100, _wood, 3);
      p.box(6, 5, w - 12, 90, const Color(0xffbfe0e2), 1);
      p.poly([m + 12, 45, m + 27, 32, m + 27, 58], _red);
      p.oval(m - 3, 45, 21, 14, _red);
      p.oval(m - 6, 49, 12, 7, _pink);
      p.dot(m - 14, 41, 2.6, _dark);
      p.bend(14, 74, m, 64, w - 14, 74, _blue, 4);
      p.bend(14, 85, m, 76, w - 14, 85, _blue, 4);
    case 'map':
      p.box(1, 2, w - 2, 94, _wood, 3);
      p.box(7, 8, w - 14, 82, const Color(0xfff3e2bb), 1);
      p.oval(44, 34, 21, 14, _lime);
      p.oval(98, 58, 27, 17, _lime);
      p.oval(52, 68, 13, 9, _green);
      for (var i = 0; i < 6; i++) {
        p.dot(50 + i * 9.0, 40 + math.sin(i * 1.1) * 7, 2, _red);
      }
      p.line(104, 40, 114, 50, _red, 4);
      p.line(114, 40, 104, 50, _red, 4);
    case 'butterflies':
      for (final (x, y, s, k) in [
        (32.0, 66.0, 1.0, base),
        (78.0, 34.0, 1.25, _blue),
        (114.0, 72.0, .85, _pink),
      ]) {
        for (final d in [-1, 1]) {
          p.oval(x + d * 11 * s, y - 6 * s, 10 * s, 12 * s, k);
          p.oval(x + d * 9 * s, y + 10 * s, 7 * s, 8 * s, k);
          p.dot(x + d * 11 * s, y - 7 * s, 3.5 * s, _cream);
        }
        p.box(x - 1.8 * s, y - 12 * s, 3.6 * s, 26 * s, _dark, 2);
      }
    case 'monstera':
      for (final (x, y, a, r) in [
        (18.0, 40.0, -.8, 20.0),
        (34.0, 18.0, -.3, 22.0),
        (60.0, 16.0, .3, 21.0),
        (70.0, 42.0, .9, 19.0),
        (45.0, 42.0, 0.0, 19.0),
      ]) {
        p.bend(m, 74, m, 54, x, y, _pine, 3);
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(a);
        p.heart(0, 0, r * .8, r > 20 ? _green : _lime);
        for (final s in [-1, 1]) {
          p.line(s * r * .95, -r * .1, s * r * .35, r * .12, _pine, 1.6);
          p.line(s * r * .75, r * .32, s * r * .25, r * .4, _pine, 1.6);
        }
        canvas.restore();
      }
      p.pot(m, 72, 38, 26, base);
    case 'cactus':
      p.box(m - 12, 12, 24, 60, _green, 12);
      p.box(m - 30, 34, 11, 24, _green, 5);
      p.box(m - 30, 48, 22, 10, _green, 5);
      p.box(m + 19, 26, 11, 24, _green, 5);
      p.box(m + 8, 40, 22, 10, _green, 5);
      for (var y = 20.0; y < 66; y += 9) {
        p.line(m - 4, y, m - 7, y - 3, _cream, 1.3);
        p.line(m + 5, y + 4, m + 8, y + 1, _cream, 1.3);
      }
      p.dot(m - 5, 11, 5, _pink);
      p.dot(m + 5, 11, 5, _pink);
      p.dot(m, 7, 5, _red);
      p.pot(m, 72, 40, 25, base);
      p.eyes(m, 84, 7);
      p.bend(m - 3, 87, m, 90, m + 3, 87, _dark, 1.5);
    case 'sunflower':
      p.bend(m, 82, m - 5, 55, m, 30, _pine, 4);
      p.leaf(m - 1, 64, 21, -1.1, _lime);
      p.leaf(m - 1, 56, 21, 1.1, _green);
      for (var i = 0; i < 12; i++) {
        final a = i * math.pi / 6;
        p.leaf(m + math.sin(a) * 9, 22 - math.cos(a) * 9, 14, a, _gold);
      }
      p.dot(m, 22, 11, _deep);
      p.eyes(m, 21, 4, 1.5);
      p.bend(m - 3, 25, m, 28, m + 3, 25, _cream, 1.3);
      p.pot(m, 80, 28, 18, base);
    case 'tulips':
      for (final (x, y, k) in [
        (20.0, 26.0, _pink),
        (45.0, 14.0, _red),
        (70.0, 26.0, _gold),
      ]) {
        p.bend(m, 74, m, 50, x, y + 10, _pine, 3);
        p.oval(x, y + 3, 10, 13, k);
        p.poly([
          x - 10,
          y,
          x - 7,
          y - 13,
          x,
          y - 4,
          x + 7,
          y - 13,
          x + 10,
          y,
        ], k);
      }
      p.leaf(m, 72, 34, -.5, _lime);
      p.leaf(m, 72, 34, .5, _green);
      p.box(m - 20, 64, 40, 33, const Color(0xccb9dfe6), 9);
      p.box(m - 20, 74, 40, 23, const Color(0x889ccfdb), 9);
    case 'lavender':
      for (var i = 0; i < 6; i++) {
        final x = 10 + i * 12.0, top = 8 + (i * 7) % 13;
        p.bend(m, 74, m, 50, x, top + 22, _pine, 2);
        for (var j = 0; j < 5; j++) {
          p.oval(x + (j.isEven ? -2 : 2), top + j * 6.0, 4, 4, _lila);
        }
      }
      p.pot(m, 70, 40, 27, base);
      p.box(m - 24, 78, 48, 5, _cream, 2);
    case 'bonsai':
      p.bend(m - 4, 80, m - 26, 58, m + 6, 44, _deep, 9);
      p.bend(m + 2, 52, m + 14, 44, m + 26, 40, _deep, 5);
      for (final (x, y, r) in [
        (m - 20, 40.0, 19.0),
        (m + 4, 24.0, 23.0),
        (m + 30, 36.0, 17.0),
      ]) {
        p.oval(x, y + 3, r, r * .62, _pine);
        p.oval(x - 2, y, r * .92, r * .52, _green);
        p.oval(x - 5, y - 4, r * .5, r * .22, _lime);
      }
      p.box(m - 34, 78, 68, 16, base, 5);
      p.box(m - 38, 76, 76, 6, soft, 3);
    case 'bamboo':
      for (final (x, top) in [(18.0, 10.0), (30.0, 0.0), (42.0, 16.0)]) {
        p.box(x - 3.5, top, 7, 82 - top, _lime, 3);
        for (var y = top + 15; y < 80; y += 15) {
          p.line(x - 4, y, x + 4, y, _pine, 2);
        }
        p.leaf(x + 3, top + 17, 17, .9, _green);
        p.leaf(x - 3, top + 32, 17, -1, _green);
      }
      p.pot(m, 80, 42, 18, base);
    case 'ivy':
      p.line(m, 0, m - 18, 24, _pale, 2);
      p.line(m, 0, m + 18, 24, _pale, 2);
      for (final (i, x) in [12.0, 26.0, 40.0, 54.0, 68.0].indexed) {
        final end = 66.0 + (i * 17) % 30;
        p.bend(m, 32, x, 34, x, end, _pine, 2);
        for (var y = 42.0; y < end; y += 9) {
          p.leaf(x, y, 11, i.isEven ? 1.9 : -1.9, i.isEven ? _lime : _green);
          p.leaf(x, y + 4, 11, i.isEven ? -2 : 2, _green);
        }
        p.leaf(x, end - 2, 10, math.pi, _lime);
      }
      p.pot(m, 24, 40, 24, base);
    case 'yarn':
      p.dot(52, 52, 44, base);
      for (var i = 0; i < 4; i++) {
        p.bend(
          16 + i * 6.0,
          28 - i * 4.0,
          60,
          40 + i * 8.0,
          82,
          82 - i * 9.0,
          soft,
          4,
        );
      }
      p.bend(20, 78, 50, 60, 92, 56, deep, 4);
      p.bend(66, 92, 98, 100, 122, 78, base, 5);
    case 'mouse':
      p.bend(130, 74, 176, 80, 168, 32, _pink, 6);
      p.oval(76, 66, 62, 32, const Color(0xffb7afc4));
      p.oval(52, 30, 19, 20, const Color(0xffb7afc4));
      p.oval(52, 31, 11, 12, _pink);
      p.dot(34, 58, 5, _dark);
      p.dot(14, 70, 6, _pink);
      p.line(24, 72, 6, 84, _dark, 2);
      p.line(28, 76, 14, 92, _dark, 2);
    case 'duck':
      p.oval(m, 72, 46, 25, _gold);
      p.poly([90, 62, 108, 42, 104, 74], _gold);
      p.dot(40, 34, 27, _gold);
      p.poly([18, 32, 0, 38, 18, 45], const Color(0xffff8f45));
      p.dot(34, 28, 4, _dark);
      p.oval(66, 70, 21, 12, const Color(0xffffb743));
    case 'teddy':
      for (final x in [20.0, 70.0]) {
        p.dot(x, 14, 12, _wood);
        p.dot(x, 14, 6, _pale);
        p.oval(x - (x < m ? 4 : -4), 58, 10, 15, _wood);
        p.oval(x - (x < m ? 2 : -2), 88, 15, 11, _wood);
        p.oval(x - (x < m ? 3 : -3), 89, 7, 6, _pale);
      }
      p.oval(m, 68, 26, 27, _wood);
      p.oval(m, 71, 16, 17, _pale);
      p.oval(m, 30, 31, 27, _wood);
      p.oval(m, 38, 13, 10, _pale);
      p.eyes(m, 27, 11, 2.8);
      p.oval(m, 34, 4, 3, _dark);
      p.poly([m, 56, m - 15, 49, m - 15, 63], _red);
      p.poly([m, 56, m + 15, 49, m + 15, 63], _red);
      p.dot(m, 56, 4, _gold);
    case 'robot':
      p.line(m, 12, m, 2, _dark, 2.4);
      p.dot(m, 4, 5, _red);
      p.box(12, 12, w - 24, 36, _blue, 9);
      p.box(18, 20, w - 36, 19, const Color(0xff2f4356), 7);
      p.dot(m - 11, 29, 4.5, const Color(0xff8ff0d8));
      p.dot(m + 11, 29, 4.5, const Color(0xff8ff0d8));
      p.box(2, 56, 11, 24, base, 5);
      p.box(w - 13, 56, 11, 24, base, 5);
      p.box(15, 51, w - 30, 34, _blue, 7);
      p.heart(m, 67, 8, _pink);
      p.box(20, 85, 13, 13, _dark, 4);
      p.box(w - 33, 85, 13, 13, _dark, 4);
    case 'train':
      p.box(132, 34, 66, 44, _gold, 5);
      p.box(140, 42, 20, 18, _cream, 3);
      p.box(168, 42, 20, 18, _cream, 3);
      p.box(116, 66, 20, 6, _dark, 2);
      p.box(8, 44, 66, 34, base, 12);
      p.box(68, 16, 50, 62, _red, 6);
      p.box(78, 26, 28, 21, _cream, 3);
      p.box(62, 8, 62, 10, deep, 4);
      p.box(24, 20, 16, 26, deep, 3);
      p.box(18, 14, 28, 9, _dark, 4);
      p.dot(9, 60, 8, _gold);
      for (final x in [24.0, 52.0, 92.0, 150.0, 182.0]) {
        p.dot(x, 82, 13, _dark);
        p.dot(x, 82, 5, _cream);
      }
    case 'drum':
      p.box(8, 24, w - 16, 66, _red, 10);
      for (var i = 0; i < 5; i++) {
        final x = 10 + i * 18.0;
        p.line(x, 30, x + 9, 84, _cream, 3);
        p.line(x + 18, 30, x + 9, 84, _cream, 3);
      }
      p.oval(m, 88, m - 8, 9, _gold);
      p.box(8, 76, w - 16, 9, _gold, 3);
      p.oval(m, 26, m - 4, 15, _gold);
      p.oval(m, 24, m - 9, 11, _cream);
      p.line(20, 2, 58, 22, _wood, 5);
      p.line(92, 0, 56, 26, _wood, 5);
    case 'piano':
      p.box(14, 82, 9, 17, _deep);
      p.box(w - 23, 82, 9, 17, _deep);
      p.box(8, 8, w - 16, 46, base, 7);
      p.box(3, 4, w - 6, 8, deep, 3);
      p.box(m - 20, 18, 40, 24, _cream, 2);
      for (var i = 0; i < 3; i++) {
        p.line(m - 15, 24 + i * 6.0, m + 15, 24 + i * 6.0, _dark, 1);
      }
      p.box(2, 52, w - 4, 32, deep, 5);
      p.box(8, 57, w - 16, 18, Colors.white, 2);
      for (var i = 1; i < 12; i++) {
        final x = 8 + (w - 16) * i / 12;
        p.line(x, 58, x, 74, const Color(0x55000000), 1);
        if (i % 7 != 3 && i % 7 != 0) p.box(x - 2.4, 57, 4.8, 10, _dark, 1);
      }
    case 'guitar':
      p.box(m - 4, 6, 8, 52, _deep, 2);
      p.box(m - 7, 0, 14, 11, _wood, 3);
      p.oval(m, 56, 16, 14, _wood);
      p.oval(m, 79, 21, 19, _wood);
      p.oval(m, 78, 14, 12, _pale);
      p.dot(m, 66, 6, _dark);
      p.box(m - 8, 84, 16, 4, _deep, 1);
      for (final d in [-2.0, 0.0, 2.0]) {
        p.line(m + d, 8, m + d, 85, _cream, .7);
      }
    case 'blocks':
      for (final (x, y, k) in [
        (4.0, 50.0, _blue),
        (56.0, 50.0, _gold),
        (30.0, 2.0, base),
      ]) {
        p.box(x, y, 48, 46, k, 6);
        p.box(x + 6, y + 6, 36, 34, _cream, 4);
      }
      p.paw(28, 73, 26, _blue);
      p.heart(80, 73, 10, _red);
      p.star(54, 26, 13, _gold);
    case 'floorlamp':
      p.glow(m, 20, 60, _gold, light);
      p.box(m - 1.6, 26, 3.2, 68, _deep, 1);
      p.oval(m, 95, 13, 3.4, _deep);
      p.poly([m - 11, 2, m + 11, 2, m + 20, 30, m - 20, 30], base);
      p.poly([m - 7, 2, m + 4, 2, m + 6, 30, m - 13, 30], soft);
      p.oval(m, 30, 20, 2.6, _cream);
      p.line(m + 11, 32, m + 11, 44, _deep, 1);
      p.dot(m + 11, 45, 2, _gold);
    case 'fairy':
      final wire = Path()..moveTo(2, 8);
      for (var i = 0; i < 4; i++) {
        wire.quadraticBezierTo(50 + i * 99.0, 74, 100 + i * 99.0, 10);
      }
      canvas.drawPath(wire, p.ink(_pine, 2.5));
      for (var i = 1; i < 24; i++) {
        final t = i % 6 / 6, x = 2 + i * 16.5;
        final y = 8 + 4 * t * (1 - t) * 33 + 3;
        final k = [_gold, _pink, _blue, _lime][i % 4];
        p.glow(x, y + 8, 24, k, light);
        p.oval(x, y + 9, 5, 8, Color.lerp(k, Colors.white, .25)!);
      }
    case 'neonpaw' || 'neonheart':
      final k = id == 'neonpaw'
          ? const Color(0xff6fe3d4)
          : const Color(0xffff86b6);
      p.glow(m, 50, 58, k, light);
      p.box(3, 4, w - 6, 92, const Color(0xff4b4159), 14);
      if (id == 'neonpaw') {
        p.paw(m, 52, 66, k);
        p.paw(m, 52, 54, Color.lerp(k, Colors.white, .65)!);
      } else {
        p.heart(m, 50, 31, k, 9);
        p.heart(m, 50, 31, Color.lerp(k, Colors.white, .75)!, 3.5);
      }
    case 'lava':
      p.glow(m, 48, 54, const Color(0xffff8a6b), light);
      p.poly([
        m - 8,
        6,
        m + 8,
        6,
        m + 15,
        74,
        m - 15,
        74,
      ], const Color(0xffb68be0));
      for (final (x, y, r) in [
        (-2.0, 22.0, 5.0),
        (3.0, 38.0, 7.5),
        (-4.0, 56.0, 9.0),
        (3.0, 69.0, 9.0),
      ]) {
        p.oval(m + x, y, r, r * 1.1, const Color(0xffff9f7a));
      }
      p.poly([m - 8, 0, m + 8, 0, m + 9, 9, m - 9, 9], _dark);
      p.poly([
        m - 15,
        73,
        m + 15,
        73,
        m + 9,
        84,
        m + 17,
        98,
        m - 17,
        98,
        m - 9,
        84,
      ], _dark);
    case 'mushroom':
      p.glow(m, 40, 62, const Color(0xffffb27a), light);
      p.box(m - 15, 44, 30, 52, _cream, 12);
      canvas.drawArc(
        Rect.fromLTWH(4, 6, w - 8, 92),
        math.pi,
        math.pi,
        true,
        p.ink(_red),
      );
      for (final (x, y, r) in [
        (30.0, 36.0, 7.0),
        (54.0, 22.0, 9.0),
        (76.0, 38.0, 6.0),
      ]) {
        p.dot(x, y, r, _cream);
      }
      p.eyes(m, 70, 6, 2.2);
      p.bend(m - 4, 76, m, 80, m + 4, 76, _dark, 1.8);
    case 'candles':
      for (final (x, top, k) in [
        (24.0, 48.0, _pink),
        (55.0, 30.0, _cream),
        (86.0, 56.0, _lila),
      ]) {
        p.glow(x, top - 12, 34, _gold, light);
        p.box(x - 12, top, 24, 94 - top, k, 5);
        p.line(x, top, x, top - 5, _dark, 2);
        p.leaf(x, top - 3, 20, 0, const Color(0xffff9c45));
        p.leaf(x, top - 4, 11, 0, _cream);
      }
    case 'lantern':
      p.glow(m, 56, 58, _gold, light);
      p.oval(m, 12, 11, 10, _dark, 3);
      p.poly([m - 10, 18, m + 10, 18, m + 24, 32, m - 24, 32], _dark);
      p.box(m - 20, 32, 40, 54, const Color(0xffffe3a0), 3);
      p.leaf(m, 78, 26, 0, const Color(0xffff9c45));
      p.leaf(m, 78, 14, 0, _cream);
      for (final x in [m - 20, m, m + 20]) {
        p.line(x, 32, x, 86, _dark, 3);
      }
      p.box(m - 24, 85, 48, 12, _dark, 3);
    case 'star':
      p.glow(m, 50, 52, _gold, light);
      p.star(m, 52, 45, _gold);
      p.star(m, 52, 31, const Color(0xffffe39a));
      p.eyes(m, 50, 8, 3);
      p.bend(m - 5, 58, m, 63, m + 5, 58, _dark, 2.4);
    case 'cake':
      p.oval(m, 90, m - 2, 8, _cream);
      p.box(12, 52, w - 24, 38, soft, 5);
      p.box(24, 24, w - 48, 32, _cream, 5);
      for (var i = 0; i < 7; i++) {
        p.dot(17 + i * 12.7, 55, 7, _pink);
        if (i < 5) p.dot(30 + i * 12.5, 27, 6.4, base);
      }
      p.box(m - 2.5, 6, 5, 19, _blue, 1);
      p.leaf(m, 8, 11, 0, _gold);
      p.heart(m, 74, 8, _red);
    case 'teapot':
      p.oval(m - 40, 52, 17, 20, base, 7);
      p.poly([m + 34, 66, m + 62, 24, m + 50, 24, m + 28, 48], base);
      p.oval(m, 60, 42, 35, base);
      p.oval(m, 27, 21, 7, deep);
      p.dot(m, 17, 7, deep);
      p.paw(m, 62, 34, _cream);
    case 'churu':
      p.box(6, 22, w - 12, 75, const Color(0xaacfe8ee), 13);
      for (final (i, k) in [_red, _gold, _pink, _blue, base].indexed) {
        canvas.save();
        canvas.translate(16 + i * 10.5, 92);
        canvas.rotate((i - 2) * .06);
        p.box(-5, -56 - i % 2 * 7, 10, 56, k, 2);
        p.box(-5, -56 - i % 2 * 7, 10, 7, _cream, 1);
        canvas.restore();
      }
      p.box(4, 8, w - 8, 18, base, 5);
      p.box(m - 20, 52, 40, 23, _cream, 4);
      p.paw(m, 63, 17, deep);
    case 'cookies':
      p.oval(m, 82, m - 3, 15, _cream);
      p.oval(m, 78, m - 18, 9, soft);
      for (final (x, y) in [
        (46.0, 62.0),
        (84.0, 58.0),
        (118.0, 64.0),
        (66.0, 36.0),
        (100.0, 36.0),
      ]) {
        p.oval(x, y, 23, 18, _wood);
        p.oval(x, y - 3, 21, 14, _pale);
        for (final (dx, dy) in [
          (-8.0, -5.0),
          (5.0, -8.0),
          (8.0, 3.0),
          (-3.0, 4.0),
        ]) {
          p.dot(x + dx, y + dy, 3, _deep);
        }
      }
    case 'icecream':
      p.poly([m - 6, 80, m + 6, 80, m + 6, 92, m - 6, 92], _cream);
      p.oval(m, 94, 20, 4, _cream);
      p.dot(m - 12, 40, 16, _pink);
      p.dot(m + 12, 40, 16, _cream);
      p.dot(m, 24, 16, _lime);
      p.poly([
        m - 29,
        44,
        m + 29,
        44,
        m + 12,
        82,
        m - 12,
        82,
      ], const Color(0xccbfe3ea));
      p.dot(m, 8, 6, _red);
      p.box(m + 14, 6, 6, 30, _wood, 2);
    case 'fruit':
      p.dot(56, 38, 23, _red);
      p.dot(100, 38, 23, const Color(0xffffa24a));
      p.dot(78, 24, 21, _lime);
      p.bend(118, 50, 146, 30, 128, 6, _gold, 15);
      p.line(78, 6, 82, 0, _deep, 3);
      canvas.drawArc(
        Rect.fromLTWH(14, 2, w - 28, 88),
        0,
        math.pi,
        true,
        p.ink(base),
      );
      p.box(10, 42, w - 20, 9, soft, 4);
      p.box(m - 22, 86, 44, 10, deep, 4);
    case 'letters':
      for (final (x, y, a, k) in [
        (52.0, 62.0, -.18, soft),
        (104.0, 60.0, .16, _cream),
      ]) {
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(a);
        p.box(-42, -28, 84, 58, k, 4);
        p.poly([-42, -26, 42, -26, 0, 8], _pale, 3);
        p.heart(0, 4, 10, _red);
        canvas.restore();
      }
    case 'copihue':
      p.bend(8, 10, m, -4, w - 6, 20, _pine, 3);
      for (final (x, y) in [(20.0, 14.0), (45.0, 10.0), (64.0, 20.0)]) {
        p.leaf(x, y, 18, x < m ? -2.2 : 2.1, _green);
        p.leaf(x - 5, y - 2, 13, .6, _lime);
        p.line(x, y, x, y + 14, _pine, 2);
        p.leaf(x - 6, y + 52, 40, .13, const Color(0xffc93656));
        p.leaf(x + 6, y + 52, 40, -.13, const Color(0xffc93656));
        p.leaf(x, y + 55, 43, 0, const Color(0xffe2557a));
        p.line(x, y + 50, x, y + 60, _gold, 2.4);
      }
    case 'volantin':
      p.poly([m, 2, w - 4, 38, m, 74, 4, 38], Colors.white);
      p.poly([m, 2, 4, 38, m, 38], const Color(0xff3f6fb5));
      p.poly([4, 38, m, 74, w - 4, 38], _red);
      p.star(m - 15, 27, 7, Colors.white);
      p.line(m, 2, m, 74, _pale, 1.6);
      p.bend(4, 38, m, 18, w - 4, 38, _pale, 1.6);
      p.bend(m, 74, m + 22, 84, m - 4, 99, _dark, 1.4);
      p.poly([m + 8, 84, m + 16, 78, m + 17, 90], _gold);
    case 'mate':
      p.line(m + 8, 40, m + 30, 4, const Color(0xffc3c6cc), 5);
      p.line(m + 30, 4, m + 38, 6, _gold, 5);
      p.oval(m, 64, 33, 31, _deep);
      p.oval(m, 38, 24, 9, const Color(0xffc3c6cc));
      p.oval(m, 37, 19, 6, _green);
      p.paw(m - 2, 68, 24, _pale);
    case 'empanadas':
      p.oval(m, 84, m - 3, 13, _cream);
      for (final (x, y) in [(56.0, 74.0), (128.0, 74.0), (92.0, 48.0)]) {
        canvas.drawArc(
          Rect.fromCenter(center: Offset(x, y), width: 82, height: 74),
          math.pi,
          math.pi,
          true,
          p.ink(const Color(0xffdda257)),
        );
        for (var i = 0; i < 7; i++) {
          p.dot(x - 34 + i * 11.4, y, 6, const Color(0xffc48641));
        }
        p.dot(x - 8, y - 18, 3, _deep);
        p.dot(x + 12, y - 14, 3, _deep);
      }
    case 'moai':
      p.poly([
        10,
        97,
        8,
        66,
        14,
        4,
        w - 14,
        4,
        w - 8,
        66,
        w - 10,
        97,
      ], const Color(0xff8f8a86));
      p.box(9, 22, w - 18, 10, const Color(0xff736e6b), 4);
      p.poly([
        m - 5,
        30,
        m + 5,
        30,
        m + 9,
        58,
        m - 9,
        58,
      ], const Color(0xffa9a4a0));
      p.oval(m - 13, 37, 5, 4, _dark);
      p.oval(m + 13, 37, 5, 4, _dark);
      p.box(m - 13, 65, 26, 7, const Color(0xff736e6b), 3);
      p.box(3, 30, 6, 32, const Color(0xff7f7a77), 3);
      p.box(w - 9, 30, 6, 32, const Color(0xff7f7a77), 3);
      p.heart(m + 14, 86, 5, _pink);
    case 'andes':
      p.box(1, 2, w - 2, 96, _wood, 4);
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(8, 9, w - 8, 91));
      p.box(0, 0, w, 100, const Color(0xffffd4a8), 0);
      p.dot(104, 30, 11, const Color(0xffff9d6c));
      for (final (x, y, r) in [(34.0, 30.0, 40.0), (92.0, 40.0, 36.0)]) {
        p.poly([x, y, x + r, 82, x - r, 82], const Color(0xff7f8fb3));
        p.poly([
          x,
          y,
          x + r * .3,
          y + 16,
          x,
          y + 11,
          x - r * .3,
          y + 16,
        ], Colors.white);
      }
      p.box(0, 72, w, 30, _green, 0);
      p.oval(52, 80, 30, 6, _blue);
      canvas.restore();
    case 'sopaipillas':
      p.oval(m, 82, m - 3, 15, _cream);
      for (final (x, y) in [
        (50.0, 66.0),
        (98.0, 62.0),
        (144.0, 67.0),
        (76.0, 40.0),
        (118.0, 40.0),
      ]) {
        p.oval(x, y, 29, 18, const Color(0xffd68a2e));
        p.oval(x, y - 3, 26, 14, const Color(0xfff0aa48));
        for (final d in [-10.0, 0.0, 10.0]) {
          p.dot(x + d, y - 3, 2, const Color(0xffb86f22));
        }
      }
    case 'bunting':
      p.bend(2, 8, m, 60, w - 2, 8, _deep, 3);
      for (var i = 0; i < 11; i++) {
        final t = (i + .5) / 11, x = 2 + (w - 4) * t;
        final y = 8 + 4 * t * (1 - t) * 26;
        p.poly([
          x - 16,
          y,
          x + 16,
          y,
          x,
          y + 46,
        ], [base, _gold, _blue, _pink, _lime][i % 5]);
        if (i.isEven) p.heart(x, y + 15, 6, _cream);
      }
    case 'balloons':
      for (final (x, y, k) in [
        (20.0, 34.0, _blue),
        (54.0, 32.0, _gold),
        (38.0, 20.0, _red),
      ]) {
        p.bend(x, y + 18, m, 70, m, 90, _dark, 1);
        p.oval(x, y, 16, 19, k);
        p.poly([x, y + 17, x - 3, y + 23, x + 3, y + 23], k);
        p.oval(x - 6, y - 7, 3.5, 5.5, const Color(0x99ffffff));
      }
      p.box(m - 8, 88, 16, 10, _pink, 3);
    case 'gift':
      p.box(12, 38, w - 24, 58, base, 5);
      p.box(6, 28, w - 12, 18, soft, 4);
      p.box(m - 7, 28, 14, 68, _gold, 1);
      p.oval(m - 15, 18, 15, 9, _gold, 6);
      p.oval(m + 15, 18, 15, 9, _gold, 6);
      p.dot(m, 23, 6, const Color(0xffe2a53a));
    case 'pumpkin':
      p.bend(m, 26, m + 2, 12, m + 14, 6, _pine, 8);
      const orange = Color(0xfff08b35);
      for (final (x, r) in [
        (m - 32, 24.0),
        (m + 32, 24.0),
        (m - 15, 26.0),
        (m + 15, 26.0),
      ]) {
        p.oval(x, 60, r, 36, Color.lerp(orange, _dark, r > 25 ? .02 : .1)!);
      }
      p.oval(m, 60, 18, 37, orange);
      p.poly([m - 27, 54, m - 12, 54, m - 19, 42], _dark);
      p.poly([m + 27, 54, m + 12, 54, m + 19, 42], _dark);
      p.poly([
        m - 28,
        66,
        m - 10,
        71,
        m,
        66,
        m + 10,
        71,
        m + 28,
        66,
        m + 12,
        84,
        m - 12,
        84,
      ], _dark);
    case 'snowman':
      const snow = Color(0xfff7fbff);
      p.line(12, 46, m - 14, 58, _deep, 3);
      p.line(w - 12, 46, m + 14, 58, _deep, 3);
      p.oval(m, 78, 28, 20, const Color(0xffdfeaf2));
      p.oval(m, 77, 27, 19, snow);
      p.dot(m, 53, 18, snow);
      p.dot(m, 30, 14, snow);
      p.box(m - 15, 40, 30, 7, _red, 3);
      p.box(m + 6, 42, 8, 19, _red, 3);
      p.box(m - 11, 3, 22, 15, _dark, 2);
      p.box(m - 17, 16, 34, 4, _dark, 2);
      p.eyes(m, 28, 5, 1.7);
      p.poly([m, 31, m + 14, 34, m, 35], const Color(0xffff9148));
      p.dot(m, 55, 2, _dark);
      p.dot(m, 74, 2, _dark);
    case 'socks':
      p.line(4, 6, w - 4, 6, _deep, 3);
      for (final (x, k) in [(28.0, _red), (84.0, _green), (140.0, _blue)]) {
        p.box(x - 13, 10, 30, 56, k, 7);
        p.box(x - 13, 50, 50, 28, k, 13);
        p.box(x - 16, 8, 36, 17, _cream, 7);
        p.paw(x + 3, 46, 18, _cream);
      }
    case 'egg':
      p.oval(m, 54, 36, 43, soft);
      canvas.save();
      canvas.clipPath(
        Path()..addOval(
          Rect.fromCenter(center: Offset(m, 54), width: 72, height: 86),
        ),
      );
      p.box(0, 32, w, 11, base, 0);
      p.box(0, 66, w, 11, _gold, 0);
      for (var i = 0; i < 6; i++) {
        p.dot(6 + i * 14.0, 55, 5, _blue);
      }
      canvas.restore();
    case 'lucky777':
      p.glow(m, 30, 62, _gold, light);
      p.line(w - 8, 56, w - 4, 26, const Color(0xffc3c6cc), 4);
      p.dot(w - 5, 23, 6, _red);
      p.box(6, 12, w - 20, 84, const Color(0xff8a2f5c), 10);
      p.box(12, 0, w - 32, 20, _gold, 8);
      p.star(m - 5, 10, 7, _red);
      p.box(11, 30, w - 30, 28, _gold, 5);
      for (var i = 0; i < 3; i++) {
        final x = 14 + i * 14.6;
        p.box(x, 33, 13, 22, _cream, 2);
        p.line(x + 3, 38, x + 10, 38, _red, 2.6);
        p.line(x + 10, 38, x + 5.5, 50, _red, 2.6);
      }
      p.paw(m - 5, 72, 18, _gold);
      p.box(12, 84, w - 32, 7, _dark, 3);
    case 'viprug':
      p.oval(m, 50, m - 2, 46, const Color(0xff7b1f45));
      p.oval(m, 50, m - 16, 38, _gold, 5);
      p.oval(m, 50, m - 34, 29, const Color(0xffa12f60));
      p.star(m, 50, 24, _gold);
      p.paw(m - 100, 50, 36, _gold);
      p.paw(m + 100, 50, 36, _gold);
  }
  canvas.restore();
}

/// The objects somebody placed, all in one picture. The ones on the wall go
/// first and the rest from back to front.
class HouseItemsPainter extends CustomPainter {
  final List<HouseItem> items;
  final Color? accent;
  final double night;
  const HouseItemsPainter(this.items, {this.accent, this.night = 0});

  @override
  void paint(Canvas canvas, Size size) {
    int layer(HouseItem i) => i.id == 'viprug'
        ? 1
        : i.kind.place == ItemPlace.wall
        ? 0
        : 2;
    for (var l = 0; l < 3; l++) {
      for (final i in items) {
        if (layer(i) != l) continue;
        paintHouseItem(
          canvas,
          i.rect(size),
          i.id,
          accent: accent,
          night: night,
          flip: i.flip,
        );
      }
    }
  }

  @override
  bool shouldRepaint(HouseItemsPainter old) =>
      old.items != items || old.accent != accent || old.night != night;
}

class HouseItemThumb extends CustomPainter {
  final String id;
  final Color? accent;
  const HouseItemThumb(this.id, this.accent);
  @override
  void paint(Canvas canvas, Size size) {
    final aspect = houseItemById(id)!.aspect;
    final h = (size.height * .92).clamp(0.0, size.width * .94 / aspect);
    paintHouseItem(
      canvas,
      Rect.fromCenter(
        center: size.center(Offset.zero),
        width: h * aspect,
        height: h.toDouble(),
      ),
      id,
      accent: accent,
      night: .3,
    );
  }

  @override
  bool shouldRepaint(HouseItemThumb old) =>
      old.id != id || old.accent != accent;
}
