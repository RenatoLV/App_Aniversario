import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../sprite_cache.dart';
import '../space_invaders_game.dart';
import 'space_ink.dart';

/// Everything a house cat distrusts, back for revenge from outer space.
class SpaceFoesArt {
  /// Everything in a formation repeats after this many seconds, so its frames
  /// can be kept. Any speed below must be a multiple of [_turn].
  static const _turn = 7 / 3, _loop = 2 * math.pi / _turn, _frames = 48;

  /// Same as [enemy], copying the frames already drawn. A formation is about
  /// six hundred strokes without it.
  static void sprite(
    Canvas canvas,
    SpaceEnemy e,
    double t,
    SpriteCache sprites,
  ) {
    if (!e.isFormation || e.flash > 0) return enemy(canvas, e, t);
    final phase = ((t + e.baseX / 7) / _loop * _frames).floor() % _frames;
    sprites.paint(
      canvas,
      (e.kind, e.hp == e.maxHp ? 0 : e.hp, phase),
      const Rect.fromLTRB(-23, -23, 23, 23),
      (c) => _paint(SpaceInk(c), e, phase * _loop / _frames, t),
      maxScale: 4,
    );
  }

  /// [t] is 0 with reduced motion, so nothing here moves by itself.
  static void enemy(Canvas canvas, SpaceEnemy e, double t) => _paint(
    SpaceInk(canvas, flash: e.flash > 0),
    e,
    // Neighbors do not move at the same time.
    e.isFormation ? t + e.baseX / 7 : t,
    t,
  );

  static void _paint(SpaceInk ink, SpaceEnemy e, double t, double real) {
    final beat = math.sin(t * 7 + (e.isFormation ? 0 : e.baseX));
    final hurt = e.hp < e.maxHp;
    switch (e.kind) {
      case SpaceEnemyKind.yarn:
        _yarn(ink, 12, const Color(0xffb57bff), const Color(0xffe6ccff), t);
        ink.eyes(
          const Offset(0, 1),
          4.6,
          4,
          mood: -1,
          look: const Offset(0, .8),
        );
      case SpaceEnemyKind.miniYarn:
        _yarn(ink, 8.5, const Color(0xffff8fcf), const Color(0xffffd3ee), t);
        ink.eyes(const Offset(0, .5), 3.2, 2.8, look: const Offset(0, .6));
      case SpaceEnemyKind.fish:
        _tinFish(ink, beat, t);
      case SpaceEnemyKind.alienCat:
        _alienCat(ink, beat, t, hurt);
      case SpaceEnemyKind.splitter:
        _bell(ink, beat, hurt);
      case SpaceEnemyKind.diver:
        _feather(ink, beat);
      case SpaceEnemyKind.shielded:
        _cucumber(ink, e);
      case SpaceEnemyKind.bomber:
        _vacuum(ink, t, hurt);
      case SpaceEnemyKind.meteor:
        _kibble(ink, e, real);
      case SpaceEnemyKind.ufo:
        _dish(ink, t);
      default:
        break;
    }
  }

  static void _yarn(
    SpaceInk ink,
    double r,
    Color base,
    Color thread,
    double t,
  ) {
    ink.line(
      Path()
        ..moveTo(r * .6, r * .7)
        ..quadraticBezierTo(
          r * 1.5 + math.sin(t * 2 * _turn) * 2,
          r * .9,
          r * 1.2,
          r * 1.45 + math.cos(t * 2 * _turn) * 2,
        ),
      thread,
      r * .16,
    );
    ink.dot(Offset.zero, r, base);
    if (ink.flash) return;
    ink.canvas
      ..save()
      ..clipPath(
        Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: r)),
      )
      ..rotate(t * _turn / 3);
    for (final a in const [0.0, math.pi * 2 / 3, math.pi * 4 / 3]) {
      ink.canvas
        ..save()
        ..rotate(a);
      for (var i = 0; i < 3; i++) {
        ink.line(
          Path()..addArc(
            Rect.fromCenter(
              center: Offset(0, r * (.55 + i * .24)),
              width: r * 2,
              height: r * 1.1,
            ),
            math.pi,
            math.pi,
          ),
          thread,
          r * .09,
        );
      }
      ink.canvas.restore();
    }
    ink.canvas.restore();
  }

  /// A wind-up tin fish: the key on its back never stops.
  static void _tinFish(SpaceInk ink, double beat, double t) {
    const tin = Color(0xffff9a52), dark = Color(0xffd66a35);
    ink.canvas
      ..save()
      ..translate(2, -10)
      ..scale(math.cos(t * 7).abs() * .8 + .2, 1);
    ink
      ..dot(const Offset(-3.4, -2.5), 2.6, const Color(0xffffe28a))
      ..dot(const Offset(3.4, -2.5), 2.6, const Color(0xffffe28a));
    ink.canvas.restore();
    ink.poly([
      const Offset(8, 0),
      Offset(17, -8 + beat * 2),
      const Offset(14, 0),
      Offset(17, 8 + beat * 2),
    ], dark);
    ink.oval(const Rect.fromLTWH(-15, -9, 26, 18), tin);
    ink.line(
      Path()
        ..moveTo(2, -8)
        ..quadraticBezierTo(-2, 0, 2, 8),
      dark,
      1.6,
    );
    for (final y in [-4.0, 0.0, 4.0]) {
      ink.dot(Offset(5, y), 1, SpaceInk.cream, outline: false);
    }
    ink
      ..dot(const Offset(-7, -2), 4.2, Colors.white)
      ..dot(const Offset(-7.6, -1.2), 2, SpaceInk.plum, outline: false);
    ink.line(
      Path()
        ..moveTo(-13, 4)
        ..lineTo(-10.5, 2.6)
        ..lineTo(-9, 5)
        ..lineTo(-6.5, 3.4),
      SpaceInk.plum,
      1.3,
    );
  }

  static void _alienCat(SpaceInk ink, double beat, double t, bool hurt) {
    const skin = Color(0xff7fe36f);
    for (final side in [-1.0, 1.0]) {
      ink.line(
        Path()
          ..moveTo(side * 4, -9)
          ..quadraticBezierTo(side * 5, -15, side * 9 + beat, -16),
        SpaceInk.plum,
        1.4,
      );
      ink.dot(Offset(side * 9 + beat, -16), 2, const Color(0xffff8fcf));
    }
    ink
      ..shape(SpaceInk.ears(const Offset(0, -4), 10, 10), skin)
      ..oval(const Rect.fromLTWH(-11, -10, 22, 17), skin)
      ..eyes(
        const Offset(0, -2),
        5,
        4,
        iris: const Color(0xff2f5d3a),
        mood: hurt ? -1 : 0,
      );
    ink.oval(const Rect.fromLTWH(-17, 4, 34, 9), const Color(0xff8c6bd6));
    for (var i = -1; i <= 1; i++) {
      ink.dot(
        Offset(i * 9.0, 8.5),
        1.8,
        math.sin(t * 7 + i * 2) > 0
            ? const Color(0xffffe28a)
            : const Color(0xff5a3f99),
        outline: false,
      );
    }
  }

  /// A jingle bell that opens in two.
  static void _bell(SpaceInk ink, double beat, bool hurt) {
    ink.canvas.rotate(beat * .14);
    ink
      ..dot(const Offset(0, -12), 3, const Color(0xffff6f91))
      ..dot(Offset.zero, 11.5, const Color(0xffffcf4d))
      ..box(
        const Rect.fromLTWH(-12.5, -2.2, 25, 4.4),
        2.2,
        const Color(0xffe59a2f),
      )
      ..eyes(const Offset(0, -5.4), 4, 2.8, mood: hurt ? -1 : 0)
      ..line(
        Path()
          ..moveTo(0, 5)
          ..lineTo(0, 10.5),
        SpaceInk.plum,
        2,
      )
      ..dot(const Offset(0, 5.4), 2, SpaceInk.plum, outline: false);
  }

  /// The feather toy, diving beak first.
  static void _feather(SpaceInk ink, double beat) {
    for (final (a, c) in const [
      (-.55, Color(0xffff9f5c)),
      (.55, Color(0xff8a7bff)),
      (0.0, Color(0xffff5f7e)),
    ]) {
      ink.canvas
        ..save()
        ..rotate(a + beat * .1);
      ink.shape(
        Path()
          ..moveTo(0, 2)
          ..quadraticBezierTo(-8, -9, 0, -19)
          ..quadraticBezierTo(8, -9, 0, 2),
        c,
      );
      ink.line(
        Path()
          ..moveTo(0, 0)
          ..lineTo(0, -14),
        SpaceInk.cream,
        1.1,
      );
      ink.canvas.restore();
    }
    ink
      ..poly(const [
        Offset(-4, 9),
        Offset(4, 9),
        Offset(0, 16),
      ], const Color(0xffffcf4d))
      ..dot(const Offset(0, 4), 7.5, const Color(0xffff5f7e))
      ..eyes(const Offset(0, 3), 3.4, 2.8, mood: -1, look: const Offset(0, .7));
  }

  /// The cucumber. It knows what it does to cats, hence the sunglasses.
  static void _cucumber(SpaceInk ink, SpaceEnemy e) {
    const skin = Color(0xff57b64a);
    ink.box(const Rect.fromLTWH(-9.5, -16, 19, 30), 9.5, skin);
    for (final (x, y) in const [
      (-5.0, -11.0),
      (4.0, -13.0),
      (-6.0, 4.0),
      (6.0, 1.0),
      (2.0, -9.0),
    ]) {
      ink.dot(Offset(x, y), 1.1, const Color(0xffa8e58a), outline: false);
    }
    ink
      ..box(
        const Rect.fromLTWH(-9, -7, 8, 6),
        2.4,
        SpaceInk.plum,
        outline: false,
      )
      ..box(
        const Rect.fromLTWH(1, -7, 8, 6),
        2.4,
        SpaceInk.plum,
        outline: false,
      )
      ..line(
        Path()
          ..moveTo(-9, -6)
          ..lineTo(9, -6),
        SpaceInk.plum,
        1.6,
      )
      ..line(
        Path()
          ..moveTo(-7, -5.4)
          ..lineTo(-4.5, -5.4),
        Colors.white,
        1.1,
      );
    if (e.hp < 2) {
      ink.line(
        Path()..addArc(const Rect.fromLTWH(-4, 3, 8, 6), math.pi, math.pi),
        SpaceInk.plum,
        1.5,
      );
      return;
    }
    // A pot lid for a shield; it cracks before it falls.
    ink
      ..oval(const Rect.fromLTWH(-15, 3, 30, 11), const Color(0xffb7c7de))
      ..dot(const Offset(0, 7), 2.6, const Color(0xff5c6c8f));
    if (e.hp < e.maxHp) {
      ink.line(
        Path()
          ..moveTo(-9, 5)
          ..lineTo(-5, 9)
          ..lineTo(-7, 13),
        SpaceInk.plum,
        1.3,
      );
    }
  }

  /// The vacuum cleaner, natural enemy of every nap.
  static void _vacuum(SpaceInk ink, double t, bool hurt) {
    for (final side in [-1.0, 1.0]) {
      ink.canvas
        ..save()
        ..translate(side * 13, 8)
        ..rotate(t * _turn * 23 / 6 * side);
      for (var i = 0; i < 3; i++) {
        ink.canvas.rotate(math.pi / 3);
        ink.line(
          Path()
            ..moveTo(-4.5, 0)
            ..lineTo(4.5, 0),
          const Color(0xffffe28a),
          1.4,
        );
      }
      ink.canvas.restore();
    }
    ink
      ..box(const Rect.fromLTWH(-16, -10, 32, 19), 9, const Color(0xffa463e0))
      ..box(const Rect.fromLTWH(-12, 5, 24, 6), 3, const Color(0xff4b2f70))
      ..box(
        const Rect.fromLTWH(-11, -7, 22, 9),
        4.5,
        SpaceInk.plum,
        outline: false,
      );
    final scan = math.sin(t * _turn) * 5;
    for (final side in [-1.0, 1.0]) {
      ink.dot(
        Offset(scan + side * 3, -2.5),
        2,
        hurt ? const Color(0xffff5f7e) : const Color(0xff8df7ff),
        outline: false,
      );
    }
  }

  static void _kibble(SpaceInk ink, SpaceEnemy e, double t) {
    final heading = math.atan2(e.vy, e.vx) - math.pi / 2;
    ink.canvas
      ..save()
      ..rotate(heading);
    for (final (w, len, c) in const [
      (9.0, 34.0, Color(0x88ff7a4d)),
      (5.5, 24.0, Color(0xccffd766)),
    ]) {
      ink.shape(
        Path()
          ..moveTo(-w, -2)
          ..quadraticBezierTo(0, -len - math.sin(t * 20) * 4, w, -2)
          ..close(),
        c,
        outline: false,
      );
    }
    ink.canvas
      ..restore()
      ..save()
      ..rotate(t == 0 ? 0 : e.age * 2.4);
    // Fish-shaped, as the good brands do.
    ink
      ..poly(const [
        Offset(6, 0),
        Offset(15, -8),
        Offset(15, 8),
      ], const Color(0xffb5773f))
      ..oval(const Rect.fromLTWH(-13, -9, 23, 18), const Color(0xffd29555))
      ..dot(const Offset(-6, -2), 1.7, const Color(0xff8a552a), outline: false)
      ..dot(const Offset(0, 3), 2, const Color(0xff8a552a), outline: false)
      ..dot(const Offset(3, -4), 1.5, const Color(0xff8a552a), outline: false);
    ink.canvas.restore();
  }

  /// The flying dish. An actual dish.
  static void _dish(SpaceInk ink, double t) {
    for (final (x, y) in const [
      (-8.0, -5.0),
      (0.0, -8.0),
      (8.0, -5.0),
      (-3.0, -4.0),
      (4.0, -4.0),
    ]) {
      ink.dot(Offset(x, y), 4, const Color(0xffc98a4e));
    }
    ink
      ..poly(const [
        Offset(-19, -3),
        Offset(19, -3),
        Offset(13, 10),
        Offset(-13, 10),
      ], const Color(0xfff2546e))
      ..box(const Rect.fromLTWH(-21, -5, 42, 5), 2.5, const Color(0xffff8ba0))
      ..paw(const Offset(0, 4.5), 5, SpaceInk.cream);
    for (final side in [-1.0, 1.0]) {
      ink.dot(
        Offset(side * 10, 4),
        1.8,
        math.sin(t * 9 + side) > 0
            ? const Color(0xffffe28a)
            : const Color(0xffa52f4b),
        outline: false,
      );
    }
  }

  /// [rage] goes from 0 to 1 while the boss throws its tantrum; [charge] glows
  /// just before a shot.
  static void boss(
    Canvas canvas,
    SpaceEnemyKind kind, {
    required double t,
    required bool angry,
    bool flash = false,
    double rage = 0,
    double charge = 0,
    Offset look = Offset.zero,
  }) {
    final ink = SpaceInk(canvas, flash: flash, weight: 2.3);
    if (angry && t > 0) {
      for (var i = 0; i < 3; i++) {
        final p = (t * .9 + i / 3) % 1;
        final x = (i - 1) * 26.0;
        canvas.drawCircle(
          Offset(x + math.sin(t * 6 + i) * 4, -34 - p * 26),
          5 * (1 - p) + 2,
          Paint()
            ..color = const Color(0xffffb3c2).withValues(alpha: .6 * (1 - p)),
        );
      }
    }
    if (rage > 0) {
      canvas.rotate(math.sin(t * 46) * .07);
      final s = 1 + .16 * math.sin(rage * math.pi);
      canvas.scale(s, s);
    }
    switch (kind) {
      case SpaceEnemyKind.megaYarn:
        _megaYarn(ink, t, angry, look);
      case SpaceEnemyKind.cyberFish:
        _kingFish(ink, t, angry, charge, look);
      case SpaceEnemyKind.alienMothership:
        _motherAlien(ink, t, angry, look);
      case SpaceEnemyKind.churuMech:
        _sleigh(ink, t, angry, charge);
      default:
        _emperor(ink, t, angry, charge, look);
    }
    if (charge > 0) {
      canvas.drawCircle(
        const Offset(0, 28),
        13 + 9 * charge,
        Paint()
          // A gradient glows like a blur, without its extra pass.
          ..shader =
              RadialGradient(
                colors: [
                  const Color(0xffffe28a).withValues(alpha: .7 * charge),
                  const Color(0xffffe28a).withValues(alpha: .5 * charge),
                  const Color(0x00ffe28a),
                ],
                stops: const [0, .45, 1],
              ).createShader(
                Rect.fromCircle(
                  center: const Offset(0, 28),
                  radius: 13 + 9 * charge,
                ),
              ),
      );
    }
  }

  static void _mouth(SpaceInk ink, Offset at, double w, double open) {
    ink.shape(
      Path()
        ..moveTo(at.dx - w, at.dy)
        ..quadraticBezierTo(at.dx, at.dy + 3 + open, at.dx + w, at.dy)
        ..quadraticBezierTo(at.dx, at.dy - 2, at.dx - w, at.dy)
        ..close(),
      const Color(0xff6b1f3f),
      outline: false,
    );
    for (final side in [-1.0, 1.0]) {
      ink.poly(
        [
          Offset(at.dx + side * w * .62, at.dy - .5),
          Offset(at.dx + side * w * .3, at.dy - .5),
          Offset(at.dx + side * w * .46, at.dy + 5),
        ],
        Colors.white,
        outline: false,
      );
    }
  }

  static void _megaYarn(SpaceInk ink, double t, bool angry, Offset look) {
    // Knitting needles, crossed like bones.
    for (final side in [-1.0, 1.0]) {
      ink.canvas
        ..save()
        ..rotate(side * .85);
      ink
        ..box(const Rect.fromLTWH(-2, -52, 4, 96), 2, const Color(0xffd9e4f5))
        ..dot(const Offset(0, -52), 5, const Color(0xffff6f91));
      ink.canvas.restore();
    }
    for (var i = 0; i < 3; i++) {
      final a = t * 2.4 + i * 2.1;
      final at = Offset(math.cos(a) * 47, math.sin(a) * 17 + 4);
      ink.line(
        Path()
          ..moveTo(0, 6)
          ..quadraticBezierTo(at.dx * .5, at.dy + 14, at.dx, at.dy),
        const Color(0xffe6ccff),
        1.6,
      );
      ink.dot(
        at,
        7,
        i == 1 ? const Color(0xff8de0ff) : const Color(0xffff9de2),
      );
    }
    _yarn(
      ink,
      32,
      angry ? const Color(0xffe0548f) : const Color(0xff9d5cf0),
      angry ? const Color(0xffffb8d2) : const Color(0xffdcc0ff),
      t * 1.4,
    );
    ink.eyes(const Offset(0, -4), 12, 9.5, mood: -1, look: look);
    _mouth(ink, const Offset(0, 11), 13, angry ? 12 : 6);
  }

  static void _kingFish(
    SpaceInk ink,
    double t,
    bool angry,
    double charge,
    Offset look,
  ) {
    final beat = math.sin(t * 6);
    const plate = Color(0xff7f93b8);
    final body = angry ? const Color(0xffff5d4d) : const Color(0xffff8f47);
    ink.poly([
      const Offset(28, 0),
      Offset(54, -22 + beat * 5),
      const Offset(46, 0),
      Offset(54, 22 + beat * 5),
    ], const Color(0xffd65a2f));
    ink.poly([
      const Offset(-6, -20),
      Offset(8, -36 + beat * 2),
      const Offset(20, -16),
    ], const Color(0xffd65a2f));
    ink.oval(const Rect.fromLTWH(-42, -25, 78, 50), body);
    // Armor plates with rivets.
    ink.shape(
      Path()
        ..moveTo(4, -24)
        ..quadraticBezierTo(16, 0, 4, 24)
        ..quadraticBezierTo(34, 20, 35, 0)
        ..quadraticBezierTo(34, -20, 4, -24)
        ..close(),
      plate,
    );
    for (final y in [-14.0, 0.0, 14.0]) {
      ink.dot(Offset(17, y), 2, SpaceInk.cream, outline: false);
    }
    ink
      ..dot(const Offset(-17, -7), 11, plate)
      ..dot(const Offset(-17, -7), 8, Colors.white, outline: false)
      ..dot(
        const Offset(-17, -7) + look * 1.5,
        5,
        angry ? const Color(0xffff2f4d) : const Color(0xff2fb8c9),
        outline: false,
      )
      ..dot(
        const Offset(-17, -7) + look * 1.5,
        2.6,
        SpaceInk.plum,
        outline: false,
      );
    if (angry) {
      ink.line(
        Path()
          ..moveTo(-30, -20)
          ..lineTo(-6, -13),
        SpaceInk.plum,
        4,
      );
    }
    final jaw = 5 + charge * 9 + (angry ? 3 : 0);
    ink.shape(
      Path()
        ..moveTo(-41, 6)
        ..quadraticBezierTo(-24, 6, -8, 9)
        ..quadraticBezierTo(-20, 12 + jaw, -36, 8 + jaw)
        ..close(),
      const Color(0xff6b1f3f),
    );
    for (var i = 0; i < 5; i++) {
      final x = -36.0 + i * 5.5;
      ink.poly(
        [Offset(x, 6), Offset(x + 4.6, 6.6), Offset(x + 2.3, 11)],
        Colors.white,
        outline: false,
      );
    }
    _crown(ink, const Offset(-14, -26), 11);
  }

  static void _crown(SpaceInk ink, Offset at, double w) {
    ink.poly([
      at + Offset(-w, 2),
      at + Offset(-w * 1.15, -w),
      at + Offset(-w * .45, -w * .4),
      at + Offset(0, -w * 1.35),
      at + Offset(w * .45, -w * .4),
      at + Offset(w * 1.15, -w),
      at + Offset(w, 2),
    ], const Color(0xffffd34d));
    ink.dot(
      at + Offset(0, -w * .3),
      w * .18,
      const Color(0xffff4f7b),
      outline: false,
    );
  }

  static void _motherAlien(SpaceInk ink, double t, bool angry, Offset look) {
    final skin = angry ? const Color(0xffb6e84f) : const Color(0xff6fdc7a);
    for (final side in [-1.0, 1.0]) {
      final wave = math.sin(t * 4 + side) * 5;
      // Paws dangling below the saucer.
      ink
        ..line(
          Path()
            ..moveTo(side * 24, 16)
            ..quadraticBezierTo(side * 38, 26 + wave, side * 34, 34 + wave),
          SpaceInk.plum,
          10,
        )
        ..line(
          Path()
            ..moveTo(side * 24, 16)
            ..quadraticBezierTo(side * 38, 26 + wave, side * 34, 34 + wave),
          skin,
          6,
        );
      ink.line(
        Path()
          ..moveTo(side * 10, -28)
          ..quadraticBezierTo(side * 14, -44, side * 26 + wave * .5, -46),
        SpaceInk.plum,
        2.4,
      );
      ink.dot(Offset(side * 26 + wave * .5, -46), 4.5, const Color(0xffff8fcf));
    }
    ink
      ..shape(SpaceInk.ears(const Offset(0, -10), 27, 27), skin)
      ..oval(const Rect.fromLTWH(-29, -31, 58, 44), skin);
    for (var i = 0; i < 2; i++) {
      ink.line(
        Path()
          ..moveTo(-7, -25.0 + i * 4)
          ..quadraticBezierTo(0, -28.0 + i * 4, 7, -25.0 + i * 4),
        const Color(0x882b6b3a),
        1.6,
      );
    }
    ink
      ..eyes(
        const Offset(0, -9),
        13,
        10,
        iris: angry ? const Color(0xffff4f7b) : const Color(0xffd9a6ff),
        mood: angry ? -1 : 0,
        look: look,
      )
      ..poly(
        const [Offset(-3, 1), Offset(3, 1), Offset(0, 4)],
        const Color(0xffff8fcf),
        outline: false,
      );
    ink.oval(const Rect.fromLTWH(-50, 6, 100, 22), const Color(0xff8c6bd6));
    ink.oval(
      const Rect.fromLTWH(-36, 6, 72, 9),
      const Color(0xffb79cf0),
      outline: false,
    );
    for (var i = -3; i <= 3; i++) {
      ink.dot(
        Offset(i * 13.0, 20 - i.abs() * 1.2),
        3,
        math.sin(t * 9 + i) > 0
            ? const Color(0xffffe28a)
            : const Color(0xff5a3f99),
        outline: false,
      );
    }
    // Glass dome.
    ink.line(
      Path()..addArc(
        const Rect.fromLTWH(-37, -42, 74, 92),
        math.pi * 1.08,
        math.pi * .84,
      ),
      const Color(0x66d8fff4),
      2.4,
    );
  }

  /// A sleigh with churu cannons, pulled by nobody's good intentions.
  static void _sleigh(SpaceInk ink, double t, bool angry, double charge) {
    for (final side in [-1.0, 1.0]) {
      ink.canvas
        ..save()
        ..translate(side * 38, 4)
        ..rotate(side * -.18);
      final kick = charge * 4;
      ink
        ..box(Rect.fromLTWH(-7, -18 - kick, 14, 40), 4, const Color(0xffffc2dc))
        ..box(
          Rect.fromLTWH(-7, -11 - kick, 14, 5),
          0,
          const Color(0xffd6407f),
          outline: false,
        )
        ..paw(Offset(0, 6 - kick), 5, const Color(0xffd6407f))
        ..box(Rect.fromLTWH(-5, 20 - kick, 10, 5), 2, SpaceInk.cream);
      ink.canvas.restore();
    }
    ink.shape(
      Path()
        ..moveTo(-34, -8)
        ..lineTo(34, -8)
        ..quadraticBezierTo(36, 22, 18, 24)
        ..lineTo(-18, 24)
        ..quadraticBezierTo(-36, 22, -34, -8)
        ..close(),
      const Color(0xffd63a48),
    );
    ink.line(
      Path()
        ..moveTo(-31, 8)
        ..quadraticBezierTo(0, 20, 31, 8),
      const Color(0xffffd34d),
      3.4,
    );
    ink.line(
      Path()
        ..moveTo(-40, 24)
        ..quadraticBezierTo(-36, 33, -22, 32)
        ..lineTo(22, 32)
        ..quadraticBezierTo(36, 33, 40, 24),
      SpaceInk.plum,
      6,
    );
    ink.line(
      Path()
        ..moveTo(-40, 24)
        ..quadraticBezierTo(-36, 33, -22, 32)
        ..lineTo(22, 32)
        ..quadraticBezierTo(36, 33, 40, 24),
      const Color(0xffffd34d),
      3,
    );
    // Robot reindeer-cat.
    for (final side in [-1.0, 1.0]) {
      final horn = Path()
        ..moveTo(side * 9, -30)
        ..lineTo(side * 19, -46)
        ..moveTo(side * 14, -38)
        ..lineTo(side * 24, -39);
      ink
        ..line(horn, SpaceInk.plum, 5.5)
        ..line(horn, const Color(0xffc98a4e), 2.6);
    }
    ink
      ..shape(
        SpaceInk.ears(const Offset(0, -18), 20, 19),
        const Color(0xff9fb4d6),
      )
      ..box(const Rect.fromLTWH(-21, -31, 42, 30), 11, const Color(0xffb9cbe8))
      ..box(
        const Rect.fromLTWH(-16, -25, 32, 12),
        6,
        SpaceInk.plum,
        outline: false,
      );
    for (final side in [-1.0, 1.0]) {
      ink.poly(
        angry
            ? [
                Offset(side * 12, -23),
                Offset(side * 3, -19),
                Offset(side * 4, -15),
                Offset(side * 12, -15),
              ]
            : [
                Offset(side * 12, -22),
                Offset(side * 4, -22),
                Offset(side * 4, -16),
                Offset(side * 12, -16),
              ],
        angry ? const Color(0xffff4f5e) : const Color(0xff8df7ff),
        outline: false,
      );
    }
    ink.dot(
      const Offset(0, -9),
      4.4 + (math.sin(t * 6) + 1) * .5,
      const Color(0xffff3d4f),
    );
  }

  /// A Persian with a cape, a crown and very little patience.
  static void _emperor(
    SpaceInk ink,
    double t,
    bool angry,
    double charge,
    Offset look,
  ) {
    final sway = math.sin(t * 2.6) * 3;
    ink.shape(
      Path()
        ..moveTo(-20, -4)
        ..quadraticBezierTo(-56, 8, -46 + sway, 36)
        ..quadraticBezierTo(-24, 28, 0, 36)
        ..quadraticBezierTo(24, 28, 46 + sway, 36)
        ..quadraticBezierTo(56, 8, 20, -4)
        ..close(),
      const Color(0xffc22d63),
    );
    // Fluff all around the face.
    final fluff = Path();
    const tufts = 14;
    for (var i = 0; i <= tufts * 2; i++) {
      final a = i * math.pi / tufts;
      final r = i.isEven ? 1.0 : .87;
      final p = Offset(math.cos(a) * 37 * r, math.sin(a) * 29 * r - 3);
      i == 0 ? fluff.moveTo(p.dx, p.dy) : fluff.lineTo(p.dx, p.dy);
    }
    final fur = angry ? const Color(0xffd9a0c8) : const Color(0xffb9a4e0);
    ink
      ..shape(SpaceInk.ears(const Offset(0, -14), 27, 20), fur)
      ..shape(fluff..close(), fur)
      ..oval(
        const Rect.fromLTWH(-24, -21, 48, 38),
        const Color(0xffe9defa),
        outline: false,
      )
      ..eyes(
        const Offset(0, -6),
        11,
        8.5,
        iris: angry ? const Color(0xffff3d5e) : const Color(0xffffb43d),
        mood: -1,
        look: look,
      );
    // Monocle with its chain.
    ink.canvas.drawCircle(
      const Offset(11, -6),
      11,
      Paint()
        ..color = const Color(0xffffd34d)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
    ink.line(
      Path()
        ..moveTo(21, -2)
        ..quadraticBezierTo(30, 12, 24, 22),
      const Color(0xffffd34d),
      1.4,
    );
    ink.poly(
      const [Offset(-4, 3), Offset(4, 3), Offset(0, 7)],
      const Color(0xffff7da3),
      outline: false,
    );
    if (angry || charge > .4) _mouth(ink, const Offset(0, 10), 9, 8);
    // The famous whiskers.
    for (final side in [-1.0, 1.0]) {
      final moustache = Path()
        ..moveTo(side * 2, 9)
        ..cubicTo(side * 14, 4, side * 26, 16, side * 40, 4 + sway)
        ..cubicTo(side * 30, 22, side * 12, 18, side * 2, 9)
        ..close();
      ink.shape(moustache, const Color(0xff6d4a9e));
    }
    _crown(ink, const Offset(0, -29), 16);
  }
}
