import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../lucky_palace_theme.dart';
import 'lucky_symbol_art.dart';

/// Vector prize wheel. Slice zero rests under the pointer at angle zero.
class LuckyWheelPainter extends CustomPainter {
  const LuckyWheelPainter({
    required this.values,
    required this.angle,
    this.lights = 0,
    this.winner,
    this.glow = 0,
    this.turning = false,
  });
  final List<int> values;
  final double angle, glow;
  final bool turning;
  final int lights;
  final int? winner;

  static const _colors = [
    Color(0xff86254f),
    Color(0xff2e5b6b),
    Color(0xff6b3a78),
    Color(0xff9a4a34),
  ];

  /// Rotation that leaves [segment] centered under the pointer.
  static double restAngle(int segment, int count, {int turns = 0}) =>
      turns * 2 * math.pi + (count - segment) % count * 2 * math.pi / count;

  @override
  void paint(Canvas c, Size size) {
    final center = Offset(size.width / 2, size.height / 2 + 6);
    final radius = size.shortestSide / 2 - 8;
    final slice = 2 * math.pi / values.length;
    final outer = Rect.fromCircle(center: center, radius: radius);
    c.drawCircle(
      center + const Offset(0, 5),
      radius,
      LuckyDrawing.fill(const Color(0x88100818)),
    );
    c.drawCircle(
      center,
      radius,
      Paint()..shader = LuckyPalette.goldGradient.createShader(outer),
    );
    final face = Rect.fromCircle(center: center, radius: radius * .87);
    for (var i = 0; i < values.length; i++) {
      final middle = -math.pi / 2 + angle + i * slice;
      final start = middle - slice / 2;
      c.drawArc(
        face,
        start,
        slice,
        true,
        LuckyDrawing.fill(_colors[i % _colors.length]),
      );
      if (winner == i) {
        c.drawArc(
          face,
          start,
          slice,
          true,
          LuckyDrawing.fill(
            LuckyPalette.goldLight.withValues(alpha: .15 + .35 * glow),
          ),
        );
      }
      LuckyDrawing.line(
        c,
        center,
        center + Offset(math.cos(start), math.sin(start)) * face.width / 2,
        LuckyPalette.gold,
        1.5,
      );
      c.save();
      c.translate(
        center.dx + math.cos(middle) * radius * .62,
        center.dy + math.sin(middle) * radius * .62,
      );
      c.rotate(middle + math.pi / 2);
      LuckyDrawing.text(
        c,
        '${values[i]}',
        Offset.zero,
        radius * (values[i] >= 100 ? .19 : .17),
        color: values[i] >= 250 ? LuckyPalette.goldLight : LuckyPalette.cream,
        outline: LuckyPalette.ink,
        width: 3,
      );
      c.restore();
    }
    for (var i = 0; i < 16; i++) {
      final a = i * math.pi / 8;
      final point = center + Offset(math.cos(a), math.sin(a)) * radius * .935;
      final lit = (i + lights) % 2 == 0;
      c.drawCircle(
        point,
        radius * .032,
        LuckyDrawing.fill(
          lit ? const Color(0xfffffff0) : const Color(0xff965c4c),
        ),
      );
    }
    c.drawCircle(center, radius * .2, LuckyDrawing.fill(LuckyPalette.goldDark));
    c.drawCircle(center, radius * .17, LuckyDrawing.fill(LuckyPalette.gold));
    LuckyDrawing.paw(c, center, radius * .0052, const Color(0xff592b30));
    // Every slice border pushes the tip along with the wheel, and it springs
    // back. At rest it hangs straight.
    final border = ((angle + slice / 2) % slice) / slice;
    final flick = turning ? -(1 - border) * .3 : 0.0;
    c.save();
    c.translate(center.dx, center.dy - radius - 6);
    c.rotate(flick);
    final pointer = Path()
      ..moveTo(-11, -2)
      ..quadraticBezierTo(0, -10, 11, -2)
      ..lineTo(0, 24)
      ..close();
    LuckyDrawing.shape(c, pointer, LuckyPalette.pink, width: 2.5);
    c.restore();
  }

  @override
  bool shouldRepaint(LuckyWheelPainter old) =>
      old.angle != angle ||
      old.lights != lights ||
      old.winner != winner ||
      old.glow != glow ||
      old.turning != turning;
}
