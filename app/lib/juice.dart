import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Small answers to a touch or a prize, shared by the whole app. Every one
/// plays once and stands still when the phone asks for less motion.

/// Sinks a little under the finger, without taking the tap from its child.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child});
  final Widget child;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;
  void _set(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _set(true),
    onPointerUp: (_) => _set(false),
    onPointerCancel: (_) => _set(false),
    child: AnimatedScale(
      scale: _down && !MediaQuery.disableAnimationsOf(context) ? .97 : 1,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOut,
      child: widget.child,
    ),
  );
}

/// Hops when [value] goes up; going down is only a purchase.
class PopOnRise extends StatefulWidget {
  const PopOnRise({super.key, required this.value, required this.child});
  final int value;
  final Widget child;

  @override
  State<PopOnRise> createState() => _PopOnRiseState();
}

class _PopOnRiseState extends State<PopOnRise>
    with SingleTickerProviderStateMixin {
  late final _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  @override
  void didUpdateWidget(PopOnRise old) {
    super.didUpdateWidget(old);
    if (widget.value > old.value && !MediaQuery.disableAnimationsOf(context)) {
      _pop.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _pop,
    builder: (_, child) => Transform.scale(
      scale: 1 + math.sin(_pop.value * math.pi) * .16 * (1 - _pop.value * .4),
      child: child,
    ),
    child: widget.child,
  );
}

const confettiColors = [
  Color(0xffffcf4a),
  Color(0xfff27fa5),
  Color(0xff6fd3b4),
  Color(0xff8fb8ff),
  Color(0xffffffff),
];

/// Paper falling over [area]; [t] goes from 0 to 1.
void paintConfetti(
  Canvas canvas,
  Rect area,
  double t, {
  int seed = 0,
  int count = 36,
}) {
  if (t <= 0 || t >= 1) return;
  final random = math.Random(seed);
  final paint = Paint();
  for (var i = 0; i < count; i++) {
    final x = random.nextDouble(), lag = random.nextDouble() * .3;
    final sway = random.nextDouble() * math.pi * 2;
    final speed = .8 + random.nextDouble() * .5;
    final size = area.shortestSide * (.014 + random.nextDouble() * .014);
    final k = ((t - lag) / (1 - lag)).clamp(0.0, 1.0);
    if (k == 0) continue;
    paint.color = confettiColors[i % confettiColors.length].withValues(
      alpha: ((1 - k) * 3).clamp(0.0, 1.0),
    );
    canvas
      ..save()
      ..translate(
        area.left + area.width * x + math.sin(sway + k * 7) * size * 2,
        area.top - size * 3 + (area.height + size * 3) * k * speed,
      )
      ..rotate(sway + k * 9)
      ..drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: size * 1.7,
          height: size * (.3 + .7 * math.cos(sway + k * 12).abs()),
        ),
        paint,
      )
      ..restore();
  }
}

/// One fall of confetti over its parent, once.
class ConfettiOnce extends StatelessWidget {
  const ConfettiOnce({super.key, this.seed = 0});
  final int seed;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return const SizedBox.shrink();
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 2400),
            builder: (_, t, _) => CustomPaint(
              size: Size.infinite,
              painter: _ConfettiPainter(t, seed),
            ),
          ),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter(this.t, this.seed);
  final double t;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) =>
      paintConfetti(canvas, Offset.zero & size, t, seed: seed);

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}

/// A four pointed star, for sparks and magic objects.
void paintSpark(Canvas canvas, Offset at, double radius, Paint paint) {
  final path = Path()..moveTo(at.dx, at.dy - radius);
  for (var i = 0; i < 4; i++) {
    final end = -math.pi / 2 + (i + 1) * math.pi / 2;
    final p = at + Offset(math.cos(end), math.sin(end)) * radius;
    path.quadraticBezierTo(at.dx, at.dy, p.dx, p.dy);
  }
  canvas.drawPath(path..close(), paint);
}

/// A band of light that crosses its child now and then, only while the screen
/// is in front.
class WanderingGlint extends StatefulWidget {
  const WanderingGlint({super.key, required this.child, this.on = true});
  final Widget child;
  final bool on;

  @override
  State<WanderingGlint> createState() => _WanderingGlintState();
}

class _WanderingGlintState extends State<WanderingGlint>
    with SingleTickerProviderStateMixin {
  late final _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  );

  void _sync() {
    final run = widget.on && !MediaQuery.disableAnimationsOf(context);
    if (run && !_sweep.isAnimating) {
      _sweep.repeat();
    } else if (!run && _sweep.isAnimating) {
      _sweep
        ..stop()
        ..value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(WanderingGlint old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _GlintPainter(_sweep),
    child: widget.child,
  );
}

class _GlintPainter extends CustomPainter {
  _GlintPainter(this.sweep) : super(repaint: sweep);
  final Animation<double> sweep;

  @override
  void paint(Canvas canvas, Size size) {
    // It crosses in the first quarter of the loop and then rests.
    final t = sweep.value / .26;
    if (t <= 0 || t >= 1) return;
    final band = size.width * .34;
    final x = -band + (size.width + band * 2) * Curves.easeInOut.transform(t);
    canvas
      ..save()
      ..clipRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)),
      )
      ..translate(x, size.height / 2)
      ..rotate(.38);
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: band,
      height: size.height * 1.6,
    );
    canvas
      ..drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0x00ffffff), Color(0x73ffffff), Color(0x00ffffff)],
          ).createShader(rect),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_GlintPainter old) => old.sweep != sweep;
}
