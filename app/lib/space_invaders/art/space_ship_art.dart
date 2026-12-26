import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../cat_character.dart';
import '../../sprite_cache.dart';
import '../space_invaders_game.dart';
import 'space_ink.dart';

/// Maru and Lady at the controls of their feline fighters. They are the same
/// cats as in the rest of the app, wearing whatever they have on. The ship is
/// 60 wide: about a sixth of the arena.
class SpaceShipArt {
  static void paint(
    Canvas canvas,
    SpaceCat cat,
    CatOutfit outfit, {
    required double t,
    double lean = 0,
    double joy = 0,
    double muzzle = 0,
    bool worried = false,
    bool damaged = false,
    bool shield = false,
    SpriteCache? sprites,
  }) {
    canvas
      ..save()
      ..rotate(lean * .1)
      // Kicks back with every shot.
      ..translate(0, muzzle > 0 ? 1.8 : 0);
    final ink = SpaceInk(canvas, weight: 1.5);
    final look = cat == SpaceCat.maru ? _maru : _lady;
    _flames(ink, t, look, lean);
    _wings(ink, t, look, lean);
    // The cat sits inside: the hull is painted over its body.
    canvas
      ..save()
      ..clipRect(const Rect.fromLTRB(-29, -60, 29, 8));
    const extent = 52.0;
    canvas.translate(-extent / 2 - lean * 2, -30 - joy * 2.5);
    final phase = (t * .4) % 1;
    void pilot(Canvas canvas, double phase) {
      final blink = worried ? 1.0 : 0.0;
      (cat == SpaceCat.maru
              ? MaruPainter(
                  outfit: outfit,
                  phase: phase,
                  joy: joy,
                  blink: blink,
                  showWorkingPaw: false,
                )
              : LadyPainter(
                  outfit: outfit,
                  phase: phase,
                  joy: joy,
                  blink: blink,
                  showWorkingPaw: false,
                ))
          .paint(canvas, const Size.square(extent));
    }

    // While the smile fades every frame is different: nothing to keep.
    if (sprites == null || (joy > 0 && joy < 1)) {
      pilot(canvas, phase);
    } else {
      const frames = 30;
      final frame = (phase * frames).floor();
      sprites.paint(
        canvas,
        (cat, outfit, joy, worried, frame),
        const Rect.fromLTRB(-7, -34, 59, 42),
        (c) => pilot(c, frame / frames),
        maxScale: 4,
      );
    }
    canvas.restore();
    _hull(ink, t, look, cat, damaged);
    canvas.restore();
    if (shield) _shield(canvas, t);
  }

  static const _maru = (
    hull: Color(0xff3f58b8),
    light: Color(0xff7f9bf0),
    dark: Color(0xff273a80),
    glow: Color(0xff7deaff),
  );
  static const _lady = (
    hull: Color(0xffe86fae),
    light: Color(0xffffb3d9),
    dark: Color(0xffa83f7d),
    glow: Color(0xffffd3ec),
  );

  static void _flames(
    SpaceInk ink,
    double t,
    ({Color hull, Color light, Color dark, Color glow}) look,
    double lean,
  ) {
    for (final side in [-1.0, 1.0]) {
      // The outer engine pushes harder in a turn.
      final push = 1 + (lean * -side).clamp(-.4, .7);
      final flick = math.sin(t * 34 + side) * 2;
      final x = side * 10;
      for (final (w, h, c) in [
        (4.4, 11.0, look.glow.withValues(alpha: .75)),
        (2.2, 6.5, const Color(0xfffffbe0)),
      ]) {
        ink.shape(
          Path()
            ..moveTo(x - w, 20)
            ..quadraticBezierTo(x, 21 + h * 2 * push + flick, x + w, 20)
            ..close(),
          c,
          outline: false,
        );
      }
    }
  }

  /// Wings that end in little paws, with a light on each tip.
  static void _wings(
    SpaceInk ink,
    double t,
    ({Color hull, Color light, Color dark, Color glow}) look,
    double lean,
  ) {
    for (final side in [-1.0, 1.0]) {
      final dip = lean * side * 1.5;
      ink
        ..poly([
          Offset(side * 14, 6),
          Offset(side * 26, 11 + dip),
          Offset(side * 27, 18 + dip),
          Offset(side * 12, 18),
        ], look.dark)
        ..line(
          Path()
            ..moveTo(side * 16, 10)
            ..lineTo(side * 24, 13 + dip),
          look.glow.withValues(alpha: .8),
          1.4,
        )
        ..oval(
          Rect.fromCenter(
            center: Offset(side * 25, 16 + dip),
            width: 8.4,
            height: 10,
          ),
          look.light,
        );
      for (final toe in [-2.0, 1.4]) {
        ink.line(
          Path()
            ..moveTo(side * 25 + toe, 12.5 + dip)
            ..lineTo(side * 25 + toe, 15 + dip),
          look.dark,
          1.1,
        );
      }
      final on = t == 0 || math.sin(t * 5 + side) > -.2;
      ink.dot(
        Offset(side * 25, 19 + dip),
        1.4,
        on ? look.glow : look.dark,
        outline: false,
      );
    }
  }

  static void _hull(
    SpaceInk ink,
    double t,
    ({Color hull, Color light, Color dark, Color glow}) look,
    SpaceCat cat,
    bool damaged,
  ) {
    for (final side in [-1.0, 1.0]) {
      ink.box(
        Rect.fromCenter(center: Offset(side * 10, 19.5), width: 9, height: 5),
        1.6,
        const Color(0xff515d8c),
      );
    }
    ink
      ..shape(
        Path()
          ..moveTo(-20, 5)
          ..lineTo(20, 5)
          ..quadraticBezierTo(21, 16, 11, 19)
          ..quadraticBezierTo(0, 23, -11, 19)
          ..quadraticBezierTo(-21, 16, -20, 5)
          ..close(),
        look.hull,
      )
      ..line(
        Path()
          ..moveTo(-17, 13)
          ..quadraticBezierTo(0, 20, 17, 13),
        look.dark,
        1.2,
      )
      // Cockpit rim.
      ..box(const Rect.fromLTWH(-22, 2, 44, 5.4), 2.7, look.light)
      ..box(
        const Rect.fromLTWH(-18, 3, 16, 1.4),
        .7,
        const Color(0x99ffffff),
        outline: false,
      );
    // The core beats with its pilot.
    final beat = 1 + math.sin(t * 6) * .08;
    const core = Offset(0, 13);
    ink
      ..dot(core, 6 * beat, look.glow.withValues(alpha: .35), outline: false)
      ..dot(core, 4.9, SpaceInk.plum, outline: false);
    if (cat == SpaceCat.maru) {
      ink.paw(core + const Offset(0, .2), 3.5, look.glow);
    } else {
      ink.shape(
        SpaceInk.heart(core + const Offset(0, .2), 3.1),
        look.glow,
        outline: false,
      );
    }
    if (!damaged) return;
    // Last life: a dent, a patch and some smoke.
    ink
      ..line(
        Path()
          ..moveTo(-16, 8)
          ..lineTo(-12, 12)
          ..lineTo(-14, 16),
        SpaceInk.plum,
        1.4,
      )
      ..box(const Rect.fromLTWH(9, 9.5, 8, 3.4), 1.4, const Color(0xffffe0bd));
    if (t == 0) return;
    for (var i = 0; i < 3; i++) {
      final p = (t * .8 + i / 3) % 1;
      ink.canvas.drawCircle(
        Offset(-17 - p * 5, 8 - p * 20),
        2 + p * 3,
        Paint()
          ..color = const Color(0xffb9bfe0).withValues(alpha: .4 * (1 - p)),
      );
    }
  }

  static void _shield(Canvas canvas, double t) {
    const at = Offset(0, -5);
    final r = 33 + math.sin(t * 5);
    final path = Path();
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3 + t * .3;
      final p = at + Offset(math.cos(a), math.sin(a)) * r;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas
      ..drawCircle(at, r, Paint()..color = const Color(0x187deaff))
      ..drawCircle(
        at,
        r,
        Paint()
          ..color = const Color(0xbb9ff0ff)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      )
      ..drawPath(
        path,
        Paint()
          ..color = const Color(0x557deaff)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
  }
}

/// A ship standing still, for the menu.
class SpacePilotPainter extends CustomPainter {
  const SpacePilotPainter(this.cat, this.outfit);
  final SpaceCat cat;
  final CatOutfit outfit;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..translate(size.width / 2, size.height * .54)
      ..scale(size.height / 72);
    SpaceShipArt.paint(canvas, cat, outfit, t: 0, joy: .3);
  }

  @override
  bool shouldRepaint(SpacePilotPainter old) =>
      old.cat != cat || old.outfit != outfit;
}
