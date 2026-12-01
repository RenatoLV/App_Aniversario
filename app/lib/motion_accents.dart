import 'dart:math' as math;

import 'package:flutter/material.dart';

enum MotionMotif { glint, paw, ribbon, leaf, bubble, ring }

/// A decorative layer driven by a scene's existing animation.
class MotionAccent extends StatelessWidget {
  const MotionAccent({
    super.key,
    required this.progress,
    required this.motif,
    required this.color,
    this.origin = Alignment.center,
    this.variant = 0,
  });

  final double progress;
  final MotionMotif motif;
  final Color color;
  final Alignment origin;
  final int variant;

  @override
  Widget build(BuildContext context) {
    if (progress <= 0 ||
        progress >= 1 ||
        MediaQuery.disableAnimationsOf(context)) {
      return const SizedBox.shrink();
    }
    return ExcludeSemantics(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _MotionAccentPainter(
              progress,
              motif,
              color,
              origin,
              variant,
            ),
          ),
        ),
      ),
    );
  }
}

/// Plays once per event on surfaces that don't already have a controller.
class MotionPulse extends StatelessWidget {
  const MotionPulse({
    super.key,
    required this.event,
    required this.motif,
    required this.color,
    this.origin = Alignment.center,
    this.variant = 0,
  });

  final Object event;
  final MotionMotif motif;
  final Color color;
  final Alignment origin;
  final int variant;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      key: ValueKey(event),
      tween: Tween(begin: reduced ? 1 : 0, end: 1),
      duration: reduced ? Duration.zero : const Duration(milliseconds: 480),
      builder: (context, progress, _) => MotionAccent(
        progress: progress,
        motif: motif,
        color: color,
        origin: origin,
        variant: variant,
      ),
    );
  }
}

class _MotionAccentPainter extends CustomPainter {
  const _MotionAccentPainter(
    this.progress,
    this.motif,
    this.color,
    this.origin,
    this.variant,
  );

  final double progress;
  final MotionMotif motif;
  final Color color;
  final Alignment origin;
  final int variant;

  @override
  void paint(Canvas canvas, Size size) {
    final spread = math.min(42.0, size.shortestSide * .52);
    if (spread < 2) return;
    final center = origin.alongSize(size);
    final ink = Paint()..strokeCap = StrokeCap.round;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (var i = 0; i < 5; i++) {
      final age = ((progress - .09 - i * .044) / .70).clamp(0.0, 1.0);
      if (age == 0 || age == 1) continue;
      final glide = Curves.easeOutCubic.transform(age);
      final angle = (i - 2) * .66 + variant % 5 * .31 - math.pi / 2;
      final radial = Offset(math.cos(angle), math.sin(angle));
      final travel =
          radial * (spread * (.22 + .72 * glide)) - Offset(0, glide * 4);
      final point = center + travel;
      final radius = (i.isEven ? 4.6 : 3.1) * (.72 + glide * .32);
      ink
        ..color = color.withValues(
          alpha: color.a * math.sin(age * math.pi) * .78,
        )
        ..style = PaintingStyle.fill
        ..strokeWidth = 1.25;
      canvas.save();
      canvas.translate(point.dx, point.dy);
      canvas.rotate(angle + (variant.isEven ? glide : -glide) * .5);
      _glyph(canvas, ink, radius);
      canvas.restore();
    }
    canvas.restore();
  }

  void _glyph(Canvas canvas, Paint ink, double r) {
    switch (motif) {
      case MotionMotif.glint:
        canvas.drawPath(
          Path()
            ..moveTo(0, -r)
            ..quadraticBezierTo(r * .18, -r * .16, r, 0)
            ..quadraticBezierTo(r * .18, r * .16, 0, r)
            ..quadraticBezierTo(-r * .18, r * .16, -r, 0)
            ..quadraticBezierTo(-r * .18, -r * .16, 0, -r)
            ..close(),
          ink,
        );
      case MotionMotif.paw:
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(0, r * .26),
            width: r * 1.1,
            height: r * .9,
          ),
          ink,
        );
        for (var toe = 0; toe < 4; toe++) {
          final x = (toe - 1.5) * r * .46;
          canvas.drawCircle(Offset(x, -r * .52 + x.abs() * .25), r * .22, ink);
        }
      case MotionMotif.ribbon:
        ink.style = PaintingStyle.stroke;
        canvas.drawPath(
          Path()
            ..moveTo(-r, r)
            ..cubicTo(-r, -r, r, r, r, -r),
          ink,
        );
      case MotionMotif.leaf:
        canvas.drawPath(
          Path()
            ..moveTo(-r, r * .7)
            ..quadraticBezierTo(-r * .6, -r, r, -r * .7)
            ..quadraticBezierTo(r * .65, r, -r, r * .7)
            ..close(),
          ink,
        );
      case MotionMotif.bubble:
        ink.style = PaintingStyle.stroke;
        canvas.drawCircle(Offset.zero, r, ink);
        ink.style = PaintingStyle.fill;
        canvas.drawCircle(Offset(-r * .35, -r * .32), r * .2, ink);
      case MotionMotif.ring:
        ink.style = PaintingStyle.stroke;
        canvas.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: r),
          -.3,
          math.pi * 1.35,
          false,
          ink,
        );
    }
  }

  @override
  bool shouldRepaint(_MotionAccentPainter old) =>
      old.progress != progress ||
      old.motif != motif ||
      old.color != color ||
      old.origin != origin ||
      old.variant != variant;
}
