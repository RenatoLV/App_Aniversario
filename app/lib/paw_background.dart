import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

enum PawWallpaper { meadow, care, wordle, trades, candy }

class _WallpaperStyle {
  const _WallpaperStyle(this.backdrop, this.glow, this.paws);

  final List<Color> backdrop;
  final Color glow;
  final List<Color> paws;
}

const _wallpapers = {
  PawWallpaper.meadow: _WallpaperStyle(
    [Color(0xfffbf8f1), Color(0xfff4efe1)],
    Color(0xff9dc4af),
    [Color(0xff93b4a1), Color(0xffc7aa89)],
  ),
  PawWallpaper.care: _WallpaperStyle(
    [Color(0xfffcf6ed), Color(0xfff5e8dc)],
    Color(0xffe0ac87),
    [Color(0xffc79879), Color(0xff89b09a)],
  ),
  PawWallpaper.wordle: _WallpaperStyle(
    [Color(0xfff7f4fc), Color(0xffede8f7)],
    Color(0xffa792d6),
    [Color(0xff8f7cb8), Color(0xff7eb19f)],
  ),
  PawWallpaper.trades: _WallpaperStyle(
    [Color(0xfffcf3f5), Color(0xfff6e9ee)],
    Color(0xffd790a7),
    [Color(0xffbd7c92), Color(0xff96ab9b)],
  ),
  PawWallpaper.candy: _WallpaperStyle(
    [Color(0xffffd3e7), Color(0xfffff2e3), Color(0xffc8eee9)],
    Color(0xffffb5d3),
    [Color(0xffd482a2), Color(0xff7bbab1)],
  ),
};

/// Quiet, non-interactive wallpaper underneath the menu content.
class PawBackground extends StatelessWidget {
  final Widget child;
  final int startPalette;
  final PawWallpaper? wallpaper;
  final CustomPainter? decoration;

  const PawBackground({
    super.key,
    required this.child,
    this.startPalette = 0,
    this.wallpaper,
    this.decoration,
  });

  PawWallpaper get _resolvedWallpaper {
    if (wallpaper != null) return wallpaper!;
    const byPalette = [
      PawWallpaper.meadow,
      PawWallpaper.care,
      PawWallpaper.wordle,
      PawWallpaper.trades,
    ];
    return byPalette[startPalette % byPalette.length];
  }

  @override
  Widget build(BuildContext context) {
    final style = _wallpapers[_resolvedWallpaper]!;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedContainer(
                duration: reduced
                    ? Duration.zero
                    : const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: style.backdrop,
                  ),
                ),
                child: CustomPaint(
                  painter: _SoftBackdropGlow(style.glow),
                  foregroundPainter: decoration,
                  child: CustomPaint(
                    painter: PawPatternPainter(colors: style.paws),
                  ),
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _SoftBackdropGlow extends CustomPainter {
  final Color glow;
  const _SoftBackdropGlow(this.glow);

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    for (final circle in [
      (center: const Alignment(-1.05, -.75), alpha: .16),
      (center: const Alignment(1.05, .85), alpha: .12),
    ]) {
      canvas.drawRect(
        bounds,
        Paint()
          ..shader = RadialGradient(
            center: circle.center,
            radius: .9,
            colors: [
              glow.withValues(alpha: circle.alpha),
              glow.withValues(alpha: 0),
            ],
          ).createShader(bounds),
      );
    }
  }

  @override
  bool shouldRepaint(_SoftBackdropGlow oldDelegate) => oldDelegate.glow != glow;
}

class PawPatternPainter extends CustomPainter {
  final double spacing, opacity, pawScale;
  final List<Color> colors;
  const PawPatternPainter({
    this.spacing = 118,
    this.opacity = .15,
    this.pawScale = 1,
    this.colors = const [Color(0xff93b4a1), Color(0xffc7aa89)],
  });
  @override
  void paint(Canvas canvas, Size size) {
    for (var row = 0; row * spacing < size.height + 50; row++) {
      for (var col = 0; col * spacing < size.width + 50; col++) {
        final x = col * spacing + (row.isEven ? .237 : .737) * spacing;
        final y = row * spacing + spacing * .305;
        final ink = Paint()
          ..color = colors[row % colors.length].withValues(alpha: opacity);
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate((col + row).isEven ? -.38 : .32);
        canvas.scale(pawScale * ((col + row) % 3 == 0 ? 1.15 : .9));
        canvas.drawPath(
          Path()
            ..moveTo(-10, 9)
            ..cubicTo(-12, 3, -5, 1, -4, -3)
            ..cubicTo(-2, -7, 2, -7, 4, -3)
            ..cubicTo(5, 1, 12, 3, 10, 9)
            ..cubicTo(8, 13, 4, 10, 0, 10)
            ..cubicTo(-4, 10, -8, 13, -10, 9)
            ..close(),
          ink,
        );
        for (var toe = 0; toe < 4; toe++) {
          final angle = -.9 + toe * .6;
          canvas.save();
          canvas.translate(math.sin(angle) * 12, -8 - math.cos(angle) * 5);
          canvas.rotate(angle * .4);
          canvas.drawOval(const Rect.fromLTWH(-3, -4, 6, 8), ink);
          canvas.restore();
        }
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(PawPatternPainter oldDelegate) =>
      oldDelegate.spacing != spacing ||
      oldDelegate.opacity != opacity ||
      oldDelegate.pawScale != pawScale ||
      !listEquals(oldDelegate.colors, colors);
}
