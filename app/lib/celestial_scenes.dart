import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'game_audio.dart';
import 'pack_opening.dart';
import 'pack_styles.dart';

/// The moment the card appears, as a fraction of the whole reveal.
const celestialImpact = .64;

/// The ways a celestial card can arrive.
enum CelestialScene {
  eclipse(
    'El cielo se apaga…',
    'Algo despierta detrás de la luna…',
    GameSfx.celestialEclipse,
    0,
    [
      Color(0xffffd27a),
      Color(0xffff8f4d),
      Color(0xff1b1030),
      Color(0xff06040f),
    ],
  ),
  comet(
    'Algo cae del cielo…',
    '¡Viene directo hacia acá!',
    GameSfx.celestialComet,
    .26,
    [
      Color(0xffa8f0ff),
      Color(0xffffa85c),
      Color(0xff122a55),
      Color(0xff050b1c),
    ],
  ),
  constellation(
    'Las estrellas se están moviendo…',
    '¡Es un gato hecho de estrellas!',
    GameSfx.celestialCat,
    .45,
    [
      Color(0xffb4fff3),
      Color(0xffffdc92),
      Color(0xff1c2c5c),
      Color(0xff080a1e),
    ],
  ),
  portal(
    'El espacio se está doblando…',
    'Todo cae hacia el centro…',
    GameSfx.celestialPortal,
    .4,
    [
      Color(0xffff8fe0),
      Color(0xff74e7ff),
      Color(0xff38145c),
      Color(0xff0b0418),
    ],
  ),
  gate(
    'Suena un candado antiguo…',
    'Las puertas del cielo se abren…',
    GameSfx.celestialGate,
    .5,
    [
      Color(0xffffe9ae),
      Color(0xff9fd8ff),
      Color(0xff3a4a86),
      Color(0xff10153a),
    ],
  ),
  aurora(
    'El aire empieza a brillar…',
    '¡El cielo está bailando!',
    GameSfx.celestialCat,
    .45,
    [
      Color(0xff8dffc9),
      Color(0xffc48bff),
      Color(0xff123a4c),
      Color(0xff040b1a),
    ],
  ),
  clock(
    'El tiempo se detuvo…',
    'Las agujas vuelven atrás…',
    GameSfx.celestialGate,
    .5,
    [
      Color(0xffffe08a),
      Color(0xffff9fb8),
      Color(0xff3b2350),
      Color(0xff0e0718),
    ],
  );

  final String omen, climax;
  final GameSfx sound;

  /// Seconds the sound takes to reach its hit.
  final double soundLead;

  /// Main light, second light, sky near the centre and sky far from it.
  final List<Color> palette;
  const CelestialScene(
    this.omen,
    this.climax,
    this.sound,
    this.soundLead,
    this.palette,
  );
}

double _hash(int i, int salt) {
  final v = math.sin(i * 127.1 + salt * 311.7) * 43758.5453;
  return v - v.floorToDouble();
}

/// Paints the sky behind the card. [size] is the stage and the card sits at
/// [center]; the drawing reaches the borders of the [screen].
class CelestialScenePainter extends CustomPainter {
  final CelestialScene scene;
  final double t;
  final Size screen;
  final Offset center;
  const CelestialScenePainter(this.scene, this.t, this.screen, this.center);

  Color get _light => scene.palette[0];
  Color get _second => scene.palette[1];
  double get _far => screen.longestSide;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    _sky(canvas);
    final after = part(t, celestialImpact, 1);
    if (after > 0) _glory(canvas, after);
    if (t < .8) {
      switch (scene) {
        case CelestialScene.eclipse:
          _eclipse(canvas);
        case CelestialScene.comet:
          _comet(canvas);
        case CelestialScene.constellation:
          _constellation(canvas);
        case CelestialScene.portal:
          _portal(canvas);
        case CelestialScene.gate:
          _gate(canvas);
        case CelestialScene.aurora:
          _aurora(canvas);
        case CelestialScene.clock:
          _clock(canvas);
      }
    }
    if (after > 0) _burst(canvas, after);
    canvas.restore();
  }

  void _glow(Canvas canvas, Offset at, double r, Color color, double alpha) {
    if (alpha <= 0 || r <= 0) return;
    canvas.drawCircle(
      at,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: alpha.clamp(0, 1)),
            color.withValues(alpha: alpha.clamp(0, 1) * .35),
            color.withValues(alpha: 0),
          ],
          stops: const [0, .4, 1],
        ).createShader(Rect.fromCircle(center: at, radius: r)),
    );
  }

  void _sky(Canvas canvas) {
    final all = Rect.fromCircle(center: Offset.zero, radius: _far * 1.2);
    canvas.drawRect(
      all,
      Paint()
        ..shader = RadialGradient(
          colors: [scene.palette[2], scene.palette[3]],
          radius: .45,
        ).createShader(all),
    );
    // Stars: the portal drags them in and the comet rushes past them.
    final build = part(t, 0, celestialImpact);
    final paint = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < 90; i++) {
      var at = Offset(
        (_hash(i, 1) - .5) * screen.width * 1.3,
        (_hash(i, 2) - .5) * screen.height * 1.5,
      );
      final r = .7 + _hash(i, 3) * 1.5;
      final twinkle = .45 + .4 * math.sin(t * 22 + i * 1.7);
      paint
        ..color = (i % 4 == 0 ? _light : Colors.white).withValues(
          alpha: twinkle,
        )
        ..strokeWidth = r * 1.6;
      if (scene == CelestialScene.portal && t < celestialImpact) {
        final pull = easeIn((build * 1.5 - _hash(i, 4) * .5).clamp(0.0, 1.0));
        final turn = pull * 3.4;
        final to = at * (1 - pull);
        at = Offset(
          to.dx * math.cos(turn) - to.dy * math.sin(turn),
          to.dx * math.sin(turn) + to.dy * math.cos(turn),
        );
        canvas.drawLine(at, at * (1 + pull * .18), paint);
      } else if (scene == CelestialScene.comet && t < celestialImpact) {
        final rush = 6 + 46 * build * build;
        final slide = (t * (260 + 420 * _hash(i, 4))) % 200;
        at += Offset(-slide * .6, slide);
        canvas.drawLine(at, at + Offset(rush * .5, -rush * .85), paint);
      } else {
        canvas.drawCircle(at, r, paint);
      }
    }
  }

  /// Slow light behind the card once it has arrived.
  void _glory(Canvas canvas, double k) {
    final grow = easeOut(math.min(1, k * 2.4));
    _glow(canvas, Offset.zero, _far * .5 * grow, _light, .55 - .15 * k);
    final reach = _far * .75 * grow;
    final wedge = Paint()
      ..shader = RadialGradient(
        colors: [
          _light.withValues(alpha: .34),
          _second.withValues(alpha: .1),
          _second.withValues(alpha: 0),
        ],
        stops: const [.12, .55, 1],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: reach + 1));
    final rays = Path();
    for (var i = 0; i < 14; i++) {
      final a = i * math.pi / 7 + k * .5;
      final half = i.isEven ? .1 : .055;
      rays
        ..moveTo(0, 0)
        ..lineTo(math.cos(a - half) * reach, math.sin(a - half) * reach)
        ..lineTo(math.cos(a + half) * reach, math.sin(a + half) * reach)
        ..close();
    }
    canvas.drawPath(rays, wedge);
    // Each scene leaves something of its own floating around.
    for (var i = 0; i < 26; i++) {
      final side = _hash(i, 7) - .5;
      final drift = k * (50 + 70 * _hash(i, 8));
      final down =
          scene == CelestialScene.gate || scene == CelestialScene.eclipse;
      final at = Offset(
        side * screen.width * 1.05 + math.sin(k * 5 + i) * 12,
        (_hash(i, 9) - .5) * screen.height * .95 + (down ? drift : -drift),
      );
      final fade = math.min(1.0, k * 5) * (.4 + .5 * _hash(i, 10));
      if (scene == CelestialScene.gate) {
        _feather(
          canvas,
          at,
          math.sin(k * 6 + i) * .7 + i,
          7 + _hash(i, 11) * 6,
          fade,
        );
      } else if (scene == CelestialScene.constellation && i % 3 == 0) {
        paintPackPaw(canvas, at, 15, _light.withValues(alpha: fade * .7));
      } else {
        _star(
          canvas,
          at,
          3 + 5 * _hash(i, 11),
          (i.isEven ? _light : _second).withValues(alpha: fade),
        );
      }
    }
  }

  /// Shock wave, soft bloom and sparks when the card arrives.
  void _burst(Canvas canvas, double k) {
    final bloom = 1 - part(k, 0, .32);
    _glow(
      canvas,
      Offset.zero,
      _far * .8,
      Color.lerp(_light, Colors.white, .5)!,
      .8 * bloom * bloom,
    );
    for (var ring = 0; ring < 3; ring++) {
      final r = part(k, ring * .05, .42 + ring * .08);
      if (r <= 0 || r >= 1) continue;
      canvas.drawCircle(
        Offset.zero,
        30 + easeOut(r) * _far * (.62 - ring * .13),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 16 * (1 - r) + 1
          ..color = (ring.isEven ? _light : _second).withValues(
            alpha: .7 * (1 - r),
          ),
      );
    }
    if (k >= .75) return;
    final life = k / .75;
    final paint = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < 64; i++) {
      final a = i * 2.39996;
      final way = Offset(math.cos(a), math.sin(a));
      final speed = _far * (.2 + .42 * _hash(i, 5));
      final p = way * speed * easeOut(life) + Offset(0, 90 * life * life);
      paint
        ..color = [
          _light,
          _second,
          Colors.white,
        ][i % 3].withValues(alpha: (1 - life))
        ..strokeWidth = 1.5 + 2.5 * _hash(i, 6);
      canvas.drawLine(p, p - way * (22 * (1 - life)), paint);
    }
  }

  void _star(Canvas canvas, Offset at, double r, Color color) =>
      canvas.drawPath(
        Path()
          ..moveTo(at.dx, at.dy - r)
          ..quadraticBezierTo(at.dx, at.dy, at.dx + r, at.dy)
          ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy + r)
          ..quadraticBezierTo(at.dx, at.dy, at.dx - r, at.dy)
          ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy - r),
        Paint()..color = color,
      );

  void _feather(
    Canvas canvas,
    Offset at,
    double angle,
    double r,
    double alpha,
  ) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(angle);
    canvas.drawPath(
      Path()
        ..moveTo(-r, 0)
        ..quadraticBezierTo(0, -r * .75, r, 0)
        ..quadraticBezierTo(0, r * .45, -r, 0),
      Paint()..color = Colors.white.withValues(alpha: alpha),
    );
    canvas.drawLine(
      Offset(-r * 1.3, 0),
      Offset(r * .8, 0),
      Paint()
        ..color = _light.withValues(alpha: alpha)
        ..strokeWidth = 1,
    );
    canvas.restore();
  }

  // --- 1. The moon covers the sun, darkness, and the corona bursts --------
  /// Curtains of light that wave, gather over the middle and fall as one.
  void _aurora(Canvas canvas) {
    final show = smooth(part(t, .04, .22));
    final gather = easeIn(part(t, .42, celestialImpact));
    final fade = show * (1 - part(t, celestialImpact, .78));
    if (fade <= 0) return;
    final wide = screen.width * .75, tall = screen.height * .5;
    const tones = [
      Color(0xff6dffbe),
      Color(0xff59d9ff),
      Color(0xffb98bff),
      Color(0xffff8fd0),
    ];
    for (var sheet = 0; sheet < 4; sheet++) {
      final top = -tall * (.95 - sheet * .12);
      final edge = <Offset>[];
      for (var i = 0; i <= 26; i++) {
        final u = i / 26 * 2 - 1;
        final wave =
            math.sin(u * 4 + t * 16 + sheet * 1.7) * .5 +
            math.sin(u * 9 - t * 22 + sheet) * .22;
        edge.add(
          Offset(
            u * wide * mix(1, .1, gather),
            mix(top + tall * (.55 + .2 * wave), -40.0 + sheet * 26, gather),
          ),
        );
      }
      // Each fold is a strip that fades upwards by itself, like a real one.
      final points = <Offset>[], colors = <Color>[];
      for (var i = 0; i < edge.length; i++) {
        final fold = .45 + .55 * math.sin(i * 1.15 + t * 26 + sheet * 2).abs();
        final rise = tall * mix(.45 + .3 * fold, 1, gather);
        points
          ..add(edge[i] + Offset(0, tall * .035))
          ..add(edge[i])
          ..add(edge[i] - Offset(0, rise * .38))
          ..add(edge[i] - Offset(0, rise));
        final low = tones[sheet], high = tones[(sheet + 1) % 4];
        colors
          ..add(low.withValues(alpha: 0))
          ..add(low.withValues(alpha: .6 * fold * fade))
          ..add(high.withValues(alpha: .24 * fold * fade))
          ..add(high.withValues(alpha: 0));
      }
      canvas.drawVertices(
        ui.Vertices(
          ui.VertexMode.triangles,
          points,
          colors: colors,
          indices: [
            for (var i = 0; i < edge.length - 1; i++)
              for (var row = 0; row < 3; row++)
                for (final k in const [0, 1, 4, 1, 5, 4]) i * 4 + row + k,
          ],
        ),
        BlendMode.dst,
        Paint()..blendMode = BlendMode.plus,
      );
    }
    // Two cats of light run along the lowest curtain.
    for (var i = 0; i < 7; i++) {
      final k = (part(t, .12, .6) * 1.3 - i * .06).clamp(0.0, 1.0);
      if (k <= 0 || k >= 1) continue;
      for (final side in const [-1.0, 1.0]) {
        paintPackPaw(
          canvas,
          Offset(
            side * wide * (1 - k) * .9,
            -20 + math.sin(k * 9 + i) * 26 + (i.isEven ? 9 : -9),
          ),
          20,
          _light.withValues(alpha: .85 * fade * math.sin(k * math.pi)),
        );
      }
    }
    _glow(canvas, Offset.zero, 60 + 130 * gather, _light, .9 * gather * fade);
  }

  /// A clock as big as the sky: it stops, runs backwards and strikes.
  void _clock(Canvas canvas) {
    final show = backOut(part(t, .03, .2)).clamp(0.0, 1.2);
    final gone = part(t, celestialImpact, .76);
    final fade = math.min(1.0, show) * (1 - gone);
    if (fade <= 0) return;
    final r = math.min(screen.width, screen.height) * .43 * show;
    canvas.save();
    canvas.scale(1 + gone * .8);
    _glow(canvas, Offset.zero, r * 1.5, _light, .3 * fade);
    Paint line(Color color, double width, [double alpha = 1]) => Paint()
      ..color = color.withValues(alpha: alpha * fade)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width;
    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()..color = const Color(0xff2a1740).withValues(alpha: .82 * fade),
    );
    canvas.drawCircle(Offset.zero, r, line(_light, 7));
    canvas.drawCircle(Offset.zero, r * .9, line(_second, 1.6, .7));
    // Slow at first, then back in time faster and faster.
    final back = part(t, .28, celestialImpact);
    final spin = -math.pi * 2 * 5 * back * back * back;
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6 - math.pi / 2;
      final at = Offset(math.cos(a), math.sin(a)) * r * .77;
      final lit = part(back, i / 13, i / 13 + .1);
      paintPackPaw(
        canvas,
        at,
        (i % 3 == 0 ? r * .15 : r * .1) * (1 + .25 * lit),
        Color.lerp(_second, _light, lit)!.withValues(alpha: fade),
      );
    }
    // Gears behind the glass turn with the hands.
    for (final (at, size, way) in [
      (Offset(-r * .3, r * .26), r * .23, 1.0),
      (Offset(r * .12, r * .38), r * .16, -1.5),
    ]) {
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(spin * .3 * way);
      canvas.drawCircle(Offset.zero, size * .72, line(_light, 3, .4));
      for (var i = 0; i < 8; i++) {
        canvas.rotate(math.pi / 4);
        canvas.drawLine(
          Offset(size * .74, 0),
          Offset(size, 0),
          line(_light, 6, .4),
        );
      }
      canvas.restore();
    }
    void hand(double angle, double long, double wide) {
      canvas.save();
      canvas.rotate(angle);
      final shape = Path()
        ..moveTo(-wide, r * .08)
        ..lineTo(0, -long)
        ..lineTo(wide, r * .08)
        ..close();
      canvas.drawPath(
        shape,
        Paint()..color = Colors.white.withValues(alpha: fade),
      );
      canvas.drawPath(shape, line(_light, 2));
      canvas.restore();
    }

    hand(spin / 6 + 1.9 * (1 - back), r * .42, r * .045);
    hand(spin + .7 * (1 - back), r * .66, r * .032);
    canvas.drawCircle(
      Offset.zero,
      r * .06,
      Paint()..color = _light.withValues(alpha: fade),
    );
    canvas.restore();
    _glow(
      canvas,
      Offset.zero,
      r * back,
      Colors.white,
      .85 * easeIn(back) * fade,
    );
  }

  void _eclipse(Canvas canvas) {
    final cover = smooth(part(t, .04, .42));
    final dark = part(t, .3, .46);
    final open = part(t, celestialImpact - .02, .78);
    final fade = 1 - open;
    if (fade <= 0) return;
    final r =
        84.0 *
        (1 + easeIn(part(t, .56, celestialImpact)) * .16) *
        (1 + open * 1.6);
    canvas.drawRect(
      Rect.fromCircle(center: Offset.zero, radius: _far),
      Paint()
        ..color = const Color(0xff020108).withValues(alpha: .62 * dark * fade),
    );
    // Corona: tongues of light that breathe and grow during totality.
    final corona = Path();
    for (var i = 0; i <= 120; i++) {
      final a = i * math.pi / 60;
      final flame =
          1.16 +
          .2 * math.sin(a * 5 + t * 9).abs() * (.4 + dark) +
          .13 * math.sin(a * 11 - t * 14) * dark +
          .5 * part(t, .52, celestialImpact) * math.sin(a * 7 + t * 20).abs();
      final p = Offset(math.cos(a), math.sin(a)) * r * flame;
      i == 0 ? corona.moveTo(p.dx, p.dy) : corona.lineTo(p.dx, p.dy);
    }
    corona.close();
    _glow(canvas, Offset.zero, r * (2.4 + dark), _second, .5 * fade);
    canvas.drawPath(
      corona,
      Paint()
        ..color = _light.withValues(alpha: .85 * fade)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()..color = const Color(0xfffff4cf).withValues(alpha: fade),
    );
    final moon = Offset(-r * 2.5 * (1 - cover), -r * 1.1 * (1 - cover));
    canvas.drawCircle(
      moon,
      r * 1.01,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.3, -.3),
          colors: [
            const Color(0xff2b2140).withValues(alpha: fade),
            const Color(0xff07050f).withValues(alpha: fade),
          ],
        ).createShader(Rect.fromCircle(center: moon, radius: r)),
    );
    // Two cat eyes open on the dark face of the moon.
    final eyes = backOut(part(t, .44, .5)) * (1 - part(t, .6, celestialImpact));
    if (eyes > 0) {
      for (final side in [-1.0, 1.0]) {
        final at = Offset(side * r * .36, -r * .05);
        _glow(canvas, at, r * .4, _light, .5 * eyes);
        canvas.drawOval(
          Rect.fromCenter(center: at, width: r * .38, height: r * .34 * eyes),
          Paint()..color = _light,
        );
        canvas.drawOval(
          Rect.fromCenter(center: at, width: r * .08, height: r * .3 * eyes),
          Paint()..color = const Color(0xff120b1e),
        );
      }
    }
    // Diamond ring: the last point of light runs around the edge.
    final ring = part(t, .38, celestialImpact);
    if (ring > 0) {
      final a = -math.pi / 4 + ring * math.pi * 2;
      final at = Offset(math.cos(a), math.sin(a)) * r;
      _glow(canvas, at, 46, Colors.white, .9 * fade);
      _star(canvas, at, 30, Colors.white.withValues(alpha: fade));
    }
  }

  // --- 2. Meteor shower and one great comet that hits ---------------------
  void _comet(Canvas canvas) {
    const from = Offset(.62, -1);
    void trail(Offset at, double length, double wide, double alpha) {
      final way = from / from.distance;
      final side = Offset(-way.dy, way.dx) * wide;
      final end = at + way * length;
      canvas.drawPath(
        Path()
          ..moveTo(at.dx + side.dx, at.dy + side.dy)
          ..lineTo(end.dx, end.dy)
          ..lineTo(at.dx - side.dx, at.dy - side.dy)
          ..close(),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            colors: [
              Colors.white.withValues(alpha: alpha),
              _second.withValues(alpha: alpha * .7),
              _light.withValues(alpha: 0),
            ],
            stops: const [0, .25, 1],
          ).createShader(Rect.fromPoints(at, end)),
      );
    }

    for (var i = 0; i < 9; i++) {
      final k = part(t, .03 + i * .05, .2 + i * .05);
      if (k <= 0 || k >= 1) continue;
      final start = Offset(
        (_hash(i, 21) - .1) * screen.width,
        -screen.height * .55,
      );
      final at = start - from * (k * screen.height * 1.15);
      trail(at, 90 + 50 * _hash(i, 22), 2.6, math.sin(k * math.pi));
      _glow(canvas, at, 12, Colors.white, .9 * math.sin(k * math.pi));
    }
    final fall = part(t, .3, celestialImpact);
    if (fall > 0 && fall < 1) {
      final near = easeIn(fall);
      final at =
          from * (screen.height * .62 * (1 - near)) +
          Offset(math.sin(t * 160) * 3 * near, math.cos(t * 140) * 3 * near);
      final r = 7 + 44 * near;
      _glow(canvas, Offset.zero, _far * .5 * near, _second, .45 * near);
      trail(at, 230 + 380 * near, r * .98, .5);
      trail(at, 150 + 240 * near, r * .7, .95);
      _glow(canvas, at, r * 3, _light, .8);
      canvas.drawCircle(at, r, Paint()..color = const Color(0xfffffdf2));
      canvas.drawCircle(
        at + Offset(-r * .2, r * .22),
        r * .7,
        Paint()..color = _light.withValues(alpha: .55),
      );
      for (var i = 0; i < 16; i++) {
        final l = (t * 9 + _hash(i, 23)) % 1;
        final p =
            at +
            from * (l * 200 * (.4 + near)) +
            Offset((_hash(i, 24) - .5) * r * 2.6, 0);
        canvas.drawCircle(
          p,
          3.4 * (1 - l),
          Paint()..color = _second.withValues(alpha: 1 - l),
        );
      }
    }
    final crash = part(t, celestialImpact, .8);
    if (crash > 0 && crash < 1) {
      for (var i = 0; i < 18; i++) {
        final a = -math.pi * (.08 + .84 * _hash(i, 25));
        final go = _far * (.18 + .3 * _hash(i, 26)) * easeOut(crash);
        final p = Offset(
          math.cos(a) * go,
          math.sin(a) * go + 260 * crash * crash,
        );
        canvas.save();
        canvas.translate(p.dx, p.dy);
        canvas.rotate(i + crash * 9);
        canvas.drawPath(
          Path()
            ..moveTo(-6, -4)
            ..lineTo(5, -7)
            ..lineTo(8, 3)
            ..lineTo(-2, 7)
            ..close(),
          Paint()
            ..color = Color.lerp(
              _second,
              const Color(0xff5a4a66),
              crash,
            )!.withValues(alpha: 1 - crash),
        );
        canvas.restore();
      }
    }
  }

  // --- 3. A giant cat drawn by the stars tears the night open --------------
  static const _catStars = [
    Offset(-.62, -.12),
    Offset(-.7, -.86),
    Offset(-.28, -.52),
    Offset(.28, -.52),
    Offset(.7, -.86),
    Offset(.62, -.12),
    Offset(.56, .3),
    Offset(.24, .58),
    Offset(-.24, .58),
    Offset(-.56, .3),
    Offset(-.62, -.12),
  ];

  void _constellation(Canvas canvas) {
    final fade = 1 - part(t, celestialImpact, .76);
    if (fade <= 0) return;
    final wake = part(t, .36, .46);
    final near = easeIn(part(t, .5, celestialImpact));
    final scale =
        math.min(screen.width * .42, 175.0) * (1 + near * .55 + (1 - fade));
    Offset at(int i) => _catStars[i] * scale;
    final travel = smooth(part(t, .05, .36)) * (_catStars.length - 1);
    if (wake > 0) {
      final face = Path()
        ..addPolygon([for (var i = 0; i < 10; i++) at(i)], true);
      canvas.drawPath(
        face,
        Paint()
          ..shader = RadialGradient(
            colors: [
              _light.withValues(alpha: .3 * wake * fade),
              const Color(0xff5d6fd0).withValues(alpha: .16 * wake * fade),
            ],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: scale)),
      );
    }
    final line = Paint()
      ..color = _light.withValues(alpha: fade)
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    final halo = Paint()
      ..color = _light.withValues(alpha: .4 * fade)
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    for (var i = 0; i < _catStars.length - 1; i++) {
      final k = (travel - i).clamp(0.0, 1.0);
      if (k > 0) {
        final end = Offset.lerp(at(i), at(i + 1), k)!;
        canvas.drawLine(at(i), end, halo);
        canvas.drawLine(at(i), end, line);
        if (k < 1) _star(canvas, end, 20, Colors.white);
      }
      final lit = i <= travel;
      _star(
        canvas,
        at(i),
        lit ? 13 + 3 * math.sin(t * 30 + i) : 5,
        (lit ? _second : Colors.white).withValues(alpha: fade),
      );
    }
    if (wake <= 0) return;
    // It opens its eyes, narrows them and roars.
    final open = backOut(wake) * (1 - .45 * near);
    for (final side in [-1.0, 1.0]) {
      final eye = Offset(side * scale * .29, -scale * .08);
      _glow(canvas, eye, scale * .34, _second, .55 * open * fade);
      canvas.save();
      canvas.translate(eye.dx, eye.dy);
      canvas.rotate(side * (.12 + near * .28));
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: scale * .3,
          height: scale * .25 * open,
        ),
        Paint()..color = _second.withValues(alpha: fade),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: scale * (.12 - near * .07),
          height: scale * .23 * open,
        ),
        Paint()..color = const Color(0xff0a0c22).withValues(alpha: fade),
      );
      canvas.restore();
      for (var w = -1; w <= 1; w++) {
        canvas.drawLine(
          Offset(side * scale * .3, scale * (.2 + w * .05)),
          Offset(side * scale * (.78 + near * .1), scale * (.16 + w * .13)),
          line..strokeWidth = 1.6,
        );
      }
    }
    canvas.drawPath(
      Path()
        ..moveTo(-scale * .05, scale * .13)
        ..lineTo(scale * .05, scale * .13)
        ..lineTo(0, scale * .19)
        ..close(),
      Paint()..color = _second.withValues(alpha: fade),
    );
    final roar = backOut(part(t, .52, .6));
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, scale * (.27 + roar * .07)),
        width: scale * (.06 + roar * .22),
        height: scale * (.02 + roar * .24),
      ),
      Paint()..color = const Color(0xff0a0c22).withValues(alpha: fade),
    );
    if (roar > .3) {
      for (final side in [-1.0, 1.0]) {
        canvas.drawPath(
          Path()
            ..moveTo(side * scale * .085, scale * .24)
            ..lineTo(side * scale * .035, scale * .245)
            ..lineTo(side * scale * .055, scale * .32)
            ..close(),
          Paint()..color = Colors.white.withValues(alpha: fade),
        );
      }
    }
    // Claw marks cross the whole sky and the light comes through them.
    final claw = part(t, .575, celestialImpact);
    if (claw > 0) {
      for (var i = 0; i < 4; i++) {
        final x = (i - 1.5) * 62.0;
        final a = Offset(x + 120, -screen.height * .48);
        final b = Offset.lerp(
          a,
          Offset(x - 120, screen.height * .48),
          easeOut(claw),
        )!;
        final wide = 10 + 26 * (1 - fade);
        canvas.drawPath(
          Path()
            ..moveTo(a.dx, a.dy)
            ..quadraticBezierTo(
              (a.dx + b.dx) / 2 + wide,
              (a.dy + b.dy) / 2,
              b.dx,
              b.dy,
            )
            ..quadraticBezierTo(
              (a.dx + b.dx) / 2 - wide,
              (a.dy + b.dy) / 2,
              a.dx,
              a.dy,
            ),
          Paint()..color = const Color(0xfffffbe8).withValues(alpha: fade),
        );
      }
    }
  }

  // --- 4. A galaxy that swallows the stars and explodes --------------------
  void _portal(Canvas canvas) {
    final grow = backOut(part(t, .03, .22));
    final collapse = easeIn(part(t, .5, celestialImpact));
    final after = part(t, celestialImpact, .8);
    final r =
        mix(math.min(screen.width * .56, 230), 5, collapse) *
        grow *
        (1 + after * 5);
    final fade = 1 - after;
    if (fade <= 0 || r <= 0) return;
    final spin = t * 7 + easeIn(part(t, .1, celestialImpact)) * 16;
    _glow(canvas, Offset.zero, r * 1.7, _light, .4 * fade);
    canvas.save();
    canvas.rotate(-.35);
    canvas.scale(1, mix(.62, 1, part(t, .1, .5)));
    final dot = Paint();
    for (var arm = 0; arm < 4; arm++) {
      for (var i = 0; i < 46; i++) {
        final k = i / 46;
        final a = arm * math.pi / 2 + k * 4.6 - spin;
        final jitter = (_hash(i + arm * 50, 31) - .5) * .16;
        final p =
            Offset(math.cos(a + jitter), math.sin(a + jitter)) *
            r *
            (.2 + .8 * k + jitter * .3);
        dot.color = Color.lerp(
          Colors.white,
          arm.isEven ? _light : _second,
          math.min(1, k * 1.6),
        )!.withValues(alpha: (1 - k * .75) * fade);
        canvas.drawCircle(
          p,
          (1 - k) * r * .035 + 1.4 + _hash(i, 32) * 1.6,
          dot,
        );
      }
    }
    canvas.restore();
    canvas.drawCircle(
      Offset.zero,
      r * .27,
      Paint()
        ..color = const Color(
          0xff05010c,
        ).withValues(alpha: fade * (1 - collapse)),
    );
    canvas.drawCircle(
      Offset.zero,
      r * .29,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .045
        ..color = Colors.white.withValues(alpha: .9 * fade),
    );
    // Lightning towards the core while it gives way.
    final storm = part(t, .32, celestialImpact);
    if (storm > 0 && storm < 1) {
      final flash = (t * 34).floor();
      final bolt = Paint()
        ..color = _second.withValues(alpha: .85)
        ..strokeWidth = 2.2
        ..style = PaintingStyle.stroke;
      for (var i = 0; i < 5; i++) {
        final a = _hash(i, flash % 97) * math.pi * 2;
        final path = Path();
        for (var s = 0; s <= 7; s++) {
          final d = mix(math.min(screen.width * .62, 260), r * .3, s / 7);
          final w = a + (_hash(i * 9 + s, flash % 89) - .5) * .32;
          final p = Offset(math.cos(w), math.sin(w)) * d;
          s == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
        }
        canvas.drawPath(path, bolt);
      }
    }
    if (collapse > .6 && after == 0) {
      final k = (collapse - .6) / .4;
      _star(canvas, Offset.zero, 40 + 120 * k, Colors.white);
      _glow(canvas, Offset.zero, 90 * k, Colors.white, k);
    }
  }

  // --- 5. Golden doors, a paw-shaped lock and the light behind -------------
  void _gate(Canvas canvas) {
    final arrive = easeOut(part(t, .02, .2));
    final open = easeIn(part(t, .5, .74));
    final fade = 1 - part(t, .7, .8);
    if (fade <= 0) return;
    final tremble =
        math.sin(t * 190) * 3 * part(t, .38, .5) * (t < .52 ? 1 : 0);
    final w = math.min(screen.width * .36, 145.0), h = w * 2.15;
    canvas.save();
    canvas.translate(tremble, (1 - arrive) * 70);
    // Light through the crack, wider as the doors part.
    final crack = part(t, .34, .5);
    if (crack > 0) {
      final half = 3 + 5 * crack + open * w;
      _glow(
        canvas,
        Offset.zero,
        h * (.45 + .6 * open + .2 * crack),
        const Color(0xfffff3cf),
        .85 * crack * fade,
      );
      final beam = Path()
        ..moveTo(-half, -h * .52)
        ..lineTo(half, -h * .52)
        ..lineTo(half * 2.4 + 24 * crack, h)
        ..lineTo(-half * 2.4 - 24 * crack, h)
        ..close();
      canvas.drawPath(
        beam,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xfffffbe9).withValues(alpha: .9 * crack * fade),
              const Color(0x00fffbe9),
            ],
          ).createShader(beam.getBounds()),
      );
    }
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(side * w, 0);
      // Each leaf turns on its hinge: narrower and leaning as it opens.
      final leaf = Matrix4.identity()
        ..scaleByDouble(math.max(.06, math.cos(open * 1.5)), 1, 1, 1);
      leaf.setEntry(1, 0, -side * open * .22);
      canvas.transform(leaf.storage);
      canvas.scale(side, 1);
      final door = Path()
        ..moveTo(0, h * .5)
        ..lineTo(0, -h * .3)
        ..quadraticBezierTo(-w * .1, -h * .5, -w, -h * .56)
        ..lineTo(-w, h * .5)
        ..close();
      final bounds = door.getBounds();
      final alpha = arrive * fade;
      canvas.drawPath(
        door,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              for (final c in const [
                Color(0xfffff0bf),
                Color(0xffd9a24a),
                Color(0xff8a5a2c),
              ])
                c.withValues(alpha: alpha),
            ],
          ).createShader(bounds),
      );
      canvas.clipPath(door);
      final carve = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = const Color(0xff7a4b22).withValues(alpha: .75 * alpha);
      canvas.drawPath(door, carve..strokeWidth = 7);
      carve.strokeWidth = 2.5;
      for (final (top, tall) in [(-.33, .24), (-.02, .2), (.24, .19)]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(-w * .84, h * top, w * .66, h * tall),
            const Radius.circular(10),
          ),
          carve,
        );
      }
      paintPackPaw(
        canvas,
        Offset(-w * .51, -h * .21),
        w * .34,
        const Color(0xfffff6d6).withValues(alpha: .85 * alpha),
      );
      _star(
        canvas,
        Offset(-w * .51, h * .08),
        w * .16,
        const Color(0xfffff6d6).withValues(alpha: .8 * alpha),
      );
      _star(
        canvas,
        Offset(-w * .51, h * .335),
        w * .16,
        const Color(0xfffff6d6).withValues(alpha: .8 * alpha),
      );
      canvas.restore();
    }
    // The seal turns like a safe, glows and falls apart.
    final broken = part(t, .48, .62);
    final turn =
        smooth(part(t, .2, .32)) * math.pi * 1.5 -
        smooth(part(t, .34, .44)) * math.pi * .9;
    if (broken < 1) {
      for (final side in [-1.0, 1.0]) {
        canvas.save();
        canvas.translate(
          side * 90 * broken,
          150 * broken * broken - 26 * broken,
        );
        canvas.rotate(side * broken * 1.6);
        canvas.clipRect(
          side < 0
              ? const Rect.fromLTRB(-60, -60, 0, 60)
              : const Rect.fromLTRB(0, -60, 60, 60),
        );
        canvas.rotate(turn);
        final alpha = arrive * (1 - broken);
        canvas.drawCircle(
          Offset.zero,
          38,
          Paint()..color = const Color(0xff4a6fb0).withValues(alpha: alpha),
        );
        canvas.drawCircle(
          Offset.zero,
          38,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6
            ..color = _light.withValues(alpha: alpha),
        );
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4;
          canvas.drawCircle(
            Offset(math.cos(a), math.sin(a)) * 38,
            3.4,
            Paint()..color = const Color(0xff7a4b22).withValues(alpha: alpha),
          );
        }
        paintPackPaw(
          canvas,
          Offset.zero,
          40,
          Colors.white.withValues(alpha: alpha),
        );
        canvas.restore();
      }
      _glow(
        canvas,
        Offset.zero,
        80,
        Colors.white,
        .7 * part(t, .4, .5) * (1 - broken),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(CelestialScenePainter old) =>
      old.t != t ||
      old.scene != scene ||
      old.screen != screen ||
      old.center != center;
}
