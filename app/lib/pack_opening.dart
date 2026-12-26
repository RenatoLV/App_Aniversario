import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'cat_character.dart';
import 'pack_props.dart';
import 'pack_styles.dart';

List<Color> packColors(int volume, {bool celestial = false}) => celestial
    ? const [Color(0xff88ebda), Color(0xff405995), Color(0xff272448)]
    : volume == 1
    ? const [Color(0xff14776a), Color(0xff185d84), Color(0xff203563)]
    : const [Color(0xffb8457c), Color(0xff8347b5), Color(0xff382c73)];

/// The printed face stays in 2D: perspective transforms can break glyphs on web.
class PackOpeningStage extends StatelessWidget {
  final Animation<double> animation;
  final int volume;
  final bool opening, celestial;
  final CatKind cat;
  final PackStyle style;

  /// Set when ten wrappers are opened together.
  final MultiPackStyle? multi;

  const PackOpeningStage({
    super.key,
    required this.animation,
    required this.volume,
    required this.opening,
    this.celestial = false,
    this.style = PackStyle.peel,
    this.multi,
    required this.cat,
  });

  @override
  Widget build(BuildContext context) {
    final colors = packColors(volume, celestial: celestial);
    final reduced = MediaQuery.disableAnimationsOf(context);
    final playing = opening && !reduced;
    final edition = celestial ? 'celestial' : 'Momazos';
    final cats = {
      for (final kind in CatKind.values)
        kind: _CatLook(
          kind,
          CatCareScope.outfitOf(context, kind),
          CatCareScope.cleanlinessOf(context, kind),
        ),
    };
    return Semantics(
      image: true,
      excludeSemantics: true,
      label: multi != null && opening
          ? 'Diez sobres $edition volumen ${volume + 1}, abriendo'
          : 'Sobre $edition volumen ${volume + 1}${opening ? ', abriendo' : ''}',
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
                    final t = playing ? animation.value : 0.0;
                    if (playing && multi != null) {
                      return CustomPaint(
                        key: const ValueKey('multi-pack-opening'),
                        painter: _MultiPackPainter(
                          multi!,
                          t,
                          colors,
                          cats[cat]!,
                          cats[CatKind.values.firstWhere((k) => k != cat)]!,
                        ),
                      );
                    }
                    final pose = PackPose.at(style, t);
                    return Stack(
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _PackBackPainter(
                              pose,
                              t,
                              colors,
                              playing ? cats[cat] : null,
                              celestial,
                            ),
                          ),
                        ),
                        Positioned(
                          left: packLeft + pose.shift.dx,
                          top: packTop + pose.shift.dy,
                          width: packWidth,
                          height: packHeight,
                          child: Transform(
                            alignment: Alignment.bottomCenter,
                            transform: Matrix4.rotationZ(pose.lean)
                              ..scaleByDouble(1, pose.squash, 1, 1),
                            child: FittedBox(
                              child: SizedBox(
                                width: 216,
                                height: 270,
                                child: CustomPaint(
                                  foregroundPainter: playing
                                      ? _WrapperLight(t)
                                      : null,
                                  child: face,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: CustomPaint(
                            key: opening
                                ? const ValueKey('pack-opening-cat')
                                : null,
                            painter: _PackFrontPainter(
                              pose,
                              style,
                              t,
                              colors,
                              playing ? cats[cat] : null,
                              celestial,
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

class _CatLook {
  final CatKind kind;
  final CatOutfit outfit;
  final double cleanliness;
  const _CatLook(this.kind, this.outfit, this.cleanliness);

  /// Paints the body at [at]; the forelegs go apart, over whatever they hold.
  void body(
    Canvas canvas,
    Offset at,
    double t, {
    double size = catSize,
    double tilt = 0,
    double gaze = 0,
    double joy = 0,
    double turn = 0,
    bool blink = false,
    bool restingPaws = true,
    Offset stretch = const Offset(1, 1),
  }) {
    canvas.save();
    canvas.translate(at.dx + size / 2, at.dy + size * .9);
    canvas.rotate(tilt);
    canvas.scale(stretch.dx, stretch.dy);
    canvas.translate(-size / 2, -size * .9);
    PackOpeningCatPainter(
      cat: kind,
      outfit: outfit,
      cleanliness: cleanliness,
      progress: t,
      gaze: gaze,
      joy: joy,
      turn: turn,
      blink: blink,
      showRestingPaws: restingPaws,
    ).paint(canvas, Size.square(size));
    canvas.restore();
  }

  void arm(
    Canvas canvas,
    Offset at,
    Offset paw, {
    required bool left,
    double size = catSize,
    double tilt = 0,
    bool pads = false,
  }) {
    final dx = size * (left ? -.15 : .15), dy = -size * .22;
    final shoulder =
        at +
        Offset(size / 2, size * .9) +
        Offset(
          dx * math.cos(tilt) - dy * math.sin(tilt),
          dx * math.sin(tilt) + dy * math.cos(tilt),
        );
    // A paw never stretches further than a cat could.
    final way = paw - shoulder;
    final reach = size * .72;
    paintCatForeleg(
      canvas,
      cat: kind,
      shoulder: shoulder,
      paw: way.distance > reach ? shoulder + way / way.distance * reach : paw,
      size: size,
      pads: pads,
    );
  }
}

void _aura(Canvas canvas, Size size, Color color, double strength) =>
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: strength.clamp(0, 1)),
            color.withValues(alpha: 0),
          ],
          radius: .7,
        ).createShader(Offset.zero & size),
    );

/// Light that escapes through the open mouth of a wrapper.
void _beam(Canvas canvas, Offset from, double width, double tall, double k) {
  if (k <= 0) return;
  final shape = Path()
    ..moveTo(from.dx - width / 2, from.dy)
    ..lineTo(from.dx + width / 2, from.dy)
    ..lineTo(from.dx + width * .85, from.dy - tall)
    ..lineTo(from.dx - width * .85, from.dy - tall)
    ..close();
  canvas.drawPath(
    shape,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [
          const Color(0xfffff0b8).withValues(alpha: .8 * k),
          const Color(0x00fff0b8),
        ],
      ).createShader(shape.getBounds()),
  );
}

/// Bits of foil thrown by the opening. They slow down and fall, turning.
void _foil(
  Canvas canvas,
  Offset from,
  double k,
  List<Color> colors, {
  int count = 22,
  double force = 150,
  int seed = 0,
}) {
  if (k <= 0 || k >= 1) return;
  final paint = Paint();
  for (var i = 0; i < count; i++) {
    final r = ((i * 73 + seed * 31) % 100) / 100;
    final angle =
        -math.pi / 2 + (((i * 47 + seed * 17) % 100) / 100 - .5) * 2.7;
    final go = force * (.45 + r * .75) * easeOut(k);
    final p =
        from +
        Offset(
          math.cos(angle) * go,
          math.sin(angle) * go + 190 * k * k * (.5 + r),
        );
    canvas.save();
    canvas.translate(p.dx, p.dy);
    canvas.rotate(i + k * (5 + r * 7) * (i.isEven ? 1 : -1));
    // Seen edge-on part of the time, like a real flake.
    canvas.scale(1, math.cos(k * 14 + i).abs() * .8 + .2);
    paint.color = [
      const Color(0xffffe8a8),
      colors.first,
      Colors.white,
      colors[1],
    ][i % 4].withValues(alpha: math.min(1, (1 - k) * 2.4));
    canvas.drawRect(
      Rect.fromCenter(center: Offset.zero, width: 4 + r * 6, height: 3 + r * 4),
      paint,
    );
    canvas.restore();
  }
}

void _sparkle(Canvas canvas, Offset at, double r, Color color) =>
    canvas.drawPath(
      Path()
        ..moveTo(at.dx, at.dy - r)
        ..quadraticBezierTo(at.dx, at.dy, at.dx + r, at.dy)
        ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy + r)
        ..quadraticBezierTo(at.dx, at.dy, at.dx - r, at.dy)
        ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy - r),
      Paint()..color = color,
    );

void _hiddenCard(Canvas canvas, Rect rect, List<Color> colors) {
  final shape = RRect.fromRectAndRadius(rect, Radius.circular(rect.width * .1));
  canvas.drawRRect(
    shape,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [const Color(0xffffeab3), colors.first],
      ).createShader(rect),
  );
  canvas.drawRRect(
    shape.deflate(rect.width * .015),
    Paint()
      ..color = const Color(0xfffff6dd)
      ..style = PaintingStyle.stroke
      ..strokeWidth = rect.width * .03,
  );
  paintPackPaw(
    canvas,
    rect.topCenter + Offset(0, rect.width * .42),
    rect.width * .36,
    const Color(0xccffffff),
  );
}

class _PackBackPainter extends CustomPainter {
  final PackPose pose;
  final double t;
  final List<Color> colors;
  final _CatLook? cat;
  final bool celestial;
  const _PackBackPainter(
    this.pose,
    this.t,
    this.colors,
    this.cat,
    this.celestial,
  );

  @override
  void paint(Canvas canvas, Size size) {
    final open = part(t, .5, .66);
    _aura(canvas, size, colors.first, .18 + open * .14);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(170 + pose.shift.dx, 359),
        width: 205,
        height: 13,
      ),
      Paint()..color = const Color(0x22301f44),
    );
    final spare = 1 - part(t, 0, .1);
    if (spare > 0) {
      canvas.save();
      canvas.translate(packLeft + 60, 346);
      canvas.rotate(-.11);
      final rect = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-82, -228, 164, 226),
        const Radius.circular(18),
      );
      canvas.drawRRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            colors: [
              colors.first.withValues(alpha: spare),
              colors.last.withValues(alpha: spare),
            ],
          ).createShader(rect.outerRect),
      );
      canvas.restore();
    }
    if (celestial && t > 0) {
      for (var i = 0; i < 18; i++) {
        final k = (t * 1.4 + i * .055) % 1;
        final a = i * 2.4 + t * 2;
        _sparkle(
          canvas,
          Offset(
            170 + math.cos(a) * (70 + 90 * k),
            190 + math.sin(a) * (80 + 90 * k),
          ),
          (i % 3 + 3) * math.sin(k * math.pi),
          (i.isEven ? const Color(0xff4fd6c4) : const Color(0xff9c86e8))
              .withValues(alpha: .85 * math.sin(k * math.pi)),
        );
      }
    }
    final look = cat;
    if (look != null && !pose.front) {
      look.body(
        canvas,
        pose.cat,
        t,
        tilt: pose.tilt,
        gaze: pose.gaze,
        joy: pose.joy,
        turn: pose.turn,
        blink: pose.blink,
        restingPaws: false,
      );
    }
    if (t <= 0) return;
    final mouth = pose.onPack(packWidth / 2, 4);
    _beam(canvas, mouth, 176, 100, open * (1 - .55 * part(t, .8, 1)));
    if (pose.rise > 0) {
      // The card springs a little above its place and settles.
      final lift = pose.rise + math.sin(pose.rise * math.pi) * .07;
      final sway = math.sin(part(t, .66, 1) * math.pi * 2) * .05;
      canvas.save();
      canvas.translate(mouth.dx, mouth.dy + 146 - lift * 142);
      canvas.rotate(sway);
      _hiddenCard(canvas, const Rect.fromLTWH(-54, -108, 108, 152), colors);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_PackBackPainter old) =>
      old.t != t || old.colors != colors || old.cat != cat;
}

class _PackFrontPainter extends CustomPainter {
  final PackPose pose;
  final PackStyle style;
  final double t;
  final List<Color> colors;
  final _CatLook? cat;
  final bool celestial;
  const _PackFrontPainter(
    this.pose,
    this.style,
    this.t,
    this.colors,
    this.cat,
    this.celestial,
  );

  static final _label = TextPainter(
    text: const TextSpan(
      text: 'SOBRE SORPRESA',
      style: TextStyle(
        fontFamily: 'Nunito',
        color: Color(0xffffe8b1),
        fontSize: 10,
        letterSpacing: 2,
        fontWeight: FontWeight.w700,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  /// The strip between two distances from its left end, y from 0 to 42.
  void _strip(Canvas canvas, double from, double to, double alpha) {
    if (to - from < 1 || alpha <= 0) return;
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(from, -2, to, sealHeight + 2));
    final shape = Path()
      ..moveTo(-2, 4)
      ..quadraticBezierTo(-2, -1, 5, -1)
      ..lineTo(packWidth - 5, -1)
      ..quadraticBezierTo(packWidth + 2, -1, packWidth + 2, 4)
      ..lineTo(packWidth + 2, sealHeight - 5);
    for (var i = 18; i >= 0; i--) {
      shape.lineTo(
        -2 + (packWidth + 4) * i / 18,
        sealHeight - (i.isEven ? 5 : 0),
      );
    }
    shape.close();
    canvas.drawPath(
      shape,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(
              colors.last,
              Colors.white,
              .16,
            )!.withValues(alpha: alpha),
            colors.last.withValues(alpha: alpha),
          ],
        ).createShader(const Rect.fromLTWH(0, 0, packWidth, sealHeight)),
    );
    if (alpha > .5) {
      _label.paint(
        canvas,
        Offset(
          (packWidth - _label.width) / 2,
          (sealHeight - _label.height) / 2 - 2,
        ),
      );
    }
    canvas.restore();
  }

  void _seal(Canvas canvas) {
    final fly = pose.thrown;
    final alpha = 1 - part(fly, .55, 1);
    final origin = pose.onPack(0, 0);
    if (pose.pops) {
      if (pose.tear <= 0) {
        canvas.save();
        canvas.translate(origin.dx, origin.dy);
        canvas.rotate(pose.lean);
        _strip(canvas, 0, packWidth, 1);
        canvas.restore();
        return;
      }
      // Cut in three by the claws, or shot off in one piece.
      final pieces = style == PackStyle.claw ? 3 : 1;
      final width = packWidth / pieces;
      for (var i = 0; i < pieces; i++) {
        final way = pieces == 1 ? .35 : i - 1.0;
        final up = easeOut(fly);
        canvas.save();
        canvas.translate(
          origin.dx + width * (i + .5) + way * 74 * up,
          origin.dy + sealHeight / 2 - 150 * up + 100 * fly * fly,
        );
        canvas.rotate(way * 2.4 * fly + (pieces == 1 ? -1.1 * fly : .5 * fly));
        canvas.translate(-width * (i + .5), -sealHeight / 2);
        _strip(canvas, width * i, width * (i + 1), alpha);
        canvas.restore();
      }
      return;
    }
    final torn = pose.tear * packWidth;
    if (torn < packWidth) {
      canvas.save();
      canvas.translate(origin.dx, origin.dy);
      canvas.rotate(pose.lean);
      _strip(canvas, torn, packWidth, 1);
      canvas.restore();
    }
    if (torn > 0) {
      final hinge = pose.onPack(torn, 12);
      canvas.save();
      canvas.translate(
        hinge.dx + 70 * easeOut(fly),
        hinge.dy - 96 * easeOut(fly) + 60 * fly * fly,
      );
      canvas.rotate(pose.fold + pose.lean + 1.5 * fly);
      canvas.translate(-torn, -12);
      _strip(canvas, 0, torn, alpha);
      canvas.restore();
      if (torn < packWidth) {
        // Light leaks through the part that is already open.
        final from = pose.onPack(4, 2), to = pose.onPack(torn, 2);
        canvas.drawLine(
          from,
          to,
          Paint()
            ..color = const Color(0xfffff3c4)
            ..strokeWidth = 4
            ..strokeCap = StrokeCap.round
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
        );
      }
    }
  }

  void _cat(Canvas canvas) {
    final look = cat;
    if (look == null) return;
    if (pose.front) {
      look.body(
        canvas,
        pose.cat,
        t,
        tilt: pose.tilt,
        gaze: pose.gaze,
        joy: pose.joy,
        turn: pose.turn,
        blink: pose.blink,
        restingPaws: pose.leftPaw == null,
      );
    }
    for (final (paw, left) in [(pose.leftPaw, true), (pose.rightPaw, false)]) {
      if (paw != null) {
        look.arm(canvas, pose.cat, paw, left: left, tilt: pose.tilt);
      }
    }
  }

  void _slashes(Canvas canvas) {
    final k = pose.slash;
    final fade = 1 - part(t, .55, .7);
    if (k <= 0 || fade <= 0) return;
    for (var i = 0; i < 3; i++) {
      final from = Offset(92 + i * 26, 88 + i * 4);
      final to = Offset(214 + i * 26, 214 + i * 10);
      final end = Offset.lerp(from, to, easeOut(k))!;
      final middle = Offset.lerp(from, end, .5)! + const Offset(12, -10);
      final normal =
          Offset(-(end - from).dy, (end - from).dx) /
          math.max(1, (end - from).distance);
      final shape = Path()
        ..moveTo(from.dx, from.dy)
        ..quadraticBezierTo(
          middle.dx + normal.dx * 5,
          middle.dy + normal.dy * 5,
          end.dx,
          end.dy,
        )
        ..quadraticBezierTo(
          middle.dx - normal.dx * 5,
          middle.dy - normal.dy * 5,
          from.dx,
          from.dy,
        );
      canvas.drawPath(
        shape,
        Paint()
          ..color = colors.first.withValues(alpha: .8 * fade)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      canvas.drawPath(
        shape,
        Paint()..color = const Color(0xfffffbe6).withValues(alpha: fade),
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    _seal(canvas);
    if (t <= 0) return;
    if (style == PackStyle.claw) _slashes(canvas);
    paintPackProp(canvas, style, pose, t, colors, front: false);
    _cat(canvas);
    paintPackProp(canvas, style, pose, t, colors, front: true);
    final burst = switch (style) {
      PackStyle.peel => .56,
      PackStyle.bite => .56,
      PackStyle.rope ||
      PackStyle.dig ||
      PackStyle.ribbon ||
      PackStyle.scissors ||
      PackStyle.skate => .56,
      _ => .51,
    };
    _foil(
      canvas,
      pose.onPack(packWidth / 2, 8),
      part(t, burst, burst + .42),
      colors,
      count: celestial ? 34 : 24,
      seed: style.index,
    );
    // Small effort marks while the cat pulls or shakes.
    if (t > .3 &&
        t < .5 &&
        const {
          PackStyle.peel,
          PackStyle.bite,
          PackStyle.shake,
          PackStyle.rope,
          PackStyle.dig,
        }.contains(style)) {
      final ink = Paint()
        ..color = const Color(0xffd9a441)
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 3; i++) {
        final a = -math.pi * (.62 + i * .13);
        final from = pose.cat + const Offset(62, 58);
        final way = Offset(math.cos(a), math.sin(a));
        final r = 62 + 3 * math.sin(t * 90 + i);
        canvas.drawLine(from + way * r, from + way * (r + 8), ink);
      }
    }
    final twinkle = part(t, .7, 1);
    if (twinkle > 0) {
      for (var i = 0; i < 7; i++) {
        final k = part(twinkle, i * .07, i * .07 + .55);
        _sparkle(
          canvas,
          pose.onPack(packWidth / 2, 0) +
              Offset((i - 3) * 27.0, -34 - ((i * 37) % 60)),
          9 * math.sin(k * math.pi),
          const Color(0xffffe08a),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_PackFrontPainter old) =>
      old.t != t ||
      old.style != style ||
      old.colors != colors ||
      old.cat != cat;
}

class _MultiPackPainter extends CustomPainter {
  final MultiPackStyle style;
  final double t;
  final List<Color> colors;
  final _CatLook opener, friend;
  const _MultiPackPainter(
    this.style,
    this.t,
    this.colors,
    this.opener,
    this.friend,
  );

  static const _size = Size(56, 78);

  void _pack(Canvas canvas, MiniPack p) {
    if (p.scale <= 0) return;
    canvas.save();
    canvas.translate(p.at.dx, p.at.dy);
    canvas.rotate(p.angle);
    // Once empty, the wrapper drops away.
    canvas.translate(0, 26 * p.gather);
    canvas.scale(p.scale * (1 - p.gather));
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: _size.width,
      height: _size.height,
    );
    if (p.open > 0) {
      _beam(canvas, rect.topCenter, 46, 34, p.open);
    }
    if (p.open > 0 && p.gather == 0) {
      _hiddenCard(
        canvas,
        Rect.fromLTWH(-21, rect.top + 6 - 30 * p.open, 42, 60),
        colors,
      );
    }
    final body = RRect.fromRectAndRadius(rect, const Radius.circular(8));
    canvas.drawRRect(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(rect),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..color = const Color(0xfff7dfab)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    paintPackPaw(canvas, const Offset(0, 9), 27, const Color(0xffffedc6));
    if (p.open < 1) {
      canvas.save();
      canvas.translate(28 * p.open, rect.top - 24 * p.open);
      canvas.rotate(p.open * 1.2);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-29, -1, 58, 15),
          const Radius.circular(4),
        ),
        Paint()..color = colors.last.withValues(alpha: 1 - p.open),
      );
      canvas.restore();
    }
    canvas.restore();
  }

  /// The card on its way from the wrapper to the deck.
  void _flying(Canvas canvas, MiniPack p, int i) {
    if (p.gather <= 0) return;
    final from =
        p.at + Offset(math.sin(p.angle), -math.cos(p.angle)) * 33 * p.scale;
    final at = hopTo(
      from,
      MiniPack.deck + Offset((i - 4.5) * .8, (4.5 - i) * 1.4),
      p.gather,
      24,
    );
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(mix(p.angle, (i % 3 - 1) * .05, p.gather));
    canvas.scale(mix(p.scale, 2, p.gather));
    _hiddenCard(canvas, const Rect.fromLTWH(-21, -30, 42, 60), colors);
    canvas.restore();
  }

  void _giftBox(Canvas canvas, {required bool lid}) {
    final shake =
        math.sin(part(t, .12, .35) * math.pi * 12) *
        3.5 *
        part(t, .12, .35) *
        (t < .36 ? 1 : 0);
    canvas.save();
    canvas.translate(170 + shake, 354);
    canvas.rotate(shake * .012);
    const box = Rect.fromLTWH(-68, -92, 136, 90);
    if (!lid) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(8)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [colors.first, colors[1]],
          ).createShader(box),
      );
      canvas.drawRect(
        const Rect.fromLTWH(-10, -92, 20, 90),
        Paint()..color = const Color(0xffffe3a0),
      );
    } else {
      final fly = part(t, .36, .7);
      canvas.translate(-230 * fly, -96 - 150 * easeOut(fly) + 190 * fly * fly);
      canvas.rotate(-2.2 * fly);
      final fade = 1 - part(fly, .7, 1);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-75, -18, 150, 26),
          const Radius.circular(7),
        ),
        Paint()..color = colors[1].withValues(alpha: fade),
      );
      final gold = Paint()
        ..color = const Color(0xffffe3a0).withValues(alpha: fade);
      canvas.drawRect(const Rect.fromLTWH(-10, -18, 20, 26), gold);
      for (final s in [-1.0, 1.0]) {
        canvas.save();
        canvas.translate(s * 13, -25);
        canvas.rotate(s * .5);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 27, height: 15),
          gold,
        );
        canvas.restore();
      }
    }
    canvas.restore();
  }

  static Paint _line(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = width;

  void _track(Canvas canvas) {
    for (var x = 6.0; x < 340; x += 24) {
      canvas.drawLine(
        Offset(x, 360),
        Offset(x + 9, 360),
        _line(const Color(0xffa9794f), 6),
      );
    }
    canvas.drawLine(
      const Offset(0, 355),
      const Offset(340, 355),
      _line(const Color(0xff7c8aa0), 3),
    );
  }

  void _wheel(Canvas canvas, Offset at, double r) {
    canvas.drawCircle(at, r, Paint()..color = const Color(0xff3a3350));
    canvas.drawCircle(at, r * .55, Paint()..color = const Color(0xffffd36b));
    final a = at.dx / r;
    canvas.drawLine(
      at - Offset(math.cos(a), math.sin(a)) * r * .8,
      at + Offset(math.cos(a), math.sin(a)) * r * .8,
      _line(const Color(0xff3a3350), 2),
    );
  }

  /// An open car, by the middle of its floor.
  void _car(Canvas canvas, Offset at, int i) {
    final body = Rect.fromCenter(
      center: at - const Offset(0, 6),
      width: 54,
      height: 30,
    );
    final color = const [
      Color(0xffff7a8f),
      Color(0xff52b8d9),
      Color(0xffffc34d),
      Color(0xff7ccf83),
      Color(0xffa98bea),
    ][i];
    canvas.drawLine(
      at + const Offset(27, 4),
      at + const Offset(35, 4),
      _line(const Color(0xff3a3350), 4),
    );
    final shape = RRect.fromRectAndRadius(body, const Radius.circular(7));
    canvas.drawRRect(shape, Paint()..color = color);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(body.left, body.top, body.width, 9),
        const Radius.circular(5),
      ),
      Paint()..color = const Color(0x55ffffff),
    );
    canvas.drawRRect(shape, _line(const Color(0xff3a3350), 2));
    for (final x in const [-16.0, 16.0]) {
      _wheel(canvas, at + Offset(x, 11), 8);
    }
  }

  void _engine(Canvas canvas, Offset at) {
    final red = Paint()..color = const Color(0xffe2506c);
    final ink = _line(const Color(0xff3a3350), 2.2);
    final boiler = RRect.fromRectAndCorners(
      Rect.fromLTWH(at.dx - 24, at.dy - 38, 62, 44),
      topRight: const Radius.circular(20),
      bottomRight: const Radius.circular(8),
    );
    final cab = RRect.fromRectAndRadius(
      Rect.fromLTWH(at.dx - 48, at.dy - 46, 40, 52),
      const Radius.circular(8),
    );
    final chimney = Path()
      ..moveTo(at.dx + 12, at.dy - 38)
      ..lineTo(at.dx + 8, at.dy - 62)
      ..lineTo(at.dx + 30, at.dy - 62)
      ..lineTo(at.dx + 26, at.dy - 38)
      ..close();
    canvas.drawPath(chimney, Paint()..color = const Color(0xff3f86ad));
    canvas.drawPath(chimney, ink);
    canvas.drawRRect(boiler, red);
    canvas.drawRRect(boiler, ink);
    canvas.drawRRect(cab, Paint()..color = const Color(0xffffc34d));
    canvas.drawRRect(cab, ink);
    canvas.drawCircle(
      at + const Offset(37, -18),
      7,
      Paint()..color = const Color(0xfffff3c4),
    );
    canvas.drawCircle(at + const Offset(37, -18), 7, ink);
    for (final (x, r) in const [(-32.0, 11.0), (-4.0, 9.0), (22.0, 9.0)]) {
      _wheel(canvas, at + Offset(x, 19 - r), r);
    }
    // Steam shaped like paws, while it moves.
    for (var i = 0; i < 4; i++) {
      final k = (t * 7 + i / 4) % 1;
      paintPackPaw(
        canvas,
        at + Offset(19 - 60 * k, -70 - 46 * k),
        10 + 18 * k,
        Colors.white.withValues(alpha: .8 * (1 - k)),
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    _aura(canvas, size, colors.first, .18 + .2 * part(t, .45, .8));
    final joy = part(t, .78, 1);
    final packs = [for (var i = 0; i < 10; i++) MiniPack.pose(style, i, t)];
    final step = t * math.pi * 22;
    switch (style) {
      case MultiPackStyle.rain:
        for (final p in packs) {
          _pack(canvas, p);
        }
        // Runs under the wrappers and taps each column as it passes.
        final run = part(t, .4, .76);
        final x = mix(-120, 222, run);
        final running = run > 0 && run < 1;
        final at = Offset(x, 238 - (running ? math.sin(step).abs() * 15 : 0));
        final peek = backOut(part(t, .06, .22)) * (1 - part(t, .34, .42));
        friend.body(
          canvas,
          Offset(mix(-120, -2, math.max(peek, easeOut(part(t, .62, .8)))), 238),
          t,
          gaze: .9,
          turn: .25,
          joy: joy,
        );
        opener.body(
          canvas,
          at,
          t,
          tilt: running ? .08 + math.sin(step) * .05 : 0,
          gaze: running ? .6 : -.8,
          turn: running ? .5 : -.25,
          joy: joy,
          restingPaws: !running,
        );
        if (running) {
          opener.arm(
            canvas,
            at,
            at + Offset(36 + math.sin(step) * 12, 112),
            left: true,
          );
          opener.arm(
            canvas,
            at,
            at + Offset(96, 24 + math.sin(step) * 8),
            left: false,
            pads: true,
          );
        }
      case MultiPackStyle.fan:
        final come = easeOut(part(t, 0, .16));
        final left = Offset(mix(-130, -8, come), 240);
        final right = Offset(mix(346, 224, come), 240);
        final cheer = math.sin(part(t, .74, .9) * math.pi) * 16;
        final hold = t < .74 && come > .6;
        for (final (look, at, isLeft) in [
          (opener, left, true),
          (friend, right, false),
        ]) {
          look.body(
            canvas,
            at - Offset(0, cheer),
            t,
            gaze: isLeft ? .9 : -.9,
            turn: isLeft ? .3 : -.3,
            joy: joy,
          );
        }
        for (final p in packs) {
          _pack(canvas, p);
        }
        if (hold) {
          opener.arm(
            canvas,
            left,
            Offset(142, 276 + math.sin(t * 40) * 2),
            left: false,
          );
          friend.arm(
            canvas,
            right,
            Offset(198, 276 - math.sin(t * 40) * 2),
            left: true,
          );
        }
      case MultiPackStyle.tower:
        final come = easeOut(part(t, .06, .22));
        final push = math.sin(part(t, .34, .5) * math.pi);
        final at = Offset(mix(-130, -26, come) + push * 14, 238);
        friend.body(
          canvas,
          Offset(
            222,
            mix(380, 238, easeOut(part(t, .1, .24))) -
                math.sin(part(t, .44, .56) * math.pi) * 34,
          ),
          t,
          gaze: -.9,
          turn: -.3,
          joy: joy,
          blink: t > .42 && t < .5,
        );
        opener.body(
          canvas,
          at,
          t,
          tilt: push * .1,
          gaze: .9,
          turn: .3,
          joy: joy,
          restingPaws: push == 0,
        );
        for (final p in packs) {
          _pack(canvas, p);
        }
        if (push > 0) {
          opener.arm(canvas, at, at + const Offset(44, 113), left: true);
          opener.arm(
            canvas,
            at,
            at + Offset(mix(84, 142, push), mix(108, 52, push)),
            left: false,
            pads: true,
          );
        }
      case MultiPackStyle.wheel:
        final spin = part(t, .1, .78);
        // Sits down when the deck needs the middle.
        final at = Offset(
          108,
          mix(122, 236, smooth(part(t, .82, .92))) -
              math.sin(spin * math.pi * 5).abs() * 10,
        );
        final look = math.sin(t * 2 + easeIn(spin) * 11);
        opener.body(
          canvas,
          at,
          t,
          gaze: look,
          turn: look * .45,
          joy: joy,
          restingPaws: spin == 0 || spin == 1,
        );
        if (spin > 0 && spin < 1) {
          opener.arm(
            canvas,
            at,
            at + Offset(16, 40 + 14 * look),
            left: true,
            pads: true,
          );
          opener.arm(
            canvas,
            at,
            at + Offset(108, 40 - 14 * look),
            left: false,
            pads: true,
          );
        }
        for (final p in packs) {
          _pack(canvas, p);
        }
      case MultiPackStyle.box:
        final pop = backOut(part(t, .36, .5));
        final at = Offset(108, mix(272, 200, pop));
        final come = easeOut(part(t, .04, .18));
        friend.body(
          canvas,
          Offset(
            mix(-130, -14, come),
            238 - math.sin(part(t, .36, .48) * math.pi) * 26,
          ),
          t,
          gaze: .9,
          turn: .3,
          joy: joy,
        );
        if (t > .36) {
          opener.body(
            canvas,
            at,
            t,
            joy: joy,
            tilt: math.sin(t * 24) * .04,
            restingPaws: false,
          );
        }
        _giftBox(canvas, lid: false);
        if (t > .36) {
          opener.arm(canvas, at, const Offset(136, 264), left: true);
          opener.arm(canvas, at, const Offset(204, 264), left: false);
        }
        for (final p in packs) {
          _pack(canvas, p);
        }
        _giftBox(canvas, lid: true);
        _foil(
          canvas,
          const Offset(170, 262),
          part(t, .36, .8),
          colors,
          force: 190,
          count: 26,
        );
      case MultiPackStyle.train:
        final x = trainAt(t);
        final rolling = t < .36 || t > .62;
        final step = rolling ? math.sin(t * math.pi * 34) * 1.6 : 0.0;
        // Both ride: one drives, the other waves from the last car.
        final jump = math.sin(part(t, .36, .5) * math.pi) * 22;
        friend.body(
          canvas,
          Offset(x - 352, 214 - jump),
          t,
          size: 92,
          gaze: .8,
          turn: .25,
          joy: joy,
        );
        _track(canvas);
        for (var car = 4; car >= 0; car--) {
          _car(canvas, Offset(x - 74 - car * 62, 336 + step), car);
        }
        for (final p in packs) {
          if (p.at.dy > 200) _pack(canvas, p);
        }
        final seat = Offset(x - 66, 196 + step - jump);
        opener.body(
          canvas,
          seat,
          t,
          size: 100,
          gaze: .9,
          turn: .3,
          joy: math.max(joy, .3),
          tilt: rolling ? .04 : -.06,
          restingPaws: false,
        );
        _engine(canvas, Offset(x, 336 + step));
        opener.arm(
          canvas,
          seat,
          seat + Offset(86, 74 + step * 3),
          left: false,
          size: 100,
        );
        for (final p in packs) {
          if (p.at.dy <= 200) _pack(canvas, p);
        }
      case MultiPackStyle.juggle:
        final come = easeOut(part(t, 0, .14));
        final busy = t > .12 && t < .84;
        final beat = math.sin(t * math.pi * 14);
        final at = Offset(108, mix(390, 236, come) - beat.abs() * 5);
        final clap = math.sin(part(t, .5, .9) * math.pi * 6).abs();
        friend.body(
          canvas,
          Offset(mix(346, 236, easeOut(part(t, .1, .26))), 246 - clap * 10),
          t,
          size: 108,
          gaze: -.8,
          turn: -.3,
          joy: math.max(joy, clap * .6),
        );
        for (var i = 0; i < 10; i += 2) {
          _pack(canvas, packs[i]);
        }
        opener.body(
          canvas,
          at,
          t,
          gaze: beat * .8,
          turn: beat * .2,
          tilt: beat * .05,
          joy: math.max(joy, .3),
          restingPaws: !busy,
        );
        for (var i = 1; i < 10; i += 2) {
          _pack(canvas, packs[i]);
        }
        if (busy) {
          opener.arm(
            canvas,
            at,
            at + Offset(6, 40 - beat * 22),
            left: true,
            pads: true,
          );
          opener.arm(
            canvas,
            at,
            at + Offset(118, 40 + beat * 22),
            left: false,
            pads: true,
          );
        }
    }
    for (var i = 0; i < 10; i++) {
      final start = MiniPack.openAt(style, i);
      _foil(
        canvas,
        packs[i].at - const Offset(0, 34),
        part(t, start, start + .24),
        colors,
        count: 7,
        force: 54,
        seed: i,
      );
    }
    final light = part(t, .86, 1);
    if (light <= 0) return;
    final halo = Rect.fromCircle(
      center: MiniPack.deck,
      radius: 60 + 90 * light,
    );
    canvas.drawCircle(
      halo.center,
      halo.width / 2,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xffffe9a3).withValues(alpha: .9 * light),
            const Color(0x00ffe9a3),
          ],
        ).createShader(halo),
    );
    for (var i = 0; i < 10; i++) {
      _flying(canvas, packs[i], i);
    }
  }

  @override
  bool shouldRepaint(_MultiPackPainter old) => old.t != t || old.style != style;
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
  void paint(Canvas canvas, Size size) =>
      paintPackPaw(canvas, size.center(Offset.zero), size.width, color);

  @override
  bool shouldRepaint(_PawPainter oldDelegate) => oldDelegate.color != color;
}

void paintPackPaw(Canvas canvas, Offset center, double size, Color color) {
  canvas.save();
  canvas.translate(center.dx - size / 2, center.dy - size / 2);
  canvas.scale(size / 64);
  final paint = Paint()..color = color;
  for (final oval in const [
    Rect.fromLTWH(3, 18, 13, 19),
    Rect.fromLTWH(17, 5, 13, 21),
    Rect.fromLTWH(34, 5, 13, 21),
    Rect.fromLTWH(48, 18, 13, 19),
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
