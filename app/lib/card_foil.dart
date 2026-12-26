import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'pack_opening.dart' show paintPackPaw;
import 'store.dart';

/// Colour that names a foil on buttons, frames and labels.
Color? foilColor(CardFinish finish) => switch (finish) {
  CardFinish.normal => null,
  CardFinish.silver => const Color(0xffd9f0ff),
  CardFinish.gold => const Color(0xffffdd68),
};

/// The relief of a foil card. Silver breaks the light into icy facets that
/// change colour; gold is stamped with paws that light up as the glow passes.
/// Both fade towards the middle so the picture stays readable.
class FoilPainter extends CustomPainter {
  FoilPainter(this.finish, this.shine, {this.radius = 12})
    : super(repaint: shine);
  final CardFinish finish;

  /// 0 to 1 in a loop.
  final Animation<double> shine;
  final double radius;

  static const _ice = [
    Color(0xff9fe8ff),
    Color(0xffc9b6ff),
    Color(0xffffffff),
    Color(0xffffb9e6),
    Color(0xffa9ffe4),
  ];

  /// How much of the relief shows at [at]: most on the edges.
  double _edge(Offset at, Size size) {
    final x = (at.dx / size.width - .5).abs() * 2;
    final y = (at.dy / size.height - .5).abs() * 2;
    return .3 + .7 * math.pow(math.max(x, y).clamp(0.0, 1.0), 2);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (finish == CardFinish.normal || size.isEmpty) return;
    final rect = Offset.zero & size;
    final shape = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    canvas.save();
    canvas.clipRRect(shape);
    finish == CardFinish.silver ? _silver(canvas, size) : _gold(canvas, size);
    canvas.restore();
    final metal = foilColor(finish)!;
    canvas.drawRRect(
      shape.deflate(2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..shader = SweepGradient(
          transform: GradientRotation(shine.value * math.pi * 2),
          colors: [
            Colors.white,
            metal,
            Color.lerp(metal, const Color(0xff3a2a55), .4)!,
            metal,
            Colors.white,
            metal,
            Color.lerp(metal, const Color(0xff3a2a55), .4)!,
            metal,
            Colors.white,
          ],
        ).createShader(rect),
    );
  }

  void _silver(Canvas canvas, Size size) {
    final cell = size.width / 6;
    final turn = shine.value * math.pi * 2;
    for (var row = -1; row * cell * .75 < size.height + cell; row++) {
      for (var column = 0; column < 7; column++) {
        final at = Offset(
          column * cell + (row.isOdd ? cell / 2 : 0),
          row * cell * .75,
        );
        final wave = math.sin(turn * 2 + at.dx * .03 - at.dy * .021);
        final hue = _ice[(row * 2 + column + 5) % _ice.length];
        final light = _edge(at, size) * (.16 + .3 * math.max(0, wave));
        // Each facet is two triangles that never shine at the same time.
        for (final up in [true, false]) {
          canvas.drawPath(
            Path()
              ..moveTo(at.dx - cell / 2, at.dy)
              ..lineTo(at.dx, at.dy + (up ? -cell * .75 : cell * .75))
              ..lineTo(at.dx + cell / 2, at.dy)
              ..close(),
            Paint()
              ..blendMode = BlendMode.screen
              ..color = hue.withValues(alpha: up ? light : light * .45),
          );
        }
      }
    }
  }

  void _gold(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.softLight
        ..color = const Color(0x55ffc23d),
    );
    final cell = size.width / 6;
    // Where the light is, along the diagonal.
    final band = shine.value * 2 % 1 * 1.8 - .4;
    for (var row = 0; row * cell < size.height + cell; row++) {
      for (var column = 0; column < 7; column++) {
        final at = Offset(
          column * cell + (row.isOdd ? cell / 2 : 0),
          row * cell + cell * .3,
        );
        final along = (at.dx / size.width + at.dy / size.height) / 2;
        final near = (1 - (along - band).abs() * 4).clamp(0.0, 1.0);
        final edge = _edge(at, size);
        paintPackPaw(
          canvas,
          at + const Offset(.8, 1),
          cell * .5,
          const Color(0xff6b3f00).withValues(alpha: .28 * edge),
        );
        paintPackPaw(
          canvas,
          at,
          cell * .5,
          Color.lerp(
            const Color(0xffffc93f),
            Colors.white,
            near * .7,
          )!.withValues(alpha: (.4 * edge + .5 * near).clamp(0.0, 1.0)),
        );
      }
    }
  }

  @override
  bool shouldRepaint(FoilPainter old) =>
      old.finish != finish || old.shine != shine || old.radius != radius;
}

/// Two cards; the front one keeps nudging towards the next.
class NextCardIcon extends StatelessWidget {
  const NextCardIcon({super.key, required this.beat});
  final Animation<double> beat;
  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(32, 28),
    painter: _NextCardPainter(beat, IconTheme.of(context).color!),
  );
}

class _NextCardPainter extends CustomPainter {
  _NextCardPainter(this.beat, this.color) : super(repaint: beat);
  final Animation<double> beat;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final phase = (beat.value * 5 % 1 / .45).clamp(0.0, 1.0);
    final nudge = math.sin(phase * math.pi);
    void card(Offset at, double angle, Color fill, bool paw) {
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(angle);
      final shape = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 17, height: 23),
        const Radius.circular(4),
      );
      canvas.drawRRect(shape, Paint()..color = fill);
      canvas.drawRRect(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color,
      );
      if (paw) paintPackPaw(canvas, Offset.zero, 11, color);
      canvas.restore();
    }

    card(
      const Offset(12, 14),
      -.2 - nudge * .12,
      const Color(0xffffb9dc),
      false,
    );
    card(Offset(18 + nudge * 3, 14), .1 + nudge * .12, Colors.white, true);
  }

  @override
  bool shouldRepaint(_NextCardPainter old) =>
      old.beat != beat || old.color != color;
}
