import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'house_day_cycle.dart';
import 'patio_weather.dart';

class PatioDoorPainter extends CustomPainter {
  const PatioDoorPainter({
    this.light = const HouseLight(1, 0, HousePeriod.day),
    this.conditions,
    this.phase = 0,
    this.cloudPhase = 0,
  });
  final HouseLight light;
  final PatioConditions? conditions;
  final double phase;
  final double cloudPhase;

  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 80, size.height / 120);
    final sky = conditions?.sky ?? PatioSky.clear;
    final wet = sky == PatioSky.rain || sky == PatioSky.storm;
    final cloudy = sky != PatioSky.clear;
    final haze = conditions?.code == 1
        ? .15
        : conditions?.code == 2
        ? .25
        : .38;
    final skyTop = cloudy
        ? Color.lerp(light.skyTop, const Color(0xff6c7f8b), haze)!
        : light.skyTop;

    // Ambient wall shadow so the casing sits flush in the wall.
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-1.5, 0.5, 83, 118.5),
        const Radius.circular(10),
      ),
      Paint()..color = Color.lerp(const Color(0x1e382418), const Color(0x36070914), light.night)!,
    );

    // Molded wooden door casing adapted to room lighting.
    final trimLight = light.tint(
      const Color(0xffcfb088),
      const Color(0xff6f5c52),
      const Color(0xffcfa27a),
    );
    final trimDark = light.tint(
      const Color(0xffa9845c),
      const Color(0xff4e3e39),
      const Color(0xffa67a54),
    );
    final frame = RRect.fromRectAndRadius(
      const Rect.fromLTWH(1, 1, 78, 117),
      const Radius.circular(9),
    );
    c.drawRRect(
      frame,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [trimLight, trimDark],
        ).createShader(const Rect.fromLTWH(1, 1, 78, 117)),
    );
    c.drawRRect(
      frame,
      Paint()
        ..color = Colors.white.withValues(alpha: .16 * light.daylight + .05)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );

    // Subtle plinth blocks at both bottom jambs joining the room baseboard.
    for (final px in [1.0, 72.0]) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(px, 108, 7, 10),
          const Radius.circular(1.5),
        ),
        Paint()..color = trimDark,
      );
    }

    // Inner recessed door leaf.
    final leafTop = light.tint(
      const Color(0xff7fa28a),
      const Color(0xff3e5950),
      const Color(0xff778c77),
    );
    final leafBottom = light.tint(
      const Color(0xff49715b),
      const Color(0xff263a37),
      const Color(0xff445d4f),
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(7, 7, 66, 108),
        const Radius.circular(5),
      ),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [leafTop, leafBottom],
        ).createShader(const Rect.fromLTWH(7, 7, 66, 108)),
    );

    // Transom plaque space at top rail (y = 8..18) + arched glass below.
    final glass = RRect.fromRectAndRadius(
      const Rect.fromLTWH(15, 20, 50, 48),
      const Radius.circular(15),
    );
    c.drawRRect(
      glass,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [skyTop, light.skyBottom],
        ).createShader(const Rect.fromLTWH(15, 20, 50, 48)),
    );
    c.save();
    c.clipRRect(glass);

    // Night stars & crescent moon / day sun inside the door glass.
    if (light.night > .05) {
      for (var i = 0; i < 6; i++) {
        final twinkle = .55 + .45 * math.sin(phase * math.pi * 2 + i * 1.9).abs();
        c.drawCircle(
          Offset(21 + (i * 11 % 38).toDouble(), 24 + (i * 7 % 20).toDouble()),
          .9,
          Paint()
            ..color = const Color(
              0xffffefc5,
            ).withValues(alpha: light.night * twinkle * (cloudy ? .2 : .85)),
        );
      }
      c.drawCircle(
        const Offset(50, 31),
        6.5,
        Paint()..color = const Color(0xffffefd0).withValues(alpha: light.night),
      );
      c.drawCircle(
        const Offset(53, 29),
        5.8,
        Paint()..color = skyTop.withValues(alpha: light.night),
      );
    }
    if (light.daylight > .05) {
      c.drawCircle(
        Offset(50, 31 + light.warmth * 7),
        6.5,
        Paint()
          ..color = const Color(
            0xffffe4a3,
          ).withValues(alpha: light.daylight * (cloudy ? .45 : 1)),
      );
    }

    // Mini clouds drifting across the door glass.
    for (var i = 0; i < (cloudy ? 3 : 2); i++) {
      final cx = 15 + ((i * 23 + cloudPhase * 120) % 62) - 6;
      final cy = 28 + i * 7.0;
      c.drawOval(
        Rect.fromCenter(center: Offset(cx, cy), width: 16, height: 6),
        Paint()
          ..color = light
              .tint(const Color(0xfff4f7f2), const Color(0xff77809a))
              .withValues(alpha: cloudy ? .75 : .55),
      );
    }

    // Patio lawn visible through the lower pane.
    c.drawOval(
      const Rect.fromLTWH(2, 49, 78, 34),
      Paint()
        ..color = light.tint(
          const Color(0xff80ba76),
          const Color(0xff2c5243),
          const Color(0xffa79367),
        ),
    );

    if (sky == PatioSky.fog) {
      c.drawRect(
        const Rect.fromLTWH(15, 38, 50, 28),
        Paint()..color = const Color(0x66b2c7cc),
      );
    }
    if (wet || sky == PatioSky.snow) {
      for (var i = 0; i < 8; i++) {
        final rx = 17 + ((i * 13 + phase * 22) % 46);
        final ry = 21 + ((i * 17 + phase * (wet ? 84 : 28)) % 46);
        final rp = Paint()
          ..color = const Color(0xffd7eff4).withValues(alpha: wet ? .6 : .85)
          ..strokeWidth = 1.0;
        if (wet) {
          c.drawLine(Offset(rx, ry), Offset(rx - 2, ry + 5), rp);
        } else {
          c.drawCircle(Offset(rx, ry), 1.1, rp);
        }
      }
    }

    // Subtle glass sheen reflection.
    c.drawLine(
      const Offset(21, 24),
      const Offset(29, 36),
      Paint()
        ..color = Colors.white.withValues(alpha: .22)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
    c.restore();

    // Window muntin bars.
    c.drawLine(
      const Offset(40, 20),
      const Offset(40, 68),
      Paint()
        ..color = const Color(0xffe9dec2)
        ..strokeWidth = 2.6,
    );
    c.drawLine(
      const Offset(15, 44),
      const Offset(65, 44),
      Paint()
        ..color = const Color(0xffe9dec2)
        ..strokeWidth = 2.6,
    );
    c.drawRRect(
      glass,
      Paint()
        ..color = trimDark.withValues(alpha: .55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );

    // Lower wooden recessed panel + brass handle.
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(16, 77, 48, 28),
        const Radius.circular(4),
      ),
      Paint()..color = leafBottom.withValues(alpha: .85),
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(19, 80, 42, 22),
        const Radius.circular(3),
      ),
      Paint()
        ..color = Colors.white.withValues(alpha: .08)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    c.drawCircle(
      const Offset(64, 74),
      3.8,
      Paint()..color = const Color(0xfff6d489),
    );
    c.drawCircle(
      const Offset(63.2, 73.2),
      1.2,
      Paint()..color = Colors.white.withValues(alpha: .55),
    );

    // The threshold meets the wall/floor seam instead of floating above it.
    c.drawRect(
      const Rect.fromLTWH(0, 115, 80, 5),
      Paint()..color = trimDark,
    );
    c.drawLine(
      const Offset(3, 116),
      const Offset(77, 116),
      Paint()
        ..color = const Color(0xfff1d2a1).withValues(alpha: .7 + .3 * light.daylight)
        ..strokeWidth = 1.5,
    );
    c.drawLine(
      const Offset(0, 120),
      const Offset(80, 120),
      Paint()
        ..color = const Color(0x55312424)
        ..strokeWidth = 2,
    );
    c.restore();
  }

  @override
  bool shouldRepaint(covariant PatioDoorPainter old) =>
      old.light != light ||
      old.conditions != conditions ||
      old.phase != phase ||
      old.cloudPhase != cloudPhase;
}

class PatioBackdrop extends CustomPainter {
  PatioBackdrop({
    required this.light,
    this.conditions,
    this.phase = 0,
    this.cloudPhase = 0,
    this.field = false,
    super.repaint,
  });
  final HouseLight light;
  final PatioConditions? conditions;
  final double phase;
  final double cloudPhase;

  /// Wrap only after the entire cloud has left the 400-unit-wide viewport.
  static double cloudX(int index, double progress) =>
      ((index * 103 + progress * 480) % 480) - 40;
  final bool field;

  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 400, size.height / 580);
    final sky = conditions?.sky ?? PatioSky.clear;
    final wet = sky == PatioSky.rain || sky == PatioSky.storm;
    final storm = sky == PatioSky.storm;
    final cloudy = sky != PatioSky.clear;
    final haze = conditions?.code == 1
        ? .15
        : conditions?.code == 2
        ? .25
        : storm
        ? .55
        : .38;
    final top = cloudy
        ? Color.lerp(
            light.skyTop,
            storm ? const Color(0xff394657) : const Color(0xff6c7f8b),
            haze,
          )!
        : light.skyTop;
    final bottomSky = cloudy
        ? Color.lerp(
            light.skyBottom,
            storm ? const Color(0xff5e6d7d) : const Color(0xffa7b9c2),
            haze * .7,
          )!
        : light.skyBottom;

    const bounds = Rect.fromLTWH(0, 0, 400, 580);
    c.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottomSky],
        ).createShader(const Rect.fromLTWH(0, 0, 400, 220)),
    );

    // Subtle lightning sky glow during storms.
    final stormFlash = storm
        ? math.max(0.0, (math.sin(phase * math.pi * 4 - .4) - .90) / .10)
        : 0.0;
    if (stormFlash > 0) {
      c.drawRect(
        const Rect.fromLTWH(0, 0, 400, 230),
        Paint()..color = const Color(0xffdbe9ff).withValues(alpha: stormFlash * .28),
      );
      final bolt = Path()
        ..moveTo(92, 16)
        ..lineTo(82, 46)
        ..lineTo(94, 48)
        ..lineTo(79, 86);
      c.drawPath(
        bolt,
        Paint()
          ..color = const Color(0xfff4f8ff).withValues(alpha: stormFlash * .75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // Night stars + periodic shooting star.
    if (light.night > .03) {
      for (var i = 0; i < 28; i++) {
        final twinkle = i % 4 == 0
            ? 1.0
            : .45 + .55 * math.sin(phase * math.pi * 2 * (1 + i % 2) + i * 1.7).abs();
        final pt = Offset(
          15 + (i * 67 % 370).toDouble(),
          12 + (i * 43 % 112).toDouble(),
        );
        final starAlpha = light.night * twinkle * (cloudy ? .16 : .92);
        c.drawCircle(
          pt,
          i % 3 == 0 ? 1.8 : 1.1,
          Paint()..color = const Color(0xffffefc5).withValues(alpha: starAlpha),
        );
        if (i % 5 == 0 && !cloudy && twinkle > .82) {
          c.drawLine(
            pt - const Offset(3.5, 0),
            pt + const Offset(3.5, 0),
            Paint()
              ..color = const Color(0xfffff8e6).withValues(alpha: starAlpha * .7)
              ..strokeWidth = .7,
          );
          c.drawLine(
            pt - const Offset(0, 3.5),
            pt + const Offset(0, 3.5),
            Paint()
              ..color = const Color(0xfffff8e6).withValues(alpha: starAlpha * .7)
              ..strokeWidth = .7,
          );
        }
      }
      if (!cloudy && phase > .18 && phase < .46) {
        final sp = (phase - .18) / .28;
        final sx = 46 + sp * 115;
        final sy = 22 + sp * 42;
        final fade = math.sin(sp * math.pi);
        c.drawLine(
          Offset(sx - 24, sy - 9),
          Offset(sx, sy),
          Paint()
            ..shader = LinearGradient(
              colors: [
                Colors.transparent,
                const Color(0xfffff2cc).withValues(alpha: light.night * fade * .85),
              ],
            ).createShader(Rect.fromPoints(Offset(sx - 24, sy - 9), Offset(sx, sy)))
            ..strokeWidth = 1.8
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    // Sun with warm dawn/dusk rays + Crescent moon with atmospheric halo.
    final sun = Offset(310, 56 + light.warmth * 44);
    if (light.daylight > .02) {
      c.drawCircle(
        sun,
        52,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Color.lerp(
                const Color(0xffffdf8c),
                const Color(0xffffa06b),
                light.warmth,
              )!
                  .withValues(alpha: light.daylight * (cloudy ? .14 : .32)),
              Colors.transparent,
            ],
          ).createShader(Rect.fromCircle(center: sun, radius: 52)),
      );
      c.drawCircle(
        sun,
        22,
        Paint()
          ..color = Color.lerp(
            const Color(0xffffe4a3),
            const Color(0xffffc07b),
            light.warmth * .7,
          )!
              .withValues(alpha: light.daylight * (cloudy ? .38 : 1)),
      );
    }
    if (light.night > .02) {
      const moonCenter = Offset(314, 55);
      c.drawCircle(
        moonCenter,
        40,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xfffff3d6).withValues(alpha: light.night * (cloudy ? .1 : .24)),
              Colors.transparent,
            ],
          ).createShader(Rect.fromCircle(center: moonCenter, radius: 40)),
      );
      c.drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addOval(Rect.fromCircle(center: moonCenter, radius: 18)),
          Path()..addOval(Rect.fromCircle(center: const Offset(322, 49), radius: 16.5)),
        ),
        Paint()
          ..color = const Color(0xffffefd0).withValues(
            alpha: light.night * (cloudy ? .52 : 1),
          ),
      );
    }

    // Distant soft wisps + main puffy layered clouds (preserving cloudX contract).
    final cloudBase = Color.lerp(
      light.tint(const Color(0xfff5f7f0), const Color(0xff778099)),
      const Color(0xffffceb4),
      light.warmth * .35,
    )!;
    final cloudShadow = light.tint(
      const Color(0xffdce5e6),
      const Color(0xff525b73),
      const Color(0xffcfa09d),
    );
    for (var i = 0; i < (cloudy ? 6 : 3); i++) {
      final x = cloudX(i, cloudPhase);
      final y = 35 + (i * 27 % 67).toDouble();
      final bodyPaint = Paint()
        ..color = cloudBase.withValues(alpha: cloudy ? .82 : .60);
      final bellyPaint = Paint()
        ..color = cloudShadow.withValues(alpha: cloudy ? .55 : .28);
      c.drawOval(
        Rect.fromCenter(center: Offset(x, y + 3), width: 70, height: 18),
        bellyPaint,
      );
      c.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: 74, height: 21),
        bodyPaint,
      );
      c.drawCircle(Offset(x - 13, y - 6), 15, bodyPaint);
      c.drawCircle(Offset(x + 9, y - 9), 19, bodyPaint);
    }

    c.save();
    if (field) c.translate(0, -80);

    // Distant misty mountain range behind farHill for depth.
    final mistyRange = Path()
      ..moveTo(0, 152)
      ..quadraticBezierTo(70, 92, 165, 138)
      ..quadraticBezierTo(265, 86, 355, 134)
      ..lineTo(400, 122)
      ..lineTo(400, 220)
      ..lineTo(0, 220)
      ..close();
    c.drawPath(
      mistyRange,
      Paint()
        ..color = light.tint(
          const Color(0xffa7cbbe),
          const Color(0xff2a3b47),
          const Color(0xffb48e98),
        ),
    );

    final farHill = Path()
      ..moveTo(0, 170)
      ..quadraticBezierTo(100, 95, 240, 165)
      ..quadraticBezierTo(340, 110, 400, 153)
      ..lineTo(400, 240)
      ..lineTo(0, 240)
      ..close();
    c.drawPath(
      farHill,
      Paint()
        ..color = light.tint(const Color(0xff8cb798), const Color(0xff354f54)),
    );

    // Trees swaying with wind speed.
    final windAmp = (conditions?.wind ?? 6).clamp(2, 24);
    for (final x in [22.0, 365.0]) {
      final sway = math.sin(phase * math.pi * 2 + x) * windAmp * .13;
      c.drawLine(
        Offset(x, 190),
        Offset(x + sway, 120),
        Paint()
          ..color = light.tint(const Color(0xff886b4e), const Color(0xff45403b))
          ..strokeWidth = 12,
      );
      for (var j = 0; j < 3; j++) {
        c.drawOval(
          Rect.fromCenter(
            center: Offset(x + sway + (j - 1) * 13, 110 + j % 2 * 16),
            width: 66,
            height: 65,
          ),
          Paint()
            ..color = light.tint(
              Color.lerp(
                const Color(0xff689b68),
                const Color(0xff91b775),
                j / 3,
              )!,
              const Color(0xff294b45),
            ),
        );
      }
    }

    // Wooden fence with warm grain rails and subtle vine accents.
    for (var i = 0; i < 24; i++) {
      final x = i * 18.0 - 8;
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, 163, 12, 46),
          const Radius.circular(4),
        ),
        Paint()
          ..color = light.tint(
            const Color(0xffdec7a2),
            const Color(0xff6b6567),
          ),
      );
    }
    for (final y in [178.0, 196.0]) {
      c.drawLine(
        Offset(0, y),
        Offset(400, y),
        Paint()
          ..color = light.tint(const Color(0xffc5aa84), const Color(0xff57535a))
          ..strokeWidth = 5,
      );
    }
    if (!field) {
      // Evergreen Christmas pine garland with colorful twinkling bulbs and a fence wreath.
      final garland = Path()
        ..moveTo(22, 168)
        ..quadraticBezierTo(110, 188, 200, 168)
        ..quadraticBezierTo(290, 188, 378, 168);
      c.drawPath(
        garland,
        Paint()
          ..color = const Color(0xff1b563c)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.2
          ..strokeCap = StrokeCap.round,
      );
      c.drawPath(
        garland,
        Paint()
          ..color = const Color(0xff35855a)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0
          ..strokeCap = StrokeCap.round,
      );
      const bulbColors = [
        Color(0xffffe278),
        Color(0xffe9535c),
        Color(0xff77dcff),
        Color(0xff8fe69a),
      ];
      final glowStrength = (0.35 + light.night * .65 + light.warmth * .35).clamp(
        0.0,
        1.0,
      );
      for (var i = 0; i <= 10; i++) {
        final u = i / 10;
        final bx = 22 + u * 356;
        final seg = (u * 2) % 1;
        final by = 168 + 4 * seg * (1 - seg) * 10;
        final color = bulbColors[i % bulbColors.length];
        final twinkle =
            0.55 + 0.45 * math.sin(phase * math.pi * 6 + i * 1.1).abs();
        c.drawCircle(
          Offset(bx, by + 2),
          9,
          Paint()
            ..shader = RadialGradient(
              colors: [
                color.withValues(alpha: glowStrength * twinkle * .48),
                Colors.transparent,
              ],
            ).createShader(Rect.fromCircle(center: Offset(bx, by + 2), radius: 9)),
        );
        c.drawCircle(
          Offset(bx, by + 2),
          2.6,
          Paint()..color = color.withValues(alpha: (.75 + .25 * twinkle).clamp(0, 1)),
        );
      }
      // Festive Christmas wreath hanging on the center fence post.
      c.drawCircle(
        const Offset(200, 184),
        10.5,
        Paint()
          ..color = const Color(0xff236647)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5.2,
      );
      c.drawCircle(const Offset(200, 174), 3.0, Paint()..color = const Color(0xffd63a42));
      c.drawCircle(const Offset(197, 175), 2.1, Paint()..color = const Color(0xfff7cf63));
      c.drawCircle(const Offset(203, 175), 2.1, Paint()..color = const Color(0xfff7cf63));
    }
    c.restore();

    final groundY = field ? 127.0 : 207.0;
    final ground = light.tint(
      const Color(0xff80b676),
      const Color(0xff254b44),
      const Color(0xffb19a69),
    );
    c.drawRect(
      Rect.fromLTWH(0, groundY, 400, 580 - groundY),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            ground,
            light.tint(const Color(0xffb0cb87), const Color(0xff35624c)),
          ],
        ).createShader(Rect.fromLTWH(0, groundY, 400, 580 - groundY)),
    );

    if (field) {
      for (var i = 0; i < 6; i++) {
        c.drawRect(
          Rect.fromLTWH(18, 214 + i * 57, 364, 28),
          Paint()..color = Colors.white.withValues(alpha: .035),
        );
      }
      final line = Paint()
        ..color = const Color(0xffe8efdb).withValues(alpha: .4)
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke;
      c.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(22, 146, 356, 404),
          const Radius.circular(8),
        ),
        line,
      );
      c.drawCircle(const Offset(200, 385), 61, line);
      c.drawLine(const Offset(22, 385), const Offset(378, 385), line);
      c.drawRect(const Rect.fromLTWH(110, 146, 180, 100), line);
    } else {
      // Stepping stones + wet puddle sheen when raining.
      for (var i = 0; i < 6; i++) {
        final stoneRect = Rect.fromCenter(
          center: Offset(203 + math.sin(i * .7) * 20, 220 + i * 56),
          width: 48 + i * 10,
          height: 23 + i * 4,
        );
        c.drawOval(
          stoneRect.shift(const Offset(0, 2)),
          Paint()..color = const Color(0x1f28392b),
        );
        c.drawOval(
          stoneRect,
          Paint()
            ..color = light.tint(
              wet ? const Color(0xffb9b3a3) : const Color(0xffe6d5b5),
              const Color(0xff77807a),
            ),
        );
        if (wet) {
          final rippleT = (phase * 2 + i * .23) % 1;
          c.drawOval(
            Rect.fromCenter(
              center: stoneRect.center,
              width: (10 + rippleT * 26),
              height: (4 + rippleT * 10),
            ),
            Paint()
              ..color = const Color(0xffd7f0f5).withValues(alpha: (1 - rippleT) * .55)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2,
          );
        }
      }
      // Corner garden bushes framing the lawn.
      for (final bx in [16.0, 384.0]) {
        for (var k = 0; k < 2; k++) {
          c.drawCircle(
            Offset(bx + (bx < 200 ? k * 18 : -k * 18), 226 + k * 8),
            20 - k * 3.0,
            Paint()
              ..color = light.tint(
                const Color(0xff679d66),
                const Color(0xff254942),
              ),
          );
        }
      }
      // Cute cat-eared snowman ("Michi de nieve") on the left lawn.
      const snowBase = Offset(66, 268);
      final snowColor = light.tint(
        const Color(0xfffafcff),
        const Color(0xffc9d9eb),
      );
      c.drawOval(
        Rect.fromCenter(center: snowBase + const Offset(0, 14), width: 32, height: 10),
        Paint()..color = const Color(0x281e3026),
      );
      c.drawCircle(snowBase, 15.5, Paint()..color = snowColor);
      c.drawCircle(snowBase + const Offset(0, -19), 11.2, Paint()..color = snowColor);
      for (final dir in [-1.0, 1.0]) {
        c.drawPath(
          Path()
            ..moveTo(snowBase.dx + dir * 2.5, snowBase.dy - 28)
            ..lineTo(snowBase.dx + dir * 9.5, snowBase.dy - 36)
            ..lineTo(snowBase.dx + dir * 10, snowBase.dy - 24)
            ..close(),
          Paint()..color = snowColor,
        );
      }
      // Red & gold Christmas scarf + tiny nose and button eyes.
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: snowBase + const Offset(0, -10.5), width: 20, height: 5.5),
          const Radius.circular(3),
        ),
        Paint()..color = const Color(0xffd63a42),
      );
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(snowBase.dx + 2, snowBase.dy - 10, 5, 11),
          const Radius.circular(2),
        ),
        Paint()..color = const Color(0xfff7cf63),
      );
      for (final ex in [-3.8, 3.8]) {
        c.drawCircle(
          snowBase + Offset(ex, -20.5),
          1.4,
          Paint()..color = const Color(0xff293640),
        );
      }
      c.drawPath(
        Path()
          ..moveTo(snowBase.dx, snowBase.dy - 18)
          ..lineTo(snowBase.dx + 6.5, snowBase.dy - 16.5)
          ..lineTo(snowBase.dx, snowBase.dy - 15)
          ..close(),
        Paint()..color = const Color(0xfff38a3d),
      );

      // Glowing miniature patio Christmas tree on the right lawn!
      const pTreeBase = Offset(334, 274);
      c.drawCircle(
        pTreeBase + const Offset(0, -26),
        32,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xffffe999).withValues(alpha: .28 + light.night * .32),
              Colors.transparent,
            ],
          ).createShader(Rect.fromCircle(center: pTreeBase + const Offset(0, -26), radius: 32)),
      );
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: pTreeBase, width: 14, height: 10),
          const Radius.circular(2.5),
        ),
        Paint()..color = const Color(0xffb82532),
      );
      for (final (topY, botY, hw) in [
        (pTreeBase.dy - 26, pTreeBase.dy - 4, 22.0),
        (pTreeBase.dy - 42, pTreeBase.dy - 18, 17.0),
        (pTreeBase.dy - 56, pTreeBase.dy - 33, 11.5),
      ]) {
        c.drawPath(
          Path()
            ..moveTo(pTreeBase.dx, topY)
            ..lineTo(pTreeBase.dx - hw, botY)
            ..lineTo(pTreeBase.dx + hw, botY)
            ..close(),
          Paint()..color = const Color(0xff236647),
        );
      }
      c.drawCircle(
        pTreeBase + const Offset(0, -58),
        3.6,
        Paint()..color = const Color(0xfff7cf63),
      );
      const treeBulbs = [
        Offset(-7, -38),
        Offset(6, -34),
        Offset(-10, -22),
        Offset(1, -24),
        Offset(11, -18),
        Offset(-12, -10),
        Offset(8, -9),
      ];
      const patioBulbColors = [
        Color(0xffffe278),
        Color(0xffe9535c),
        Color(0xff77dcff),
        Color(0xff8fe69a),
      ];
      for (var bi = 0; bi < treeBulbs.length; bi++) {
        final glow = .55 + .45 * math.sin(phase * math.pi * 6 + bi).abs();
        final pos = pTreeBase + treeBulbs[bi];
        final col = patioBulbColors[bi % patioBulbColors.length];
        c.drawCircle(
          pos,
          4.2,
          Paint()..color = col.withValues(alpha: .35 * glow),
        );
        c.drawCircle(pos, 1.8, Paint()..color = col);
      }
    }

    // Swaying grass blades.
    for (var i = 0; i < 64; i++) {
      final x = (i * 73 % 392).toDouble(), y = 225 + (i * 59 % 350).toDouble();
      final sway = math.sin(phase * math.pi * 2 + i) * 3;
      c.drawPath(
        Path()
          ..moveTo(x - 3, y)
          ..quadraticBezierTo(x - 4 + sway, y - 7, x - 1, y - 10)
          ..moveTo(x, y)
          ..quadraticBezierTo(x + 5 + sway, y - 8, x + 7, y - 8),
        Paint()
          ..color = light.tint(const Color(0xff5b985f), const Color(0xff386f58))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }

    // Border flowers.
    for (var i = 0; i < 16; i++) {
      final x = i.isEven ? 12 + i * 2.0 : 388 - i * 2.0;
      final y = 255 + i * 19.0;
      c.drawLine(
        Offset(x, y),
        Offset(x, y - 9),
        Paint()
          ..color = ground
          ..strokeWidth = 2,
      );
      c.drawCircle(
        Offset(x, y - 12),
        4,
        Paint()
          ..color = light.tint(
            i % 3 == 0 ? const Color(0xffffcbd6) : const Color(0xfffce8a7),
            const Color(0xffaa8fa7),
          ),
      );
      c.drawCircle(
        Offset(x, y - 12),
        1.5,
        Paint()..color = const Color(0xffd9a95c),
      );
    }

    // Garden lanterns with warm night glow.
    for (final x in [38.0, 362.0]) {
      c.drawLine(
        Offset(x, 265),
        Offset(x, 235),
        Paint()
          ..color = const Color(0xff626656)
          ..strokeWidth = 3,
      );
      c.drawCircle(
        Offset(x, 232),
        34,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xffffde95).withValues(alpha: light.night * .32),
              Colors.transparent,
            ],
          ).createShader(Rect.fromCircle(center: Offset(x, 232), radius: 34)),
      );
      c.drawCircle(
        Offset(x, 232),
        6,
        Paint()
          ..color = light.tint(
            const Color(0xffe2d8ad),
            const Color(0xffffe1a1),
          ),
      );
      c.drawArc(
        Rect.fromCenter(center: Offset(x, 228), width: 14, height: 8),
        math.pi,
        math.pi,
        true,
        Paint()..color = const Color(0xff4a5146),
      );
    }

    if (!field) {
      // Daytime butterflies when calm & bright; fireflies at dusk/night.
      if (light.daylight > .55 && !wet && sky != PatioSky.snow) {
        for (var i = 0; i < 3; i++) {
          final bx = 76 + i * 115 + math.sin(phase * math.pi * 2 + i * 2.1) * 18;
          final by = 246 + i * 48 + math.cos(phase * math.pi * 4 + i) * 7;
          final flap = 1.5 + math.sin(phase * math.pi * 12 + i).abs() * 3.5;
          final wingPaint = Paint()
            ..color = i.isEven
                ? const Color(0xffffd1dc).withValues(alpha: light.daylight * .9)
                : const Color(0xffb8e9ff).withValues(alpha: light.daylight * .9);
          c.drawOval(
            Rect.fromCenter(center: Offset(bx - flap * .7, by), width: flap + 2, height: 4),
            wingPaint,
          );
          c.drawOval(
            Rect.fromCenter(center: Offset(bx + flap * .7, by), width: flap + 2, height: 4),
            wingPaint,
          );
        }
      }
      if (light.night > .25 && !wet) {
        for (var i = 0; i < 8; i++) {
          final fx = 42 + (i * 47 % 316) + math.sin(phase * math.pi * 2 + i * 1.4) * 14;
          final fy = 228 + (i * 39 % 140) + math.cos(phase * math.pi * 2 + i * 2.1) * 9;
          final pulse = .35 + .65 * math.sin(phase * math.pi * 4 + i * 1.3).abs();
          c.drawCircle(
            Offset(fx, fy),
            7,
            Paint()
              ..shader = RadialGradient(
                colors: [
                  const Color(0xffdfff99).withValues(alpha: light.night * pulse * .45),
                  Colors.transparent,
                ],
              ).createShader(Rect.fromCircle(center: Offset(fx, fy), radius: 7)),
          );
          c.drawCircle(
            Offset(fx, fy),
            1.7,
            Paint()
              ..color = const Color(0xfff4ffb8).withValues(alpha: light.night * pulse),
          );
        }
      }
    }

    // Animated layered fog bands.
    if (sky == PatioSky.fog) {
      for (var band = 0; band < 3; band++) {
        final drift = ((cloudPhase * 420 * (1 + band * .4) + phase * 30 + band * 120) % 520) - 60;
        final by = 135.0 + band * 64.0;
        c.drawOval(
          Rect.fromCenter(center: Offset(drift, by), width: 260, height: 54),
          Paint()
            ..color = light
                .tint(const Color(0xffd2e2e6), const Color(0xff6b7c87))
                .withValues(alpha: .36 - band * .05),
        );
        c.drawOval(
          Rect.fromCenter(
            center: Offset((drift + 240) % 520 - 60, by + 18),
            width: 240,
            height: 48,
          ),
          Paint()
            ..color = light
                .tint(const Color(0xffdde9ec), const Color(0xff74848f))
                .withValues(alpha: .30),
        );
      }
    }

    // Soft winter snow crystals even on clear evenings/days, plus full snow/rain precipitation.
    if (!wet && sky != PatioSky.snow && !field) {
      for (var i = 0; i < 14; i++) {
        final fx = ((i * 79 + phase * 36) % 416) - 8;
        final fy = (i * 53 + phase * 120) % 580;
        final swayX = fx + math.sin(phase * math.pi * 2 + i) * 5;
        c.drawCircle(
          Offset(swayX, fy),
          i.isEven ? 1.6 : 1.1,
          Paint()..color = Colors.white.withValues(alpha: .36 + light.night * .24),
        );
      }
    }

    // Two-depth rain / snow particles.
    if (wet || sky == PatioSky.snow) {
      final count = storm ? 46 : 34;
      for (var i = 0; i < count; i++) {
        final near = i.isEven;
        final speed = wet ? (near ? 1280 : 940) : (near ? 240 : 165);
        final x = ((i * 89 + phase * (wet ? (near ? 95 : 65) : 40)) % 420) - 10;
        final y = (i * 71 + phase * speed) % 580;
        final p = Paint()
          ..color = const Color(0xffcce8ed).withValues(
            alpha: wet ? (near ? .52 : .30) : (near ? .85 : .55),
          )
          ..strokeWidth = near ? 1.5 : 1.0;
        if (wet) {
          c.drawLine(
            Offset(x, y),
            Offset(x - (near ? 6 : 4), y + (near ? 15 : 10)),
            p,
          );
        } else {
          final swayX = x + math.sin(phase * math.pi * 2 + i) * 6;
          c.drawCircle(Offset(swayX, y), near ? 2.3 : 1.4, p);
        }
      }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(covariant PatioBackdrop old) =>
      light != old.light ||
      conditions != old.conditions ||
      phase != old.phase ||
      cloudPhase != old.cloudPhase ||
      field != old.field;
}
