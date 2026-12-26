import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Shared pen of Miau Invaders: flat colors with a thick plum outline, like
/// Maru and Lady. Everything on screen is drawn through it so it looks like
/// one same world.
class SpaceInk {
  SpaceInk(this.canvas, {this.flash = false, this.weight = 1.8});

  static const plum = Color(0xff2b1d3f);
  static const cream = Color(0xfffff4dc);

  final Canvas canvas;

  /// Something that was just hit is painted white.
  final bool flash;
  final double weight;

  // Hundreds of strokes per frame share these two pens.
  static final _edge = Paint()
    ..color = plum
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round;
  static final _fill = Paint();

  Paint get _outline => _edge..strokeWidth = weight * 2;
  Paint _paint(Color color) => _fill..color = flash ? Colors.white : color;

  void shape(Path path, Color color, {bool outline = true}) {
    if (outline) canvas.drawPath(path, _outline);
    canvas.drawPath(path, _paint(color));
  }

  void poly(List<Offset> points, Color color, {bool outline = true}) =>
      shape(Path()..addPolygon(points, true), color, outline: outline);

  void oval(Rect rect, Color color, {bool outline = true}) {
    if (outline) canvas.drawOval(rect, _outline);
    canvas.drawOval(rect, _paint(color));
  }

  void dot(Offset at, double radius, Color color, {bool outline = true}) {
    if (outline) canvas.drawCircle(at, radius, _outline);
    canvas.drawCircle(at, radius, _paint(color));
  }

  void box(Rect rect, double radius, Color color, {bool outline = true}) {
    final round = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    if (outline) canvas.drawRRect(round, _outline);
    canvas.drawRRect(round, _paint(color));
  }

  void line(Path path, Color color, double width) => canvas.drawPath(
    path,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );

  /// Big round eyes, the family trait of the app. [mood] below 0 is angry.
  void eyes(
    Offset at,
    double gap,
    double radius, {
    double mood = 0,
    bool shut = false,
    Color iris = const Color(0xffffe28a),
    Offset look = Offset.zero,
  }) {
    for (final side in [-1.0, 1.0]) {
      final c = at + Offset(side * gap, 0);
      if (shut) {
        line(
          Path()
            ..moveTo(c.dx - radius, c.dy)
            ..quadraticBezierTo(c.dx, c.dy + radius, c.dx + radius, c.dy),
          plum,
          1.6,
        );
        continue;
      }
      dot(c, radius + .8, plum, outline: false);
      dot(c, radius, Colors.white, outline: false);
      dot(c + look, radius * .72, iris, outline: false);
      dot(c + look, radius * .46, plum, outline: false);
      dot(
        c + look + Offset(-radius * .25, -radius * .3),
        radius * .22,
        Colors.white,
        outline: false,
      );
      if (mood < 0) {
        line(
          Path()
            ..moveTo(c.dx + side * radius * 1.25, c.dy - radius * 1.35)
            ..lineTo(c.dx - side * radius * .95, c.dy - radius * .55),
          plum,
          radius * .6,
        );
      }
    }
  }

  void paw(Offset at, double size, Color color, {double angle = 0}) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(angle)
      ..scale(size);
    final paint = Paint()..color = color;
    canvas.drawOval(const Rect.fromLTWH(-.55, -.1, 1.1, .85), paint);
    for (final (x, y) in const [
      (-.72, -.22),
      (-.27, -.62),
      (.27, -.62),
      (.72, -.22),
    ]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: .4, height: .54),
        paint,
      );
    }
    canvas.restore();
  }

  static Path star(Offset at, double radius, {double angle = 0, int tips = 4}) {
    final path = Path();
    for (var i = 0; i < tips * 2; i++) {
      final r = i.isEven ? radius : radius * .38;
      final a = angle - math.pi / 2 + i * math.pi / tips;
      final p = at + Offset(math.cos(a), math.sin(a)) * r;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  static Path heart(Offset at, double r) => Path()
    ..moveTo(at.dx, at.dy + r)
    ..cubicTo(
      at.dx - r * 1.7,
      at.dy - r * .2,
      at.dx - r * .8,
      at.dy - r * 1.4,
      at.dx,
      at.dy - r * .45,
    )
    ..cubicTo(
      at.dx + r * .8,
      at.dy - r * 1.4,
      at.dx + r * 1.7,
      at.dy - r * .2,
      at.dx,
      at.dy + r,
    )
    ..close();

  /// Cat ears pointing up from a head centered at [at].
  static Path ears(Offset at, double w, double h) => Path()
    ..moveTo(at.dx - w, at.dy)
    ..lineTo(at.dx - w * .92, at.dy - h)
    ..lineTo(at.dx - w * .2, at.dy - h * .35)
    ..lineTo(at.dx + w * .2, at.dy - h * .35)
    ..lineTo(at.dx + w * .92, at.dy - h)
    ..lineTo(at.dx + w, at.dy)
    ..close();

  static final _texts = <Object, (TextPainter, TextPainter)>{};

  /// The labels stay between frames, not after closing the game.
  static void forget() {
    for (final (edge, fill) in _texts.values) {
      edge.dispose();
      fill.dispose();
    }
    _texts.clear();
  }

  /// Laying out text is the most expensive thing here, so what repeats from
  /// one frame to the next is kept. Sizes and fades move in small steps.
  void text(
    String value,
    Offset center,
    double size,
    Color color, {
    double maxWidth = 330,
    double alpha = 1,
  }) {
    final step = (size * 2).round() / 2, fade = (alpha * 8).round() / 8;
    if (fade <= 0 || step <= 0) return;
    final key = (value, step, color, maxWidth, fade);
    // What was just used goes to the end; the first one is the forgotten one.
    final known = _texts.remove(key);
    if (known != null) {
      _texts[key] = known;
    } else if (_texts.length >= 96) {
      final gone = _texts.remove(_texts.keys.first)!;
      gone.$1.dispose();
      gone.$2.dispose();
    }
    TextPainter build(Paint? stroke) => TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(
          fontFamily: 'Fredoka',
          fontSize: step,
          fontWeight: FontWeight.w700,
          height: 1.1,
          color: stroke == null ? color.withValues(alpha: fade) : null,
          foreground: stroke,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);
    final (edge, fill) = _texts[key] ??= (
      build(
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = step * .28
          ..strokeJoin = StrokeJoin.round
          ..color = plum.withValues(alpha: fade),
      ),
      build(null),
    );
    final at = center - Offset(edge.width / 2, edge.height / 2);
    edge.paint(canvas, at);
    fill.paint(canvas, at);
  }
}
