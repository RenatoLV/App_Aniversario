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
    case PackStyle.scissors:
      if (front && t > .16 && t < .72) _scissors(canvas, pose, t);
    case PackStyle.balloon:
      if (front) _balloon(canvas, pose, t, colors);
    case PackStyle.fishing:
      if (front) _rod(canvas, pose, t);
    case PackStyle.skate:
      if (!front) _board(canvas, pose, t);
    case PackStyle.song:
      if (front) _notes(canvas, pose, t);
    case PackStyle.mirror:
      if (front) _mirror(canvas, pose, t);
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

void _scissors(Canvas canvas, PackPose pose, double t) {
  final show = part(t, .16, .22) * (1 - part(t, .66, .72));
  final open = pose.tear > 0 && pose.tear < 1
      ? .1 + .28 * math.sin(t * math.pi * 30).abs()
      : .3;
  final at = pose.onPack(pose.tear * packWidth + 10, 12);
  canvas.save();
  canvas.translate(at.dx, at.dy);
  canvas.rotate(pose.lean);
  canvas.scale(show);
  for (final side in const [-1.0, 1.0]) {
    canvas.save();
    canvas.rotate(side * open);
    final blade = Path()
      ..moveTo(-4, side * -3)
      ..lineTo(44, side * -1)
      ..quadraticBezierTo(36, side * 7, -4, side * 5)
      ..close();
    canvas.drawPath(blade, Paint()..color = const Color(0xffdfe8f2));
    canvas.drawPath(blade, _stroke(const Color(0xff5d6b80), 1.8));
    canvas.drawOval(
      Rect.fromCenter(center: Offset(-26, side * -11), width: 30, height: 20),
      _stroke(const Color(0xffa8324f), 9),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(-26, side * -11), width: 30, height: 20),
      _stroke(const Color(0xffff6b88), 5.5),
    );
    canvas.restore();
  }
  canvas.drawCircle(Offset.zero, 4, Paint()..color = const Color(0xff5d6b80));
  canvas.restore();
}

void _balloon(Canvas canvas, PackPose pose, double t, List<Color> colors) {
  final grow = smooth(part(t, .18, .46));
  if (grow <= 0 || t > .9) return;
  final away = part(t, .5, .88);
  final seal = pose.onPack(packWidth / 2, 14);
  // Inflated by the cat, then up over the seal.
  final mouth = pose.cat + const Offset(66, 82);
  final over = smooth(part(t, .36, .47));
  final at =
      Offset.lerp(
        mouth + Offset(26 * grow, -14 * grow),
        Offset(170, 44),
        over,
      )! +
      Offset(math.sin(t * 22) * 6 * over, -260 * easeIn(away));
  final r = 10 + 36 * grow;
  final knot = at + Offset(0, r * 1.12);
  if (over > 0) {
    final end = away > 0 ? knot + Offset(0, 46) : seal;
    canvas.drawPath(
      Path()
        ..moveTo(knot.dx, knot.dy)
        ..quadraticBezierTo(
          knot.dx + math.sin(t * 26) * 9,
          (knot.dy + end.dy) / 2,
          end.dx,
          end.dy,
        ),
      _stroke(const Color(0xff6b4a63), 2.2),
    );
  }
  final body = Rect.fromCenter(center: at, width: r * 1.8, height: r * 2.2);
  canvas.drawPath(
    Path()
      ..moveTo(knot.dx, knot.dy - 5)
      ..lineTo(knot.dx - 6, knot.dy + 5)
      ..lineTo(knot.dx + 6, knot.dy + 5)
      ..close(),
    Paint()..color = const Color(0xffc93f63),
  );
  canvas.drawOval(
    body,
    Paint()
      ..shader = const RadialGradient(
        center: Alignment(-.4, -.5),
        colors: [Color(0xffffc2cf), Color(0xffff6b88), Color(0xffd8405f)],
        stops: [0, .55, 1],
      ).createShader(body),
  );
  canvas.drawOval(body, _stroke(const Color(0xffa8324f), 2));
  canvas.save();
  canvas.translate(at.dx - r * .38, at.dy - r * .5);
  canvas.rotate(-.5);
  canvas.drawOval(
    Rect.fromCenter(center: Offset.zero, width: r * .3, height: r * .6),
    Paint()..color = const Color(0xb3ffffff),
  );
  canvas.restore();
}

void _rod(Canvas canvas, PackPose pose, double t) {
  final paw = pose.leftPaw;
  if (paw == null) return;
  final show = part(t, .14, .2) * (1 - part(t, .62, .7));
  final bend = part(t, .34, .5) * (t < .5 ? 1 : 0);
  final cast = math.sin(part(t, .18, .32) * math.pi);
  final tip =
      paw + Offset(-46 + 40 * cast - 12 * bend, -104 + 26 * bend) * show;
  final rod = Path()
    ..moveTo(paw.dx + 22, paw.dy + 30)
    ..quadraticBezierTo(paw.dx - 6, paw.dy - 66 * show, tip.dx, tip.dy);
  canvas.drawPath(rod, _stroke(const Color(0xff5c3a22), 6.5));
  canvas.drawPath(rod, _stroke(const Color(0xffc58a4e), 3.4));
  canvas.drawCircle(
    paw + const Offset(6, 8),
    7,
    Paint()..color = const Color(0xff8fa3b8),
  );
  canvas.drawCircle(
    paw + const Offset(6, 8),
    7,
    _stroke(const Color(0xff44536a), 2),
  );
  final seal = pose.onPack(packWidth / 2, 20);
  final go = part(t, .24, .34);
  if (go <= 0) return;
  final caught = part(t, .5, .84);
  final hook = caught > 0
      // It brings the strip along.
      ? seal +
            Offset(26 * caught, -150 * easeOut(caught) + 100 * caught * caught)
      : hopTo(tip, seal, smooth(go), 34);
  final fade = 1 - part(t, .58, .7);
  final thread = Path()
    ..moveTo(tip.dx, tip.dy)
    ..quadraticBezierTo(
      (tip.dx + hook.dx) / 2,
      (tip.dy + hook.dy) / 2 + 26 * (1 - bend) * (caught > 0 ? 0 : 1),
      hook.dx,
      hook.dy,
    );
  canvas.drawPath(
    thread,
    _stroke(const Color(0xff2b3350).withValues(alpha: .6 * fade), 3.2),
  );
  canvas.drawPath(
    thread,
    _stroke(const Color(0xfffff6dd).withValues(alpha: fade), 1.6),
  );
  // The hook is a little fish with a magnet for a mouth.
  final body = Rect.fromCenter(center: hook, width: 25, height: 15);
  final tail = Path()
    ..moveTo(hook.dx + 10, hook.dy)
    ..lineTo(hook.dx + 21, hook.dy - 8)
    ..lineTo(hook.dx + 21, hook.dy + 8)
    ..close();
  for (final paint in [
    Paint()..color = const Color(0xffffb347).withValues(alpha: fade),
    _stroke(const Color(0xff9a5a12).withValues(alpha: fade), 1.6),
  ]) {
    canvas.drawPath(tail, paint);
    canvas.drawOval(body, paint);
  }
  canvas.drawCircle(
    hook + const Offset(-6, -2),
    1.8,
    Paint()..color = const Color(0xff33220f).withValues(alpha: fade),
  );
}

void _board(Canvas canvas, PackPose pose, double t) {
  canvas.save();
  canvas.translate(pose.cat.dx + catSize / 2, pose.cat.dy + catSize * .97);
  canvas.rotate(pose.tilt * 1.3);
  // Speed lines while he crosses.
  final ride = part(t, .3, .66);
  if (ride > 0 && ride < 1) {
    final ink = _stroke(Colors.white.withValues(alpha: .75), 3);
    for (var i = 0; i < 4; i++) {
      final y = -86 + i * 24.0;
      final x = -58 - ((t * 900 + i * 37) % 40);
      canvas.drawLine(Offset(x, y), Offset(x - 26 - i * 5, y), ink);
    }
  }
  final deck = Path()
    ..moveTo(-52, -9)
    ..quadraticBezierTo(-44, 0, -32, 0)
    ..lineTo(32, 0)
    ..quadraticBezierTo(44, 0, 52, -9);
  canvas.drawPath(deck, _stroke(const Color(0xff8d2f4c), 11));
  canvas.drawPath(deck, _stroke(const Color(0xffff7a59), 7));
  for (final x in const [-26.0, 26.0]) {
    canvas.drawCircle(
      Offset(x, 11),
      7,
      Paint()..color = const Color(0xff2b3350),
    );
    canvas.save();
    canvas.translate(x, 11);
    canvas.rotate(pose.cat.dx * .14);
    canvas.drawLine(
      const Offset(-4, 0),
      const Offset(4, 0),
      _stroke(const Color(0xffffe27a), 2.6),
    );
    canvas.restore();
  }
  canvas.restore();
}

void _note(Canvas canvas, Offset at, double size, Color color, bool pair) {
  final fill = Paint()..color = color, ink = _stroke(color, size * .16);
  void head(double x) => canvas.drawOval(
    Rect.fromCenter(
      center: at + Offset(x, 0),
      width: size * .62,
      height: size * .44,
    ),
    fill,
  );
  head(0);
  final stem = Offset(size * .25, -size);
  canvas.drawLine(at + Offset(size * .25, 0), at + stem, ink);
  if (pair) {
    head(size * .8);
    canvas.drawLine(
      at + Offset(size * 1.05, 0),
      at + Offset(size * 1.05, -size * 1.14),
      ink,
    );
    canvas.drawLine(
      at + stem,
      at + Offset(size * 1.05, -size * 1.14),
      _stroke(color, size * .3),
    );
  } else {
    canvas.drawPath(
      Path()
        ..moveTo(at.dx + stem.dx, at.dy + stem.dy)
        ..quadraticBezierTo(
          at.dx + size * .7,
          at.dy - size * .8,
          at.dx + size * .56,
          at.dy - size * .3,
        ),
      ink,
    );
  }
}

void _notes(Canvas canvas, PackPose pose, double t) {
  const tones = [Color(0xffff6f9f), Color(0xff7a6bf0), Color(0xff20a8a0)];
  final from = pose.cat + const Offset(92, 66);
  final seal = pose.onPack(packWidth / 2, 18);
  for (var i = 0; i < 9; i++) {
    final k = part(t, .2 + i * .03, .32 + i * .03);
    if (k <= 0 || k >= 1) continue;
    final at =
        hopTo(from, seal + Offset((i % 3 - 1) * 40, 0), smooth(k), 34) +
        Offset(0, math.sin(k * 12 + i) * 7);
    _note(
      canvas,
      at,
      13 + 7 * k,
      tones[i % 3].withValues(alpha: math.min(1, (1 - k) * 4)),
      i.isEven,
    );
  }
  // The microphone stays in her left paw.
  final paw = pose.leftPaw;
  if (paw == null) return;
  canvas.drawLine(
    paw,
    paw + const Offset(12, -16),
    _stroke(const Color(0xff3a3350), 6),
  );
  canvas.drawCircle(
    paw + const Offset(15, -21),
    8,
    Paint()..color = const Color(0xffc9d2e3),
  );
  canvas.drawCircle(
    paw + const Offset(15, -21),
    8,
    _stroke(const Color(0xff3a3350), 1.8),
  );
}

void _mirror(Canvas canvas, PackPose pose, double t) {
  final paw = pose.leftPaw;
  if (paw == null) return;
  final show = smooth(part(t, .2, .3)) * (1 - part(t, .6, .7));
  final glass = paw + Offset(-12, -30) * show;
  final seal = pose.onPack(packWidth / 2, 18);
  final light = part(t, .3, .36) * (1 - part(t, .5, .56));
  void ray(Offset a, Offset b, double from, double to) {
    final way = b - a, side = Offset(-way.dy, way.dx) / way.distance;
    canvas.drawPath(
      Path()..addPolygon([
        a + side * from,
        b + side * to,
        b - side * to,
        a - side * from,
      ], true),
      Paint()..color = const Color(0xffffeea0).withValues(alpha: .62 * light),
    );
  }

  if (light > 0) {
    ray(const Offset(340, 40), glass, 20, 9);
    ray(glass, seal, 9, 26 + 8 * math.sin(t * 60));
    _star(canvas, seal, 16 * light, const Color(0xfffff8d6));
  }
  canvas.drawLine(paw, glass, _stroke(const Color(0xff9a6a1c), 7));
  canvas.drawLine(paw, glass, _stroke(const Color(0xffffd36b), 4));
  final rim = Rect.fromCenter(
    center: glass,
    width: 42 * show,
    height: 48 * show,
  );
  canvas.drawOval(
    rim,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xffffffff), Color(0xff9fdcf2), Color(0xffd8f3ff)],
      ).createShader(rim),
  );
  canvas.drawOval(rim, _stroke(const Color(0xff9a6a1c), 6));
  canvas.drawOval(rim, _stroke(const Color(0xffffd36b), 3.4));
}
