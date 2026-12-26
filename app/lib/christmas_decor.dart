import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'cat_clothing.dart';
import 'christmas_season.dart';
import 'cat_care.dart';
import 'house_day_cycle.dart';

/// Shared festive palette tailored to blend with Anivermaru's warm surfaces.
abstract final class ChristmasPalette {
  static const pineDark = Color(0xff174734);
  static const pineMid = Color(0xff236647);
  static const pineLight = Color(0xff388559);
  static const berryRed = Color(0xffd63a42);
  static const ribbonRed = Color(0xffb82532);
  static const gold = Color(0xfff7cf63);
  static const goldGlow = Color(0xffffe999);
  static const cream = Color(0xfffff7e6);
  static const frost = Color(0xffe7f5ff);
  static const iceBlue = Color(0xff8be0ff);
  static const forestInk = Color(0xff1b3429);
}

Path _christmasStarPath(
  double cx,
  double cy,
  double outerR, {
  double inner = .44,
}) {
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final angle = -math.pi / 2 + i * math.pi / 5;
    final r = i.isEven ? outerR : outerR * inner;
    final p = Offset(cx + math.cos(angle) * r, cy + math.sin(angle) * r);
    if (i == 0) {
      path.moveTo(p.dx, p.dy);
    } else {
      path.lineTo(p.dx, p.dy);
    }
  }
  return path..close();
}

/// Reusable animated snowfall and golden sparkle entrance overlay.
/// Uses a finite controller by default so widget tests using `pumpAndSettle` settle cleanly.
class ChristmasEntrance extends StatefulWidget {
  const ChristmasEntrance({
    super.key,
    required this.child,
    this.enabled = true,
  });

  final Widget child;
  final bool enabled;

  static void replay(BuildContext context) =>
      context.findAncestorStateOfType<_ChristmasEntranceState>()?._replay();

  @override
  State<ChristmasEntrance> createState() => _ChristmasEntranceState();
}

class _ChristmasEntranceState extends State<ChristmasEntrance>
    with SingleTickerProviderStateMixin {
  int _variant = 0;
  bool get _enabled => widget.enabled && isChristmasSeason;

  late final AnimationController _snow =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 3600),
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() {});
        }
      });

  void _replay() {
    if (!_enabled || MediaQuery.disableAnimationsOf(context)) return;
    setState(() {
      _variant = (_variant + 1) % 4;
      _snow.forward(from: 0);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_enabled || MediaQuery.disableAnimationsOf(context)) {
      _snow.value = 1;
    } else if (!_snow.isAnimating && !_snow.isCompleted) {
      _snow.forward();
    }
  }

  @override
  void didUpdateWidget(covariant ChristmasEntrance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled) {
      if (_enabled && !MediaQuery.disableAnimationsOf(context)) {
        _snow.forward(from: 0);
      } else {
        _snow.value = 1;
      }
    }
  }

  @override
  void dispose() {
    _snow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      widget.child,
      if (!_snow.isCompleted)
        Positioned.fill(
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: AnimatedBuilder(
                animation: _snow,
                builder: (context, _) => CustomPaint(
                  key: const ValueKey('christmas-entrance-snow'),
                  painter: ChristmasSnowPainter(
                    _snow.value,
                    fadeEdges: true,
                    seed: _variant,
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

/// Paints gentle falling snowflakes and golden Christmas glints.
class ChristmasSnowPainter extends CustomPainter {
  const ChristmasSnowPainter(
    this.progress, {
    this.count = 28,
    this.fadeEdges = false,
    this.seed = 0,
    this.opacity = 1.0,
  });

  final double progress;
  final int count;
  final bool fadeEdges;
  final int seed;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || !isChristmasSeason) return;
    final fade = fadeEdges
        ? (progress < 0.12
              ? progress / 0.12
              : (progress > 0.78 ? (1.0 - progress) / 0.22 : 1.0))
        : 1.0;
    final alpha = (fade.clamp(0.0, 1.0) * opacity).clamp(0.0, 1.0);
    if (alpha <= 0.01) return;

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final flakePaint = Paint()..style = PaintingStyle.fill;
    final starPaint = Paint()..style = PaintingStyle.fill;

    for (var i = 0; i < count; i++) {
      final n = i + seed * 11;
      final baseX = ((n * 0.173 + 0.05) % 1.0) * size.width;
      final speed = 0.75 + (n % 5) * 0.14;
      final sway = math.sin((progress * math.pi * 2 * (1 + n % 3)) + n) * 14.0;
      final y =
          (((progress * speed + (n * 0.119) % 1.0) % 1.16) - 0.08) *
          size.height;
      final x = (baseX + sway).clamp(-8.0, size.width + 8.0);
      final radius = 1.6 + (n % 4) * 0.85;
      final twinkle = 0.55 + 0.45 * math.sin((progress * 6.283 + n) * 2.0);

      if (i % 5 == 0) {
        starPaint.color = ChristmasPalette.goldGlow.withValues(
          alpha: (alpha * 0.75 * twinkle).clamp(0.0, 1.0),
        );
        canvas.drawPath(
          _christmasStarPath(x, y, radius * 1.9, inner: .36),
          starPaint,
        );
      } else {
        flakePaint.color = Colors.white.withValues(
          alpha: (alpha * (0.48 + (n % 3) * 0.15) * twinkle).clamp(0.0, 1.0),
        );
        canvas.drawCircle(Offset(x, y), radius, flakePaint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ChristmasSnowPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.count != count ||
      oldDelegate.seed != seed ||
      oldDelegate.opacity != opacity;
}

/// Interactive glowing Christmas tree for Maru and Lady's house.
class ChristmasTreeWidget extends StatefulWidget {
  const ChristmasTreeWidget({
    super.key,
    this.width = 76,
    this.height = 108,
    this.phase,
    this.light,
    this.continuous = false,
    this.onTap,
  });

  final double width;
  final double height;
  final double? phase;
  final HouseLight? light;
  final bool continuous;
  final VoidCallback? onTap;

  @override
  State<ChristmasTreeWidget> createState() => _ChristmasTreeWidgetState();
}

class _ChristmasTreeWidgetState extends State<ChristmasTreeWidget>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  int _boosts = 0;

  @override
  void initState() {
    super.initState();
    if (widget.phase == null) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 2400),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final c = _controller;
    if (c == null) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      c.stop();
      c.value = 0.35;
    } else if (widget.continuous) {
      if (!c.isAnimating) c.repeat();
    } else if (!c.isAnimating && !c.isCompleted) {
      c.forward();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _handleTap() {
    widget.onTap?.call();
    setState(() => _boosts++);
    final c = _controller;
    if (c != null && !MediaQuery.disableAnimationsOf(context)) {
      if (widget.continuous) {
        c.repeat();
      } else {
        c.forward(from: 0);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final child = SizedBox(
      width: widget.width,
      height: widget.height,
      child: _controller != null
          ? AnimatedBuilder(
              animation: _controller!,
              builder: (context, _) => CustomPaint(
                painter: ChristmasTreePainter(
                  phase: _controller!.value,
                  light: widget.light,
                  sparkleBoost: _boosts > 0 ? 1.0 : 0.0,
                ),
              ),
            )
          : CustomPaint(
              painter: ChristmasTreePainter(
                phase: widget.phase ?? 0.25,
                light: widget.light,
                sparkleBoost: _boosts > 0 ? 1.0 : 0.0,
              ),
            ),
    );

    if (widget.onTap == null) return child;
    return Semantics(
      button: true,
      label: 'Árbol de Navidad brillante',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _handleTap,
        child: child,
      ),
    );
  }
}

/// Draws a lush, glowing Christmas tree with twinkling fairy lights, ornaments,
/// golden star topper and wrapped presents beneath it.
class ChristmasTreePainter extends CustomPainter {
  const ChristmasTreePainter({
    this.phase = 0.25,
    this.light,
    this.sparkleBoost = 0.0,
  });

  final double phase;
  final HouseLight? light;
  final double sparkleBoost;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.scale(size.width / 100, size.height / 140);

    final nightBoost = light == null ? 0.28 : (0.18 + light!.night * 0.52);
    final pulse = 0.72 + 0.28 * math.sin(phase * math.pi * 4);
    final glowAlpha = (0.34 + nightBoost * 0.42 + sparkleBoost * 0.14).clamp(
      0.2,
      0.88,
    );

    // Warm radiant ambient aura behind the tree so it noticeably glows.
    canvas.drawOval(
      const Rect.fromLTWH(2, 6, 96, 126),
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.08),
          radius: 0.72,
          colors: [
            ChristmasPalette.goldGlow.withValues(alpha: glowAlpha * pulse),
            ChristmasPalette.gold.withValues(alpha: glowAlpha * 0.35),
            const Color(0x00ffe999),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(const Rect.fromLTWH(2, 6, 96, 126)),
    );

    // Floor contact shadow.
    canvas.drawOval(
      const Rect.fromLTWH(16, 125, 68, 12),
      Paint()..color = const Color(0x321b1412),
    );

    // Wooden trunk & festive crimson planter pot.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(44, 106, 12, 14),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xff6b432a),
    );
    final pot = Path()
      ..moveTo(35, 115)
      ..lineTo(65, 115)
      ..lineTo(61, 130)
      ..lineTo(39, 130)
      ..close();
    canvas.drawPath(pot, Paint()..color = ChristmasPalette.ribbonRed);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(33, 113, 34, 4.5),
        const Radius.circular(2.2),
      ),
      Paint()..color = ChristmasPalette.gold,
    );

    // Three overlapping pine bough tiers with snowy highlights.
    final tiers = [
      (topY: 60.0, botY: 112.0, halfW: 39.0),
      (topY: 36.0, botY: 82.0, halfW: 31.0),
      (topY: 16.0, botY: 54.0, halfW: 21.0),
    ];
    for (final t in tiers) {
      final treePath = Path()
        ..moveTo(50, t.topY)
        ..quadraticBezierTo(
          50 - t.halfW * 0.45,
          (t.topY + t.botY) * 0.52,
          50 - t.halfW,
          t.botY - 4,
        )
        ..quadraticBezierTo(50, t.botY + 5, 50 + t.halfW, t.botY - 4)
        ..quadraticBezierTo(
          50 + t.halfW * 0.45,
          (t.topY + t.botY) * 0.52,
          50,
          t.topY,
        )
        ..close();
      canvas.drawPath(
        treePath,
        Paint()
          ..shader =
              LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: const [
                  ChristmasPalette.pineLight,
                  ChristmasPalette.pineMid,
                  ChristmasPalette.pineDark,
                ],
              ).createShader(
                Rect.fromLTRB(50 - t.halfW, t.topY, 50 + t.halfW, t.botY),
              ),
      );
      canvas.drawPath(
        treePath,
        Paint()
          ..color = ChristmasPalette.pineDark
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
      // Soft frosted needle tips.
      canvas.drawPath(
        Path()
          ..moveTo(50 - t.halfW + 3, t.botY - 3)
          ..quadraticBezierTo(50, t.botY + 3.5, 50 + t.halfW - 3, t.botY - 3),
        Paint()
          ..color = ChristmasPalette.frost.withValues(alpha: 0.42)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round,
      );
    }

    // Golden tinsel garlands sweeping across boughs.
    final garlandPaint = Paint()
      ..color = ChristmasPalette.gold.withValues(alpha: 0.86)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(35, 42)
        ..quadraticBezierTo(50, 50, 65, 42),
      garlandPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(25, 69)
        ..quadraticBezierTo(50, 81, 76, 67),
      garlandPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(16, 97)
        ..quadraticBezierTo(50, 111, 84, 96),
      garlandPaint,
    );

    // Colorful shiny baubles.
    const baubles = [
      (x: 43.0, y: 46.0, c: ChristmasPalette.berryRed),
      (x: 59.0, y: 51.0, c: ChristmasPalette.gold),
      (x: 34.0, y: 74.0, c: ChristmasPalette.iceBlue),
      (x: 52.0, y: 70.0, c: ChristmasPalette.berryRed),
      (x: 68.0, y: 76.0, c: ChristmasPalette.gold),
      (x: 26.0, y: 100.0, c: ChristmasPalette.gold),
      (x: 47.0, y: 97.0, c: ChristmasPalette.iceBlue),
      (x: 72.0, y: 102.0, c: ChristmasPalette.berryRed),
    ];
    for (final b in baubles) {
      canvas.drawCircle(Offset(b.x, b.y), 3.1, Paint()..color = b.c);
      canvas.drawCircle(
        Offset(b.x - 0.9, b.y - 0.9),
        1.0,
        Paint()..color = Colors.white.withValues(alpha: 0.8),
      );
    }

    // Twinkling animated fairy lights with soft halos!
    const bulbs = [
      (x: 50.0, y: 31.0, c: Color(0xffffeb84)),
      (x: 39.0, y: 40.0, c: Color(0xffff7582)),
      (x: 57.0, y: 42.0, c: Color(0xff8be8ff)),
      (x: 30.0, y: 63.0, c: Color(0xffffeb84)),
      (x: 49.0, y: 61.0, c: Color(0xff9cf5a6)),
      (x: 66.0, y: 64.0, c: Color(0xffff7582)),
      (x: 21.0, y: 90.0, c: Color(0xff8be8ff)),
      (x: 39.0, y: 89.0, c: Color(0xffffeb84)),
      (x: 60.0, y: 90.0, c: Color(0xffff7582)),
      (x: 77.0, y: 91.0, c: Color(0xff9cf5a6)),
    ];
    for (var i = 0; i < bulbs.length; i++) {
      final b = bulbs[i];
      final twinkle =
          0.42 + 0.58 * math.sin(phase * math.pi * 6 + i * 1.15).abs();
      canvas.drawCircle(
        Offset(b.x, b.y),
        4.8 + twinkle * 2.2,
        Paint()..color = b.c.withValues(alpha: 0.36 * twinkle),
      );
      canvas.drawCircle(
        Offset(b.x, b.y),
        2.1,
        Paint()
          ..color = b.c.withValues(alpha: (0.72 + 0.28 * twinkle).clamp(0, 1)),
      );
      canvas.drawCircle(
        Offset(b.x, b.y),
        1.0,
        Paint()..color = Colors.white.withValues(alpha: 0.9 * twinkle),
      );
    }

    // Glowing 5-point golden star topper + radiating light halo.
    final starPulse = 0.72 + 0.28 * math.sin(phase * math.pi * 6);
    canvas.drawCircle(
      const Offset(50, 13.5),
      11.5 * starPulse,
      Paint()
        ..color = ChristmasPalette.goldGlow.withValues(alpha: 0.45 * starPulse),
    );
    canvas.drawPath(
      _christmasStarPath(50, 13.5, 7.6),
      Paint()..color = ChristmasPalette.gold,
    );
    canvas.drawPath(
      _christmasStarPath(50, 13.5, 4.2),
      Paint()..color = const Color(0xfffffae0),
    );

    // Two wrapped Christmas presents tucked beside the pot.
    _drawGiftBox(
      canvas,
      const Rect.fromLTWH(16, 117, 17, 13),
      const Color(0xffe04e59),
      ChristmasPalette.gold,
    );
    _drawGiftBox(
      canvas,
      const Rect.fromLTWH(68, 119, 15, 11),
      const Color(0xff3e8fb0),
      const Color(0xffffe285),
    );

    canvas.restore();
  }

  void _drawGiftBox(Canvas c, Rect rect, Color boxColor, Color ribbonColor) {
    c.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(2.5)),
      Paint()..color = boxColor,
    );
    c.drawRect(
      Rect.fromCenter(center: rect.center, width: 3.2, height: rect.height),
      Paint()..color = ribbonColor,
    );
    c.drawRect(
      Rect.fromCenter(center: rect.center, width: rect.width, height: 3.0),
      Paint()..color = ribbonColor,
    );
    c.drawCircle(
      Offset(rect.center.dx - 1.8, rect.top - 1.2),
      2.1,
      Paint()..color = ribbonColor,
    );
    c.drawCircle(
      Offset(rect.center.dx + 1.8, rect.top - 1.2),
      2.1,
      Paint()..color = ribbonColor,
    );
  }

  @override
  bool shouldRepaint(covariant ChristmasTreePainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.light?.night != light?.night ||
      oldDelegate.sparkleBoost != sparkleBoost;
}

/// Top pine-and-lights garland swag for rooms, game cards and screen headers.
class ChristmasGarlandPainter extends CustomPainter {
  const ChristmasGarlandPainter({
    this.phase = 0.2,
    this.swags = 4,
    this.withLights = true,
  });

  final double phase;
  final int swags;
  final bool withLights;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || !isChristmasSeason) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final count = math.max(1, swags);
    final step = size.width / count;

    final darkPine = Paint()
      ..color = ChristmasPalette.pineDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.5
      ..strokeCap = StrokeCap.round;
    final lightPine = Paint()
      ..color = ChristmasPalette.pineLight
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < count; i++) {
      final x0 = i * step;
      final x1 = (i + 1) * step;
      final xm = (x0 + x1) * 0.5;
      final swag = Path()
        ..moveTo(x0, 2)
        ..quadraticBezierTo(xm, size.height * 0.84, x1, 2);
      canvas.drawPath(swag, darkPine);
      canvas.drawPath(swag, lightPine);

      // Red bow & holly berries at each swag anchor.
      if (i > 0) {
        canvas.drawCircle(
          Offset(x0, 5.5),
          3.4,
          Paint()..color = ChristmasPalette.berryRed,
        );
        canvas.drawCircle(
          Offset(x0 - 3, 7),
          2.2,
          Paint()..color = ChristmasPalette.gold,
        );
        canvas.drawCircle(
          Offset(x0 + 3, 7),
          2.2,
          Paint()..color = ChristmasPalette.gold,
        );
      }

      if (withLights) {
        const bulbColors = [
          ChristmasPalette.gold,
          ChristmasPalette.berryRed,
          ChristmasPalette.iceBlue,
          Color(0xff8be89e),
        ];
        for (var j = 1; j <= 3; j++) {
          final u = j / 4;
          final bx = x0 + (x1 - x0) * u;
          final by = 2 + 4 * u * (1 - u) * (size.height * 0.84 - 2);
          final color = bulbColors[(i + j) % bulbColors.length];
          final glow =
              0.48 + 0.52 * math.sin(phase * math.pi * 4 + i * 1.4 + j).abs();
          canvas.drawCircle(
            Offset(bx, by),
            5.0,
            Paint()..color = color.withValues(alpha: 0.35 * glow),
          );
          canvas.drawCircle(
            Offset(bx, by),
            2.3,
            Paint()
              ..color = color.withValues(
                alpha: (0.78 + 0.22 * glow).clamp(0, 1),
              ),
          );
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ChristmasGarlandPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.swags != swags ||
      oldDelegate.withLights != withLights;
}

/// Subtle holly-and-snowflakes corner motif used inside mini-game headers & cards.
class ChristmasGameCornerPainter extends CustomPainter {
  const ChristmasGameCornerPainter({
    this.darkSurface = true,
    this.accentColor = ChristmasPalette.gold,
  });

  final bool darkSurface;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || !isChristmasSeason) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);

    final leafPaint = Paint()
      ..color = ChristmasPalette.pineLight.withValues(
        alpha: darkSurface ? 0.55 : 0.72,
      );
    // Top-right holly leaves and berries.
    final rx = size.width - 14;
    canvas.drawOval(
      Rect.fromCenter(center: Offset(rx - 8, 10), width: 15, height: 8),
      leafPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(rx - 1, 17), width: 9, height: 14),
      leafPaint,
    );
    for (final offset in [
      Offset(rx - 3, 12),
      Offset(rx + 2, 14),
      Offset(rx - 1, 16),
    ]) {
      canvas.drawCircle(
        offset,
        2.5,
        Paint()..color = ChristmasPalette.berryRed,
      );
    }

    // Scattered delicate snowflakes / stars along top edge.
    final snow = Paint()
      ..color = (darkSurface ? Colors.white : accentColor).withValues(
        alpha: darkSurface ? 0.22 : 0.35,
      );
    for (final p in [
      Offset(size.width * 0.22, 11),
      Offset(size.width * 0.52, 8),
      Offset(size.width * 0.72, 15),
    ]) {
      canvas.drawPath(_christmasStarPath(p.dx, p.dy, 4.2, inner: 0.35), snow);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ChristmasGameCornerPainter oldDelegate) =>
      oldDelegate.darkSurface != darkSurface ||
      oldDelegate.accentColor != accentColor;
}

/// Festive welcome gift card shown on Inicio granting Santa's hat and beard.
class ChristmasWelcomeGiftBanner extends StatelessWidget {
  const ChristmasWelcomeGiftBanner({
    super.key,
    required this.onEquipCats,
    required this.onDismiss,
    this.alreadyEquipped = false,
  });

  final VoidCallback onEquipCats;
  final VoidCallback onDismiss;
  final bool alreadyEquipped;

  @override
  Widget build(BuildContext context) {
    final hat = clothingById('santa_hat');
    final beard = clothingById('santa_beard');
    return Semantics(
      container: true,
      child: Container(
        key: const ValueKey('christmas-welcome-gift'),
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xff9c2430), Color(0xff741c2c), Color(0xff1e4d39)],
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: ChristmasPalette.gold.withValues(alpha: 0.72),
            width: 1.5,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x2856131f),
              blurRadius: 16,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 16,
              child: CustomPaint(
                painter: const ChristmasGarlandPainter(
                  swags: 3,
                  withLights: true,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (hat != null && beard != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _GiftBadge(item: hat),
                      const SizedBox(width: 8),
                      _GiftBadge(item: beard),
                    ],
                  ),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: 180,
                    maxWidth: 440,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.24),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'REGALO DE NAVIDAD AL INGRESAR',
                          style: TextStyle(
                            color: ChristmasPalette.goldGlow,
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        '¡Gorrito y barba de Viejito Pascuero!',
                        style: TextStyle(
                          fontFamily: 'Fredoka',
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Desbloqueados de regalo en tu ropero para Maru y Lady.',
                        style: TextStyle(
                          color: ChristmasPalette.cream,
                          fontSize: 13,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: const ValueKey('christmas-equip-santa-gift'),
                  style: FilledButton.styleFrom(
                    backgroundColor: ChristmasPalette.gold,
                    foregroundColor: ChristmasPalette.forestInk,
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: onEquipCats,
                  icon: Icon(
                    alreadyEquipped
                        ? Icons.check_circle_rounded
                        : Icons.card_giftcard_rounded,
                  ),
                  label: Text(
                    alreadyEquipped
                        ? '¡Puestos en Maru y Lady!'
                        : '¡Ponérselo a los gatitos!',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                TextButton(
                  key: const ValueKey('christmas-dismiss-santa-gift'),
                  style: TextButton.styleFrom(
                    foregroundColor: ChristmasPalette.cream,
                    backgroundColor: Colors.black.withValues(alpha: 0.24),
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: onDismiss,
                  child: const Text('Guardar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GiftBadge extends StatelessWidget {
  const _GiftBadge({required this.item});

  final CatClothing item;

  @override
  Widget build(BuildContext context) => Container(
    width: 56,
    height: 56,
    padding: const EdgeInsets.all(5),
    decoration: BoxDecoration(
      color: ChristmasPalette.cream,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: ChristmasPalette.gold, width: 1.5),
    ),
    child: ClothingPreviewIcon(item: item, size: 46),
  );
}
