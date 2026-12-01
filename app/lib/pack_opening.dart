import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'cat_character.dart';
import 'motion_accents.dart';

/// The printed face stays in 2D: perspective transforms can break glyphs on web.
class PackOpeningStage extends StatelessWidget {
  final Animation<double> animation;
  final int volume;
  final bool opening, celestial;
  final CatKind cat;

  const PackOpeningStage({
    super.key,
    required this.animation,
    required this.volume,
    required this.opening,
    this.celestial = false,
    required this.cat,
  });

  @override
  Widget build(BuildContext context) {
    final papu = volume == 1;
    final colors = celestial
        ? const [Color(0xff88ebda), Color(0xff405995), Color(0xff272448)]
        : papu
        ? const [Color(0xff30c5b0), Color(0xff185d84), Color(0xff203563)]
        : const [Color(0xffea78ae), Color(0xff8852bb), Color(0xff382c73)];
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      image: true,
      excludeSemantics: true,
      label:
          'Sobre ${celestial ? 'celestial' : 'Momazos'} volumen ${volume + 1}${opening ? ', abriendo' : ''}',
      child: MediaQuery.withNoTextScaling(
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              key: const ValueKey('pack-stage'),
              width: 340,
              height: 370,
              child: ClipRect(
                child: AnimatedBuilder(
                  animation: animation,
                  child: RepaintBoundary(
                    child: _PackFace(
                      volume: volume,
                      colors: colors,
                      celestial: celestial,
                    ),
                  ),
                  builder: (context, face) {
                    final t = opening ? animation.value : 0.0;
                    final tear = Curves.easeOutCubic.transform(
                      ((t - .5) / .22).clamp(0.0, 1.0),
                    );
                    final rise = Curves.easeOutCubic.transform(
                      ((t - .7) / .3).clamp(0.0, 1.0),
                    );
                    final pull = reducedMotion
                        ? 0.0
                        : t > .3 && t < .5
                        ? math.sin((t - .3) * math.pi * 30) * 2
                        : 0.0;
                    final sealOffset = Offset(
                      96 + pull - (reducedMotion ? 0 : tear * 14),
                      76 - tear * 47,
                    );
                    final sealAngle = reducedMotion ? 0.0 : -tear * .12;
                    return Stack(
                      children: [
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                colors: [
                                  colors.first.withValues(
                                    alpha: .18 + tear * .08,
                                  ),
                                  colors.first.withValues(alpha: 0),
                                ],
                                radius: .7,
                              ),
                            ),
                          ),
                        ),
                        if (opening && !reducedMotion)
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _OpeningSparkles(
                                t, colors.first,
                                celestial
                                    ? _PackParticles.celestial
                                    : papu
                                    ? _PackParticles.ribbon
                                    : _PackParticles.glint,
                              ),
                            ),
                          ),
                        Positioned(
                          left: 32,
                          top: 100,
                          child: Transform.rotate(
                            angle: -.09,
                            child: Container(
                              width: 174,
                              height: 232,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [colors.first, colors.last],
                                ),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: const Color(0xffefd8aa),
                                  width: 1.5,
                                ),
                              ),
                              child: const Center(
                                child: PackPaw(
                                  size: 48,
                                  color: Color(0x55ffffff),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (opening)
                          Positioned(
                            left: 148,
                            top: 97 - rise * 86,
                            child: Opacity(
                              opacity: rise,
                              child: Container(
                                key: const ValueKey('pack-rising-card'),
                                width: 112,
                                height: 154,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      const Color(0xffffeab3),
                                      colors.first,
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color(0xfffff6dd),
                                    width: 3,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: colors.first.withValues(alpha: .2),
                                      blurRadius: 14,
                                    ),
                                  ],
                                ),
                                child: const Align(
                                  alignment: Alignment(0, -.6),
                                  child: PackPaw(size: 36),
                                ),
                              ),
                            ),
                          ),
                        Positioned(
                          left: 96 + pull,
                          top: 76 + rise * 5,
                          width: 216,
                          height: 270,
                          child: CustomPaint(
                            foregroundPainter: opening && !reducedMotion
                                ? _WrapperLight(t)
                                : null,
                            child: face!,
                          ),
                        ),
                        Positioned(
                          left: sealOffset.dx,
                          top: sealOffset.dy,
                          child: Opacity(
                            opacity: (1 - ((t - .74) / .12).clamp(0.0, 1.0)),
                            child: Transform.rotate(
                              alignment: Alignment.topLeft,
                              angle: sealAngle,
                              child: RepaintBoundary(
                                child: ClipPath(
                                  clipper: const _SealClipper(),
                                  child: Container(
                                    key: const ValueKey('pack-seal'),
                                    width: 216,
                                    height: 45,
                                    color: colors.last,
                                    alignment: Alignment.center,
                                    child: const Text(
                                      'SOBRE SORPRESA',
                                      style: TextStyle(
                                        color: Color(0xffffe8b1),
                                        fontSize: 10,
                                        letterSpacing: 2,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (opening && !reducedMotion)
                          Positioned(
                            left: 182,
                            top: 29,
                            width: 112,
                            height: 104,
                            child: MotionAccent(
                              progress: ((t - .49) / .48).clamp(0.0, 1.0),
                              motif: celestial
                                  ? MotionMotif.glint
                                  : papu
                                  ? MotionMotif.ribbon
                                  : MotionMotif.paw,
                              color: celestial
                                  ? const Color(0xff9df6dc)
                                  : const Color(0xffcaaa6d),
                              origin: const Alignment(0, .78),
                              variant: volume + cat.index,
                            ),
                          ),
                        if (opening)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                key: const ValueKey('pack-opening-cat'),
                                painter: _OpeningCatChoreography(
                                  cat: cat,
                                  outfit: CatCareScope.outfitOf(context, cat),
                                  cleanliness: CatCareScope.cleanlinessOf(
                                    context,
                                    cat,
                                  ),
                                  progress: t,
                                  tear: tear,
                                  sealOffset: sealOffset,
                                  sealAngle: sealAngle,
                                  reducedMotion: reducedMotion,
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OpeningCatChoreography extends CustomPainter {
  final CatKind cat;
  final CatOutfit outfit;
  final double cleanliness;
  final double progress, tear, sealAngle;
  final Offset sealOffset;
  final bool reducedMotion;
  const _OpeningCatChoreography({
    required this.cat,
    required this.outfit,
    required this.cleanliness,
    required this.progress,
    required this.tear,
    required this.sealOffset,
    required this.sealAngle,
    required this.reducedMotion,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress;
    final arrival = Curves.easeOutCubic.transform((t / .2).clamp(0.0, 1.0));
    final reach = Curves.easeInOut.transform(((t - .15) / .15).clamp(0.0, 1.0));
    final release = Curves.easeInOut.transform(
      ((t - .76) / .16).clamp(0.0, 1.0),
    );
    final cheer = math.sin(((t - .76) / .24).clamp(0.0, 1.0) * math.pi);
    final origin = reducedMotion
        ? const Offset(22, 46)
        : Offset(
            4 + arrival * 22 - tear * 8,
            98 -
                arrival * 52 -
                math.sin(arrival * math.pi) * 16 -
                tear * 24 -
                cheer * 14,
          );
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    PackOpeningCatPainter(
      cat: cat,
      outfit: outfit,
      cleanliness: cleanliness,
      progress: reducedMotion ? 0 : t,
    ).paint(canvas, const Size.square(106));
    canvas.restore();

    final shoulder = origin + const Offset(68, 76);
    final restingPaw = origin + const Offset(70, 91);
    // This is the same transformed point on the seal, so the paw never slides
    // away from the strip while the cat is pulling it off.
    final grip =
        sealOffset +
        Offset(
          12 * math.cos(sealAngle) - 24 * math.sin(sealAngle),
          12 * math.sin(sealAngle) + 24 * math.cos(sealAngle),
        );
    final paw = Offset.lerp(
      Offset.lerp(restingPaw, grip, reach)!,
      origin + const Offset(80, 61),
      release,
    )!;
    final fur = cat == CatKind.maru
        ? const Color(0xff232623)
        : const Color(0xfffdfaf4);
    final arm = Path()
      ..moveTo(shoulder.dx, shoulder.dy)
      ..quadraticBezierTo(shoulder.dx + 13, paw.dy + 13, paw.dx, paw.dy);
    canvas.drawPath(
      arm,
      Paint()
        ..color = cat == CatKind.maru
            ? const Color(0xff524a3f)
            : const Color(0xffcabaa6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      arm,
      Paint()
        ..color = fur
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawOval(
      Rect.fromCenter(center: paw, width: 17, height: 13),
      Paint()..color = fur,
    );
    if (cat == CatKind.lady) {
      for (var i = 0; i < 4; i++) {
        canvas.drawOval(
          Rect.fromCenter(
            center:
                paw + Offset(-5.4 + i * 3.6, i == 0 || i == 3 ? -2.5 : -3.5),
            width: 2.5,
            height: 3,
          ),
          Paint()..color = const Color(0xfff3b8c0),
        );
      }
      canvas.drawOval(
        Rect.fromCenter(
          center: paw + const Offset(0, 1.7),
          width: 8,
          height: 5,
        ),
        Paint()..color = const Color(0xffeb9ca8),
      );
    } else {
      for (var i = 0; i < 4; i++) {
        canvas.drawCircle(
          paw + Offset(-5.2 + i * 3.5, i == 0 || i == 3 ? -2.2 : -3.2),
          1.35,
          Paint()..color = const Color(0xff84736b),
        );
      }
      canvas.drawOval(
        Rect.fromCenter(
          center: paw + const Offset(0, 1.6),
          width: 7.5,
          height: 4.5,
        ),
        Paint()..color = const Color(0xff6b5d56),
      );
    }
    if (t > .3 && t < .5 && !reducedMotion) {
      final ink = Paint()
        ..color = const Color(0xffddbb73)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 3; i++) {
        final start = grip + Offset(-8.0 + i * 7, -14);
        canvas.drawLine(start, start + Offset(-3.0 + i * 3, -5), ink);
      }
    }
  }

  @override
  bool shouldRepaint(_OpeningCatChoreography old) =>
      old.outfit != outfit ||
      old.cleanliness != cleanliness ||
      old.progress != progress ||
      old.cat != cat ||
      old.reducedMotion != reducedMotion;
}

class _PackFace extends StatelessWidget {
  final int volume;
  final List<Color> colors;
  final bool celestial;
  const _PackFace({
    required this.volume,
    required this.colors,
    required this.celestial,
  });

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xfff7dfab), width: 2),
      boxShadow: [
        BoxShadow(
          color: colors.last.withValues(alpha: .24),
          blurRadius: 16,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: _WrapperPattern())),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 55, 16, 16),
              child: Column(
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: .10),
                      border: Border.all(color: const Color(0x99ffe8b1)),
                    ),
                    child: const Center(
                      child: PackPaw(key: ValueKey('pack-emblem'), size: 43),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'MOMAZOS',
                    style: TextStyle(
                      fontSize: 23,
                      height: 1,
                      letterSpacing: 1.3,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    'VOL. ${volume + 1 < 10 ? '0' : ''}${volume + 1}',
                    style: const TextStyle(
                      fontSize: 12,
                      letterSpacing: 3.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xffffe8b1),
                    ),
                  ),
                  const Spacer(),
                  const Divider(color: Color(0x55ffe8b1), height: 15),
                  Text(
                    celestial
                        ? 'EDICIÓN CELESTIAL'
                        : volume == 1
                        ? 'EDICIÓN PAPU'
                        : 'EDICIÓN ANIVERSARIO',
                    style: const TextStyle(
                      fontSize: 9,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    celestial
                        ? '1 CELESTIAL GARANTIZADA'
                        : '1 CARTA · 7 RAREZAS',
                    style: const TextStyle(
                      fontSize: 8,
                      letterSpacing: 1.3,
                      color: Color(0xccffffff),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Vector artwork avoids depending on a transformed icon-font glyph.
class PackPaw extends StatelessWidget {
  final double size;
  final Color color;
  const PackPaw({
    super.key,
    this.size = 44,
    this.color = const Color(0xffffedc6),
  });
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _PawPainter(color));
}

class _PawPainter extends CustomPainter {
  final Color color;
  const _PawPainter(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 64, size.height / 64);
    final paint = Paint()..color = color;
    for (final oval in [
      const Rect.fromLTWH(3, 18, 13, 19),
      const Rect.fromLTWH(17, 5, 13, 21),
      const Rect.fromLTWH(34, 5, 13, 21),
      const Rect.fromLTWH(48, 18, 13, 19),
    ]) {
      canvas.drawOval(oval, paint);
    }
    canvas.drawPath(
      Path()
        ..moveTo(32, 29)
        ..cubicTo(24, 29, 19, 39, 13, 46)
        ..cubicTo(3, 61, 20, 62, 32, 55)
        ..cubicTo(44, 62, 61, 61, 51, 46)
        ..cubicTo(45, 39, 40, 29, 32, 29)
        ..close(),
      paint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PawPainter oldDelegate) => oldDelegate.color != color;
}

/// Light catches the wrapper before the seal tears, then escapes along the seam.
class _WrapperLight extends CustomPainter {
  const _WrapperLight(this.time);
  final double time;
  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(bounds, const Radius.circular(20)),
    );
    if (time < .48) {
      final x =
          size.width * (-1.5 + 3.4 * Curves.easeInOut.transform(time / .48));
      final band = Rect.fromLTWH(x, 0, size.width * 1.1, size.height);
      canvas.drawRect(
        bounds,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.transparent, Color(0x44fff0bc), Colors.transparent],
            stops: [.32, .5, .68],
          ).createShader(band),
      );
    } else if (time < .85) {
      final t = ((time - .48) / .23).clamp(0.0, 1.0);
      final length = size.width * Curves.easeOutCubic.transform(t);
      final glow = (1 - ((time - .67) / .18).clamp(0.0, 1.0));
      final seam = Rect.fromLTWH(0, 0, length, 16);
      canvas.drawRect(
        seam,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xfffff0ae).withValues(alpha: glow * .94),
              Colors.transparent,
            ],
          ).createShader(seam),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WrapperLight old) => old.time != time;
}

class _WrapperPattern extends CustomPainter {
  const _WrapperPattern();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x12ffffff)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (double x = -size.height; x < size.width; x += 22) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x + size.height, size.height),
        paint,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        const Radius.circular(18),
      ).deflate(7),
      paint..color = const Color(0x44ffe8b1),
    );
  }

  @override
  bool shouldRepaint(_WrapperPattern oldDelegate) => false;
}

class _SealClipper extends CustomClipper<Path> {
  const _SealClipper();
  @override
  Path getClip(Size size) {
    final path = Path()
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - 5);
    for (var i = 18; i >= 0; i--) {
      path.lineTo(size.width * i / 18, size.height - (i.isEven ? 5 : 0));
    }
    return path..close();
  }

  @override
  bool shouldReclip(_SealClipper oldClipper) => false;
}

enum _PackParticles { glint, ribbon, celestial }

class _OpeningSparkles extends CustomPainter {
  final double progress;
  final Color color;
  final _PackParticles variant;
  const _OpeningSparkles(this.progress, this.color, this.variant);
  @override
  void paint(Canvas canvas, Size size) {
    final burst = ((progress - .25) / .75).clamp(0.0, 1.0);
    if (burst == 0 || burst == 1) return;
    final alpha = math.sin(burst * math.pi) * .75;
    final paint = Paint()
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 16; i++) {
      final baseAngle = i * math.pi * 2 / 16;
      final extent = i.isEven ? 4.0 : 2.0;
      final center = Offset(size.width / 2, 180);
      switch (variant) {
        case _PackParticles.glint:
          final radius = 95 + burst * 55 + (i % 3) * 8;
          final p =
              center +
              Offset(math.cos(baseAngle), math.sin(baseAngle)) * radius;
          paint.color = Color.lerp(
            color,
            const Color(0xffe6b64c),
            .6,
          )!.withValues(alpha: alpha);
          canvas.drawLine(
            p.translate(-extent, 0),
            p.translate(extent, 0),
            paint,
          );
          canvas.drawLine(
            p.translate(0, -extent),
            p.translate(0, extent),
            paint,
          );
        case _PackParticles.ribbon:
          final angle = baseAngle + burst * (i.isEven ? .5 : -.5);
          final radial = Offset(math.cos(angle), math.sin(angle));
          final tangent = Offset(-radial.dy, radial.dx);
          final p = center + radial * (90 + burst * 64 + (i % 3) * 8);
          paint
            ..color = Color.lerp(
              color,
              const Color(0xffabfce4),
              .74,
            )!.withValues(alpha: alpha)
            ..style = PaintingStyle.stroke;
          canvas.drawPath(
            Path()
              ..moveTo(p.dx, p.dy)
              ..relativeQuadraticBezierTo(
                tangent.dx * 9,
                tangent.dy * 9,
                radial.dx * 11 + tangent.dx * 5,
                radial.dy * 11 + tangent.dy * 5,
              ),
            paint,
          );
          paint.style = PaintingStyle.fill;
        case _PackParticles.celestial:
          final angle = baseAngle + burst * 1.1;
          final radius = 77 + burst * 68 + (i % 4) * 9;
          final p =
              center +
              Offset(math.cos(angle) * radius, math.sin(angle) * radius * .82);
          paint.color =
              (i.isEven ? const Color(0xffd4fbf2) : const Color(0xffddd1ff))
                  .withValues(alpha: alpha);
          canvas.drawPath(
            Path()
              ..moveTo(p.dx, p.dy - extent * 1.65)
              ..lineTo(p.dx + extent, p.dy)
              ..lineTo(p.dx, p.dy + extent * 1.65)
              ..lineTo(p.dx - extent, p.dy)
              ..close(),
            paint,
          );
      }
    }
  }

  @override
  bool shouldRepaint(_OpeningSparkles oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.variant != variant;
}
