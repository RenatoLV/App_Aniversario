import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../sprite_cache.dart';
import '../space_invaders_game.dart';
import 'space_ink.dart';

/// The five places of the campaign, in three layers: distant sky, planets and
/// horizon, and small floating things. Everything big stays above the
/// formation or under the ship, so the fight always has a clean backdrop.
class SpaceWorldArt {
  /// Only the place on screen: each one is several megabytes of pixels.
  static final _cache = SpriteCache(maxBytes: 48 << 20);
  static (int, Rect)? _shown;

  static void forget() {
    _cache.clear();
    _shown = null;
  }

  /// [view] is the visible part of the arena; [drift], from -1 to 1, is where
  /// the player is and moves the layers at different speeds.
  static void paint(
    Canvas canvas,
    int level,
    double t,
    Rect view,
    double drift,
  ) {
    final world = (level - 1) % spaceLevels.length;
    final area = view.inflate(24);
    if (_shown != (world, area)) {
      forget();
      _shown = (world, area);
    }
    _cache
      ..begin(canvas)
      ..paint(canvas, 'sky', area, (c) => _sky(c, world, area), maxScale: 2);
    _stars(canvas, t, area, drift);
    canvas
      ..save()
      ..translate(-drift * 5, math.sin(t * .25) * 2);
    _cache.paint(canvas, 'place', area, (c) => _place(c, world, area));
    canvas
      ..restore()
      ..save()
      ..translate(-drift * 12, 0);
    switch (world) {
      case 0:
        _fireflies(canvas, t);
      case 1:
        _crumbs(canvas, t, area);
      case 2:
        _spores(canvas, t);
      case 3:
        _snow(canvas, t, area);
      default:
        _embers(canvas, t);
    }
    canvas.restore();
  }

  static void _cloud(Canvas canvas, Offset at, double r, Color color) =>
      canvas.drawCircle(
        at,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              color,
              color.withValues(alpha: color.a * .45),
              color.withValues(alpha: 0),
            ],
            stops: const [0, .5, 1],
          ).createShader(Rect.fromCircle(center: at, radius: r)),
      );

  static void _sky(Canvas canvas, int world, Rect area) {
    final def = spaceLevels[world];
    canvas.drawRect(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(def.skyTop), Color(def.skyMid), Color(def.skyBottom)],
          stops: const [0, .62, 1],
        ).createShader(area),
    );
    // Nebulae hug the sides and leave the middle dark.
    for (final (x, y, r, c) in switch (world) {
      0 => const [
        (0.0, 90.0, 190.0, Color(0x305f7bff)),
        (370.0, 20.0, 170.0, Color(0x38e07ad0)),
        (350.0, 360.0, 180.0, Color(0x265f7bff)),
      ],
      1 => const [
        (10.0, -10.0, 190.0, Color(0x3426b8b0)),
        (365.0, 210.0, 170.0, Color(0x22ff9f5c)),
        (0.0, 400.0, 170.0, Color(0x2626b8b0)),
      ],
      2 => const [
        (365.0, 30.0, 190.0, Color(0x3a8a5cf0)),
        (-5.0, 190.0, 180.0, Color(0x2a40d08a)),
        (355.0, 390.0, 170.0, Color(0x2ac75fd6)),
      ],
      3 => const [
        (180.0, -60.0, 200.0, Color(0x2a6fa8ff)),
        (0.0, 330.0, 170.0, Color(0x246fe0ff)),
      ],
      _ => const [
        (0.0, 10.0, 190.0, Color(0x38d6408f)),
        (365.0, 170.0, 170.0, Color(0x266a5cff)),
        (180.0, 520.0, 220.0, Color(0x38ff8a5c)),
      ],
    }) {
      _cloud(canvas, Offset(x, y), r, c);
    }
    if (world == 3) _aurora(canvas, area);
    _constellation(canvas, world);
  }

  static void _aurora(Canvas canvas, Rect area) {
    for (final (band, color) in const [
      Color(0x2670ffcf),
      Color(0x2689b4ff),
      Color(0x20c58cff),
    ].indexed) {
      final top = area.top + 60 + band * 34;
      final path = Path()..moveTo(area.left, top);
      for (var x = area.left; x <= area.right; x += 20) {
        path.lineTo(x, top + math.sin(x * .021 + band * 1.4) * 22);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 34
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      );
    }
  }

  /// Something a cat would see in the stars, barely there.
  static void _constellation(Canvas canvas, int world) {
    final (at, points) = switch (world) {
      0 => (
        const Offset(20, 236), // A mouse.
        const [(0, 14), (10, 2), (26, 0), (38, 8), (30, 16), (0, 14), (-10, 6)],
      ),
      1 => (
        const Offset(296, 262), // A fish.
        const [(0, 8), (14, 0), (30, 8), (42, 0), (42, 16), (30, 8), (14, 16)],
      ),
      2 => (
        const Offset(18, 250), // A cat's head.
        const [(0, 0), (4, 22), (18, 30), (32, 22), (36, 0), (24, 8), (12, 8)],
      ),
      3 => (
        const Offset(300, 250), // A bell.
        const [(0, 24), (6, 8), (16, 0), (26, 8), (32, 24), (16, 30)],
      ),
      _ => (
        const Offset(20, 246), // A crown.
        const [(0, 24), (-4, 4), (8, 14), (18, 0), (28, 14), (40, 4), (36, 24)],
      ),
    };
    final path = Path();
    for (final (i, (x, y)) in points.indexed) {
      final p = at + Offset(x.toDouble(), y.toDouble());
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      canvas.drawCircle(p, 1.5, Paint()..color = const Color(0x66ffffff));
    }
    canvas.drawPath(
      path..close(),
      Paint()
        ..color = const Color(0x22ffffff)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  static void _place(Canvas canvas, int world, Rect area) {
    // Planets live in the sky above the formation, whatever its height.
    // On a wide window there is no extra sky, so they stop before the edge.
    final sky = math.max(
      area.top + 34,
      area.top + 24 + (-area.top - 24) * .52 - 6,
    );
    switch (world) {
      case 0:
        _yarnMoon(canvas, Offset(312, sky), 27);
        _planet(canvas, const Offset(24, 40), 9, const Color(0xff5a6bc4));
        _hills(canvas, area, const Color(0xff241b4e), 452, 9);
        _hills(canvas, area, const Color(0xff1b143f), 470, 7);
        _flowers(canvas, area);
      case 1:
        _foodBowl(canvas, Offset(52, sky), 27);
        _planet(canvas, const Offset(342, 34), 8, const Color(0xffa3694a));
        _rocks(canvas, area);
      case 2:
        _catPlanet(canvas, Offset(306, sky), 25);
        _planet(canvas, const Offset(20, 28), 7, const Color(0xff7a58c4));
        _hills(canvas, area, const Color(0xff182a52), 464, 8);
        _mushrooms(canvas, area);
      case 3:
        _planet(canvas, Offset(50, sky), 21, const Color(0xff8fa9d8));
        _pines(canvas, area);
      default:
        _crescent(canvas, Offset(306, sky), 25);
        _castle(canvas, area);
    }
  }

  static void _planet(Canvas canvas, Offset at, double r, Color color) {
    final ball = Rect.fromCircle(center: at, radius: r);
    _cloud(canvas, at, r * 2, color.withValues(alpha: .22));
    canvas
      ..save()
      ..clipPath(Path()..addOval(ball))
      ..drawCircle(at, r, Paint()..color = color.withValues(alpha: .75))
      ..drawCircle(
        at - Offset(r * .4, r * .4),
        r * 1.45,
        Paint()
          ..color = const Color(0x55120a30)
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .7,
      )
      ..drawOval(
        Rect.fromCenter(
          center: at + Offset(-r * .35, -r * .35),
          width: r * .5,
          height: r * .32,
        ),
        Paint()..color = const Color(0x44ffffff),
      )
      ..restore();
  }

  static void _yarnMoon(Canvas canvas, Offset at, double r) {
    _planet(canvas, at, r, const Color(0xffb877c0));
    canvas
      ..save()
      ..clipPath(Path()..addOval(Rect.fromCircle(center: at, radius: r)));
    final paint = Paint()
      ..color = const Color(0x77f3c3ea)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final (angle, count) in const [(.5, 5), (-.9, 4)]) {
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(angle);
      for (var i = 0; i < count; i++) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(0, r * (.3 + i * .2)),
            width: r * 2.1,
            height: r * 1.1,
          ),
          paint,
        );
      }
      canvas.restore();
    }
    canvas.restore();
    // The loose thread is a small comet tail.
    canvas.drawPath(
      Path()
        ..moveTo(at.dx - r * .9, at.dy + r * .4)
        ..cubicTo(
          at.dx - r * 1.9,
          at.dy + r * 1.1,
          at.dx - r * 1.4,
          at.dy - r * .5,
          at.dx - r * 2.5,
          at.dy + r * .5,
        ),
      Paint()
        ..color = const Color(0x55f3c3ea)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
  }

  /// A food bowl with its own ring of kibble.
  static void _foodBowl(Canvas canvas, Offset at, double r) {
    _cloud(canvas, at, r * 2, const Color(0x3345d6c8));
    final ring = Rect.fromCenter(center: at, width: r * 3.3, height: r * .9);
    final random = math.Random(8);
    void kibble(bool front) {
      for (var i = 0; i < 26; i++) {
        final a = i * math.pi / 13 + random.nextDouble() * .1;
        if ((math.sin(a) > 0) != front) continue;
        canvas.drawCircle(
          ring.center +
              Offset(
                math.cos(a) * ring.width / 2,
                math.sin(a) * ring.height / 2,
              ),
          1.2 + random.nextDouble() * 1.3,
          Paint()..color = const Color(0xaab98458),
        );
      }
    }

    kibble(false);
    canvas
      ..drawOval(
        Rect.fromCenter(
          center: at + Offset(0, -r * .25),
          width: r * 1.8,
          height: r * .8,
        ),
        Paint()..color = const Color(0xff8a5f45),
      )
      ..drawPath(
        Path()
          ..moveTo(at.dx - r, at.dy - r * .25)
          ..quadraticBezierTo(
            at.dx - r * .8,
            at.dy + r * .8,
            at.dx,
            at.dy + r * .8,
          )
          ..quadraticBezierTo(
            at.dx + r * .8,
            at.dy + r * .8,
            at.dx + r,
            at.dy - r * .25,
          )
          ..close(),
        Paint()..color = const Color(0xff2b7f8c),
      );
    SpaceInk(
      canvas,
    ).paw(at + Offset(0, r * .3), r * .26, const Color(0x99a9ece6));
    kibble(true);
  }

  /// A ringed planet that happens to have ears.
  static void _catPlanet(Canvas canvas, Offset at, double r) {
    const color = Color(0xff57b58a);
    final ears = Paint()..color = color.withValues(alpha: .75);
    canvas.drawPath(
      SpaceInk.ears(at + Offset(0, -r * .5), r * .8, r * .85),
      ears,
    );
    _planet(canvas, at, r, color);
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(-.3)
      ..drawArc(
        Rect.fromCenter(center: Offset.zero, width: r * 3, height: r * .8),
        -.35,
        math.pi + .7,
        false,
        Paint()
          ..color = const Color(0x88c9a8ff)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      )
      ..restore();
  }

  static void _crescent(Canvas canvas, Offset at, double r) {
    _cloud(canvas, at, r * 2.2, const Color(0x44ff8fc0));
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: at, radius: r)),
        Path()..addOval(
          Rect.fromCircle(
            center: at + Offset(r * .45, -r * .2),
            radius: r * .85,
          ),
        ),
      ),
      Paint()..color = const Color(0xbbf0a0c0),
    );
  }

  static void _hills(
    Canvas canvas,
    Rect area,
    Color color,
    double y,
    double wave,
  ) {
    final path = Path()..moveTo(area.left, area.bottom);
    for (var x = area.left; x <= area.right; x += 12) {
      path.lineTo(x, y + math.sin(x * .025 + y) * wave);
    }
    canvas.drawPath(
      path
        ..lineTo(area.right, area.bottom)
        ..close(),
      Paint()..color = color,
    );
  }

  static void _flowers(Canvas canvas, Rect area) {
    final random = math.Random(4);
    for (var x = area.left; x < area.right; x += 13) {
      final y = 480 + random.nextDouble() * 10;
      final top = y - 7 - random.nextDouble() * 4;
      canvas.drawLine(
        Offset(x, y),
        Offset(x + 2, top),
        Paint()
          ..color = const Color(0xff34497a)
          ..strokeWidth = 1.4,
      );
      if (random.nextInt(4) > 0) continue;
      canvas.drawCircle(
        Offset(x + 2, top),
        2.4,
        Paint()..color = const Color(0x99ff9dc8),
      );
    }
  }

  static void _rocks(Canvas canvas, Rect area) {
    final random = math.Random(12);
    for (var x = area.left; x < area.right; x += 26) {
      final r = 7 + random.nextDouble() * 9;
      final at = Offset(
        x + random.nextDouble() * 12,
        488 + random.nextDouble() * 8,
      );
      canvas
        ..drawOval(
          Rect.fromCenter(center: at, width: r * 2.6, height: r * 1.6),
          Paint()..color = const Color(0xff2a2f4f),
        )
        ..drawCircle(
          at + Offset(-r * .4, -r * .25),
          r * .2,
          Paint()..color = const Color(0xff3b4168),
        );
    }
  }

  static void _mushrooms(Canvas canvas, Rect area) {
    for (var i = 0; i < 9; i++) {
      final x = area.left + 26 + i * (area.width - 52) / 8;
      final h = 13.0 + (i * 7) % 10, r = 6.0 + i % 3 * 2;
      final top = Offset(x, 478 - h);
      canvas
        ..drawLine(
          Offset(x, 482),
          top,
          Paint()
            ..color = const Color(0xff35508a)
            ..strokeWidth = 3,
        )
        ..drawArc(
          Rect.fromCircle(center: top, radius: r),
          math.pi,
          math.pi,
          true,
          Paint()..color = const Color(0xff4a7f9a),
        )
        ..drawCircle(
          top + Offset(-r * .3, -r * .4),
          1.3,
          Paint()..color = const Color(0x99b8ffd8),
        );
    }
  }

  static void _pines(Canvas canvas, Rect area) {
    _hills(canvas, area, const Color(0xff2f4676), 462, 9);
    for (var i = 0; area.left + i * 31 < area.right; i++) {
      final x = area.left + 8 + i * 31, h = 24.0 + (i * 17) % 16;
      for (var k = 0; k < 3; k++) {
        final top = 478 - h + k * h * .26, half = 5.0 + k * 3;
        for (final (width, height, color) in [
          (half, h * .4, const Color(0xff1d3259)),
          (half * .45, h * .16, const Color(0xff7f9ccb)),
        ]) {
          canvas.drawPath(
            Path()
              ..moveTo(x, top)
              ..lineTo(x + width, top + height)
              ..lineTo(x - width, top + height)
              ..close(),
            Paint()..color = color,
          );
        }
      }
    }
    _hills(canvas, area, const Color(0xff5f7bad), 482, 5);
  }

  /// The emperor's castle: a cat tree gone too far, seen from very far away.
  static void _castle(Canvas canvas, Rect area) {
    final wall = Paint()..color = const Color(0xff24113a);
    for (final (x, w, top) in const [
      (14.0, 30.0, 432.0),
      (62.0, 22.0, 456.0),
      (180.0, 40.0, 462.0),
      (298.0, 22.0, 456.0),
      (346.0, 30.0, 432.0),
    ]) {
      canvas
        ..drawRect(Rect.fromLTRB(x - w / 2, top, x + w / 2, area.bottom), wall)
        ..drawRect(
          Rect.fromLTRB(x - w / 2 - 4, top, x + w / 2 + 4, top + 5),
          wall,
        )
        ..drawPath(SpaceInk.ears(Offset(x, top + 1), w * .5, w * .5), wall)
        ..drawPath(
          SpaceInk.star(Offset(x, top + 16), 4, tips: 6),
          Paint()..color = const Color(0x99ffc46b),
        );
    }
    canvas.drawRect(
      Rect.fromLTRB(area.left, 482, area.right, area.bottom),
      wall,
    );
  }

  static void _stars(Canvas canvas, double t, Rect area, double drift) {
    final paint = Paint();
    for (var i = 0; i < 46; i++) {
      final depth = i < 28
          ? 0
          : i < 40
          ? 1
          : 2;
      final speed = const [2.5, 7.0, 15.0][depth];
      final x =
          area.left + (i * 73.7 + 19 - drift * (2 + depth * 5)) % area.width;
      final y = area.top + (i * 113.3 + 31 + t * speed) % area.height;
      final glow = .5 + .5 * math.sin(t * (1.1 + i % 5 * .4) + i * 2);
      paint.color =
          (i % 7 == 0
                  ? const Color(0xffffe2ad)
                  : i % 5 == 0
                  ? const Color(0xffd9c2ff)
                  : Colors.white)
              .withValues(
                alpha: const [.3, .42, .5][depth] * (.55 + .45 * glow),
              );
      if (depth == 2) {
        canvas.drawPath(SpaceInk.star(Offset(x, y), 3.2 + glow), paint);
      } else {
        canvas.drawCircle(Offset(x, y), .7 + depth * .5, paint);
      }
    }
    // A shooting star now and then, always in the open sky.
    final turn = t % 7.5;
    if (t == 0 || turn > .8) return;
    final k = turn / .8;
    final from = Offset(
      area.left + area.width * (.2 + .6 * ((t ~/ 7.5) * .37 % 1)),
      area.top + 34,
    );
    final head = from + Offset(80 * k, 34 * k);
    canvas.drawLine(
      head - const Offset(24, 10),
      head,
      Paint()
        ..color = Colors.white.withValues(alpha: .5 * math.sin(k * math.pi))
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
  }

  static void _fireflies(Canvas canvas, double t) {
    for (var i = 0; i < 7; i++) {
      final at = Offset(
        22 + i * 52 + math.sin(t * .8 + i * 2) * 14,
        474 + math.sin(t * 1.1 + i) * 8,
      );
      final glow = .3 + .3 * math.sin(t * (2 + i % 3 * .6) + i * 1.7);
      canvas
        ..drawCircle(
          at,
          4,
          Paint()..color = const Color(0xffd9ff8a).withValues(alpha: glow * .3),
        )
        ..drawCircle(
          at,
          1.4,
          Paint()..color = const Color(0xfff4ffc2).withValues(alpha: glow),
        );
    }
  }

  static void _crumbs(Canvas canvas, double t, Rect area) {
    final paint = Paint()..color = const Color(0x55a9774d);
    for (var i = 0; i < 8; i++) {
      final x = area.left + (i * 61 + t * (5 + i % 3 * 3)) % area.width;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, 24 + math.sin(i * 1.9 + t * .3) * 20),
          width: 5.0 + i % 3 * 2,
          height: 4.0 + i % 3,
        ),
        paint,
      );
    }
  }

  static void _spores(Canvas canvas, double t) {
    for (var i = 0; i < 9; i++) {
      final p = (t * (.05 + i % 3 * .015) + i / 9) % 1;
      canvas.drawCircle(
        Offset(16 + i * 41 + math.sin(t + i) * 8, 476 - p * 70),
        1.8,
        Paint()
          ..color = const Color(
            0xff9dffc9,
          ).withValues(alpha: .4 * math.sin(p * math.pi)),
      );
    }
  }

  /// Faint and small on purpose: it must never look like a shot.
  static void _snow(Canvas canvas, double t, Rect area) {
    final paint = Paint()..color = const Color(0x40ffffff);
    for (var i = 0; i < 22; i++) {
      canvas.drawCircle(
        Offset(
          area.left + (i * 61 + math.sin(t * .7 + i) * 12) % area.width,
          area.top + (i * 87 + t * (12 + i % 4 * 5)) % area.height,
        ),
        .9 + i % 3 * .4,
        paint,
      );
    }
  }

  static void _embers(Canvas canvas, double t) {
    for (var i = 0; i < 8; i++) {
      final p = (t * (.08 + i % 3 * .02) + i / 8) % 1;
      canvas.drawCircle(
        Offset(24 + i * 45 + math.sin(t * 1.3 + i) * 7, 482 - p * 60),
        1.5,
        Paint()
          ..color = const Color(
            0xffffa86b,
          ).withValues(alpha: .5 * math.sin(p * math.pi)),
      );
    }
  }
}
