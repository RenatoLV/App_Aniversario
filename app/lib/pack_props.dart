import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'pack_styles.dart';

/// What the cat uses to open the wrapper: yarn, rope, wand, bow, parasol...
/// [front] tells the layer over the cat from the one behind it.
void paintPackProp(
  Canvas canvas,
  PackStyle style,
  PackPose pose,
  double t,
  List<Color> colors, {
  required bool front,
}) {
  switch (style) {
    case PackStyle.headbutt:
      if (!front) return;
      for (final (at, power) in const [(.355, .6), (.5, 1.0)]) {
        final k = part(t, at, at + .1);
        if (k <= 0 || k >= 1) continue;
        final from = pose.onPack(2, 150);
        final ink = _stroke(const Color(0xffffe08a), 4 * (1 - k) + 1);
        for (var i = 0; i < 7; i++) {
          final a = math.pi * .5 + (i + .5) * math.pi / 7;
          final way = Offset(math.cos(a), math.sin(a));
          final r = (14 + 40 * easeOut(k)) * power;
          canvas.drawLine(from + way * r, from + way * (r + 14 * power), ink);
        }
      }
    case PackStyle.yarn:
      if (front) _yarn(canvas, t);
    case PackStyle.rope:
      if (!front || t < .2 || t > .7) return;
      final paw = pose.leftPaw ?? pose.cat + const Offset(24, 74);
      final reach = smooth(part(t, .2, .28));
      final end = Offset.lerp(paw, pose.onStrip(6), reach)!;
      final slack = 34 * (1 - part(t, .28, .32));
      final path = Path()
        ..moveTo(end.dx, end.dy)
        ..quadraticBezierTo(
          (end.dx + paw.dx) / 2,
          (end.dy + paw.dy) / 2 + slack,
          paw.dx,
          paw.dy,
        )
        ..quadraticBezierTo(paw.dx + 24, paw.dy + 4, paw.dx + 34, paw.dy + 40);
      canvas.drawPath(path, _stroke(const Color(0xff7d5232), 7));
      canvas.drawPath(path, _stroke(const Color(0xffd9a86a), 4));
      canvas.drawCircle(end, 6, Paint()..color = const Color(0xffd9a86a));
      canvas.drawCircle(end, 6, _stroke(const Color(0xff7d5232), 1.6));
    case PackStyle.dig:
      if (!front || t < .24 || t > .7) return;
      final at = pose.onPack(pose.tear * packWidth, 14);
      for (var i = 0; i < 10; i++) {
        final k = (t * 9 + i * .1) % 1;
        final side = i.isEven ? 1.0 : -1.0;
        canvas.drawCircle(
          at +
              Offset(
                side * (12 + 46 * k + i * 2),
                -52 * math.sin(k * math.pi) + 34 * k,
              ),
          3.4 * (1 - k * .6),
          Paint()
            ..color = (i % 3 == 0 ? const Color(0xffffe8a8) : colors[i % 2])
                .withValues(alpha: 1 - k),
        );
      }
    case PackStyle.sneeze:
      if (!front) return;
      final k = part(t, .465, .66);
      if (k <= 0 || k >= 1) return;
      final nose = pose.cat + const Offset(62, 76);
      for (var i = 0; i < 9; i++) {
        final a = math.pi * (.12 + i * .095);
        final go = (22 + (i * 29) % 34) * easeOut(k);
        canvas.drawCircle(
          nose + Offset(math.cos(a) * go * 1.6, math.sin(a) * go),
          (7 + (i * 13) % 9) * (1 - k * .4),
          Paint()..color = Colors.white.withValues(alpha: .8 * (1 - k)),
        );
      }
    case PackStyle.wand:
      if (front) _wand(canvas, pose, t);
    case PackStyle.kiss:
      if (!front) return;
      final k = part(t, .34, .5);
      if (k > 0 && k < 1) {
        final at = hopTo(
          const Offset(246, 300),
          pose.onPack(packWidth / 2, 18),
          smooth(k),
          30,
        );
        _heart(
          canvas,
          at + Offset(math.sin(k * math.pi * 4) * 6, 0),
          14 + 16 * k,
          const Color(0xffff6f9f),
        );
      }
      _hearts(canvas, pose.onPack(packWidth / 2, 18), part(t, .5, .8));
    case PackStyle.ribbon:
      if (!front || t < .2 || t > .78) return;
      final paw = pose.rightPaw ?? pose.cat + const Offset(100, 40);
      final fade = 1 - part(t, .68, .78);
      final end = Offset.lerp(
        paw,
        pose.onStrip(6),
        smooth(part(t, .2, .3)) * (1 - part(t, .66, .72)),
      )!;
      final path = Path()..moveTo(end.dx, end.dy);
      final way = paw - end;
      final side = way.distance < 1
          ? Offset.zero
          : Offset(-way.dy, way.dx) / way.distance;
      for (var i = 1; i <= 24; i++) {
        final k = i / 24;
        final p =
            end +
            way * k +
            side *
                math.sin(k * math.pi * 4 - t * 60) *
                10 *
                math.sin(k * math.pi);
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(
        path,
        _stroke(const Color(0xffc93d7c).withValues(alpha: fade), 7),
      );
      canvas.drawPath(
        path,
        _stroke(const Color(0xffff9cc6).withValues(alpha: fade), 4),
      );
    case PackStyle.bow:
      if (front) _bow(canvas, pose, t);
    case PackStyle.parasol:
      if (front == (t >= .41)) _parasol(canvas, pose, t);
    default:
  }
}

Paint _stroke(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..strokeWidth = width;

void _yarn(Canvas canvas, double t) {
  final fade = 1 - part(t, .74, .84);
  if (fade <= 0) return;
  final at = yarnAt(t);
  const line = Color(0xffc53f62), wool = Color(0xfff0688c);
  // The thread remembers the last stretch of the flight.
  final thread = Path()..moveTo(at.dx, at.dy);
  for (var i = 1; i <= 12; i++) {
    final p = yarnAt(math.max(0, t - i * .012));
    thread.lineTo(p.dx, p.dy + math.sin(i * 1.3 + t * 30) * i * .5);
  }
  canvas.drawPath(thread, _stroke(wool.withValues(alpha: .8 * fade), 2.4));
  canvas.save();
  canvas.translate(at.dx, at.dy);
  canvas.rotate(t * 26);
  canvas.drawCircle(
    Offset.zero,
    17,
    Paint()..color = wool.withValues(alpha: fade),
  );
  final ink = _stroke(line.withValues(alpha: fade), 1.8);
  canvas.drawCircle(Offset.zero, 17, ink);
  for (final k in const [-9.0, -3.0, 3.0, 9.0]) {
    canvas.drawArc(
      Rect.fromCenter(center: Offset(k, 0), width: 16, height: 30),
      -1.2,
      2.4,
      false,
      ink,
    );
  }
  canvas.restore();
}

void _star(Canvas canvas, Offset at, double r, Color color) {
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final a = -math.pi / 2 + i * math.pi / 5;
    final p = at + Offset(math.cos(a), math.sin(a)) * (i.isEven ? r : r * .45);
    i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
  }
  canvas.drawPath(path..close(), Paint()..color = color);
}

void _wand(Canvas canvas, PackPose pose, double t) {
  final paw = pose.rightPaw;
  const gold = Color(0xffffe27a);
  final seal = pose.onPack(packWidth / 2, 18);
  if (paw != null) {
    final show = smooth(part(t, .14, .2)) * (1 - part(t, .66, .72));
    final tip = paw + Offset(30, -42) * show;
    canvas.drawLine(paw, tip, _stroke(const Color(0xff6b4aa8), 5));
    canvas.drawLine(paw, tip, _stroke(const Color(0xffb795f0), 2.4));
    _star(canvas, tip, 13 * show, const Color(0xffe0a020));
    _star(canvas, tip, 10 * show, gold);
    // The star writes its circles in the air.
    if (t < .5) {
      for (var i = 0; i < 9; i++) {
        final k = (t * 7 + i / 9) % 1;
        final a = i * 2.4 + t * 9;
        _star(
          canvas,
          tip + Offset(math.cos(a), math.sin(a)) * (10 + 26 * k),
          4.5 * (1 - k) * show,
          i.isEven ? gold : const Color(0xffb7f5ff),
        );
      }
    }
    final go = part(t, .42, .5);
    if (go > 0 && go < 1) {
      for (var i = 0; i < 8; i++) {
        final k = (go - i * .05).clamp(0.0, 1.0);
        _star(
          canvas,
          hopTo(tip, seal, k, 24),
          11 - i * 1.1,
          Color.lerp(gold, const Color(0xffff9ce0), i / 8)!,
        );
      }
    }
  }
  // A ring of light holds the wrapper in the air.
  final lift = math.sin(part(t, .22, .7) * math.pi);
  if (lift > 0) {
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(170 + pose.shift.dx, 356),
        width: 190 * lift,
        height: 20 * lift,
      ),
      _stroke(const Color(0xffb7a0ff).withValues(alpha: .8 * lift), 3),
    );
  }
}

void _heart(Canvas canvas, Offset at, double size, Color color) {
  final r = size / 2;
  final path = Path()
    ..moveTo(at.dx, at.dy + r)
    ..cubicTo(
      at.dx - r * 1.9,
      at.dy - r * .2,
      at.dx - r * .9,
      at.dy - r * 1.5,
      at.dx,
      at.dy - r * .45,
    )
    ..cubicTo(
      at.dx + r * .9,
      at.dy - r * 1.5,
      at.dx + r * 1.9,
      at.dy - r * .2,
      at.dx,
      at.dy + r,
    );
  canvas.drawPath(path, Paint()..color = color);
  canvas.drawPath(
    path,
    _stroke(Colors.white.withValues(alpha: color.a), size * .08),
  );
}

void _hearts(Canvas canvas, Offset from, double k) {
  if (k <= 0 || k >= 1) return;
  for (var i = 0; i < 9; i++) {
    final a = -math.pi * (.08 + i * .105);
    final go = (60 + (i * 37) % 50) * easeOut(k);
    _heart(
      canvas,
      from + Offset(math.cos(a) * go, math.sin(a) * go + 40 * k * k),
      (9 + (i * 7) % 9) * (1 - k * .4),
      (i.isEven ? const Color(0xffff6f9f) : const Color(0xffffb1cb)).withValues(
        alpha: 1 - k,
      ),
    );
  }
}

void _bow(Canvas canvas, PackPose pose, double t) {
  const pink = Color(0xffff7fae), dark = Color(0xffc63f78);
  final loose = smooth(part(t, .42, .52));
  final fade = part(t, 0, .07) * (1 - part(t, .62, .78));
  if (fade <= 0) return;
  Color c(Color color) => color.withValues(alpha: fade);
  final knot =
      pose.onPack(packWidth / 2, 30) +
      Offset(0, 110 * easeIn(part(t, .5, .78)));
  canvas.drawPath(
    Path()
      ..moveTo(pose.onPack(0, 30).dx, pose.onPack(0, 30).dy)
      ..lineTo(pose.onPack(packWidth, 30).dx, pose.onPack(packWidth, 30).dy),
    _stroke(c(dark).withValues(alpha: fade * (1 - loose)), 11),
  );
  // The end in her paw: the more she pulls, the smaller the loops.
  final paw = pose.rightPaw;
  if (paw != null && t > .2 && t < .56) {
    final path = Path()
      ..moveTo(knot.dx, knot.dy)
      ..quadraticBezierTo(
        (knot.dx + paw.dx) / 2,
        (knot.dy + paw.dy) / 2 + 12 * (1 - part(t, .26, .34)),
        paw.dx,
        paw.dy,
      );
    canvas.drawPath(path, _stroke(c(dark), 10));
    canvas.drawPath(path, _stroke(c(pink), 7));
  }
  for (final side in const [-1.0, 1.0]) {
    final wide = 46 * (1 - loose * .85), tall = 30 * (1 - loose * .5);
    final loop = Path()
      ..moveTo(knot.dx, knot.dy)
      ..cubicTo(
        knot.dx + side * wide * .5,
        knot.dy - tall * 1.4,
        knot.dx + side * wide * 1.4,
        knot.dy - tall * .7,
        knot.dx + side * wide,
        knot.dy + tall * .2,
      )
      ..cubicTo(
        knot.dx + side * wide * .8,
        knot.dy + tall * .7,
        knot.dx + side * wide * .3,
        knot.dy + tall * .3,
        knot.dx,
        knot.dy,
      );
    canvas.drawPath(loop, Paint()..color = c(pink));
    canvas.drawPath(loop, _stroke(c(dark), 2.4));
    final tail = Path()
      ..moveTo(knot.dx, knot.dy)
      ..quadraticBezierTo(
        knot.dx + side * (18 + 30 * loose),
        knot.dy + 22,
        knot.dx + side * (22 + 22 * loose),
        knot.dy + 46 + 16 * loose,
      );
    canvas.drawPath(tail, _stroke(c(dark), 11));
    canvas.drawPath(tail, _stroke(c(pink), 7.5));
  }
  if (loose < 1) {
    canvas.drawCircle(knot, 10 * (1 - loose * .4), Paint()..color = c(pink));
    canvas.drawCircle(knot, 10 * (1 - loose * .4), _stroke(c(dark), 2.4));
  }
}

void _parasol(Canvas canvas, PackPose pose, double t) {
  final away = part(t, .5, .74);
  if (away >= 1) return;
  final hand = pose.cat + const Offset(94, 60);
  final fly = part(t, .41, .5);
  final seal = pose.onPack(packWidth / 2 - 20, 40);
  canvas.save();
  if (fly <= 0) {
    canvas.translate(hand.dx, hand.dy);
    canvas.rotate(pose.tilt);
  } else {
    // It spins like a boomerang, hits the seal and leaves.
    final at = away > 0
        ? seal + Offset(150 * away, -150 * away)
        : hopTo(hand, seal, fly, 30);
    canvas.translate(at.dx, at.dy);
    canvas.rotate(fly * math.pi * 2 + away * 5);
    canvas.scale(1 - .25 * fly);
  }
  Color c(Color color) => color.withValues(alpha: 1 - away);
  canvas.drawLine(
    const Offset(0, 12),
    const Offset(-12, -96),
    _stroke(c(const Color(0xff8a5a3c)), 4),
  );
  canvas.translate(-12, -96);
  const wide = 82.0, tall = 50.0;
  final dome = Path()
    ..moveTo(-wide, 14)
    ..cubicTo(-wide * .8, -tall, wide * .8, -tall, wide, 14);
  for (var i = 3; i >= 0; i--) {
    final x = -wide + wide * 2 * i / 4;
    dome.quadraticBezierTo(x + wide / 4, 2, x, 14);
  }
  canvas.drawPath(dome, Paint()..color = c(const Color(0xffffa6c9)));
  canvas.save();
  canvas.clipPath(dome);
  for (final x in const [-1.0, 1.0]) {
    canvas.drawPath(
      Path()
        ..moveTo(0, -tall)
        ..quadraticBezierTo(x * wide * .34, -tall * .4, x * wide * .5, 20)
        ..lineTo(x * wide, 20)
        ..quadraticBezierTo(x * wide * .8, -tall * .5, 0, -tall),
      Paint()..color = c(const Color(0xfffff0f6)),
    );
  }
  canvas.restore();
  canvas.drawPath(dome, _stroke(c(const Color(0xffc9517f)), 2.4));
  canvas.drawCircle(
    const Offset(0, -26),
    5,
    Paint()..color = c(const Color(0xffffe27a)),
  );
  canvas.restore();
}
