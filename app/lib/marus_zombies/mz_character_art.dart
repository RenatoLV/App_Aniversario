import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../cat_character.dart';
import 'mz_art_style.dart';
import 'mz_catalog.dart';

part 'mz_defender_art.dart';
part 'mz_enemy_art.dart';

/// How big everyone is drawn on a tile of [cw] × [ch].
double mzActorSize(double cw, double ch, [MzEnemy? enemy]) {
  // On the narrow tiles of an upright phone they may brush their neighbors.
  final base = math.min(cw * (ch > cw * 1.2 ? 1.2 : 1.02), ch * 1.35);
  return switch (enemy) {
    MzEnemy.boss => math.min(cw * 1.9, ch * 2.9),
    MzEnemy.giant => math.min(cw * 1.75, ch * 2.4),
    MzEnemy.imp => base * .66,
    _ => base,
  };
}

/// Everyone here is the Maru or the Lady of the rest of the app
/// ([WalkingCatPainter]): the garden only dresses them as plants or as undead.
///
/// The local canvas is 100 × 110 and the feet land at y = 98. The public anchor
/// matches MzBoardGeometry.point; shadows never inherit the bobbing.
///
/// [phase] is seconds. [wear], from 0 to 1, cracks the shell of the barrier.
/// For the giant, [armed] means that it still carries its little one.
void mzPaintCharacter(
  Canvas c,
  Offset center,
  double size, {
  MzCat? cat,
  MzEnemy? enemy,
  double phase = 0,
  bool armor = false,
  bool armed = false,
  double attack = 0,
  double hurt = 0,
  double prepare = 0,
  double performance = 0,
  double power = 0,
  double wear = 0,
  bool walking = true,
  bool shadow = true,
}) {
  c.save();
  c.translate(center.dx - size / 2, center.dy - size * .79);
  c.scale(size / 100);
  if (shadow) mzPaintContactShadow(c, cat: cat, enemy: enemy);
  // Recoil and squash move only the drawing, never the logical cell.
  c.translate(50, 98);
  c.translate(attack * (enemy == null ? -2 : -5) + hurt * 3, 0);
  final kick = math.sin((1 - power) * math.pi * 3) * power;
  c.scale(
    1 + attack * .06 - prepare * .04 + hurt * .05 + kick * .07,
    1 - attack * .05 + prepare * .05 - hurt * .07 - kick * .08,
  );
  c.translate(-50, -98);
  if (enemy != null) {
    _invader(
      c,
      enemy,
      phase,
      armor: armor,
      armed: armed,
      attack: attack,
      hurt: hurt,
      performance: performance,
      walking: walking,
    );
  } else {
    _defender(
      c,
      cat ?? MzCat.launcher,
      phase,
      armor: armor,
      armed: armed,
      attack: attack,
      prepare: prepare,
      power: power,
      wear: wear,
    );
  }
  c.restore();
}

/// On its own: the cached drawings bob above a shadow that stays put.
void mzPaintContactShadow(Canvas c, {MzCat? cat, MzEnemy? enemy}) {
  final wide =
      cat == MzCat.barrier ||
      cat == MzCat.bomb ||
      enemy == MzEnemy.pianist ||
      enemy == MzEnemy.cannon ||
      enemy == MzEnemy.boss;
  c.drawOval(
    Rect.fromCenter(
      center: const Offset(51, 97),
      width: wide ? 86 : 64,
      height: wide ? 13 : 10,
    ),
    Paint()..color = const Color(0x3a14241c),
  );
}

/// Maru and Lady out of the garden, in the clothes they wear at home. Their
/// feet land on [ground]; [t], from 0 to 1, is how far the celebration goes.
void mzPaintCouple(
  Canvas c,
  double centerX,
  double ground,
  double size, {
  required CatOutfit maru,
  required CatOutfit lady,
  double t = 1,
  bool happy = true,
}) {
  for (final (i, cat, outfit) in [
    (0, CatKind.maru, maru),
    (1, CatKind.lady, lady),
  ]) {
    final hop = happy
        ? math.sin((t * 4 + i * .5) * math.pi).abs() * (1 - t) * size * .12
        : 0.0;
    final x = centerX + (i == 0 ? -.44 : .44) * size;
    c.drawOval(
      Rect.fromCenter(
        center: Offset(x, ground),
        width: size * .62,
        height: size * .1,
      ),
      Paint()..color = const Color(0x3a14241c),
    );
    c.save();
    c.translate(x - size / 2, ground - size * .94 - hop);
    WalkingCatPainter(
      cat: cat,
      outfit: outfit,
      phase: (t * 2 + i * .4) % 1,
      joy: happy ? math.sin(t * math.pi) : 0,
      turn: i == 0 ? .12 : -.12,
      blink: !happy,
    ).paint(c, Size.square(size));
    c.restore();
  }
}

/// Maru's mythical form appears only during the real summon effect.
void mzPaintAncestral(
  Canvas c,
  Offset center,
  double size,
  double opacity, {
  bool reducedMotion = false,
}) {
  c.saveLayer(
    Rect.fromCenter(center: center, width: size * 1.7, height: size * 1.9),
    Paint()..color = Colors.white.withValues(alpha: opacity.clamp(0.0, 1.0)),
  );
  c.translate(center.dx - size / 2, center.dy - size * .79);
  c.scale(size / 100);
  _catBody(c, CatKind.maru, 0);
  c.save();
  c.translate(50, 44);
  c.rotate(reducedMotion ? 0 : math.sin((1 - opacity) * 9) * .03);
  for (final (count, inner, outer, color) in const [
    (18, 34.0, 55.0, Color(0xffb8691f)),
    (16, 30.0, 47.0, Color(0xffe19a35)),
    (14, 26.0, 40.0, Color(0xfff8c65b)),
  ]) {
    final mane = Path();
    for (var i = 0; i < count * 2; i++) {
      final a = i * math.pi / count, r = i.isEven ? outer : inner;
      final p = Offset(math.cos(a) * r, math.sin(a) * r);
      i == 0 ? mane.moveTo(p.dx, p.dy) : mane.lineTo(p.dx, p.dy);
    }
    _shape(c, mane..close(), color);
  }
  c.restore();
  _head(c, CatKind.maru, const Offset(50, 44), .92, anger: .6);
  _crown(c);
  c.restore();
}

void _crown(Canvas c) => _shape(
  c,
  Path()
    ..moveTo(34, 22)
    ..lineTo(31, 4)
    ..lineTo(42, 12)
    ..lineTo(50, 0)
    ..lineTo(58, 12)
    ..lineTo(69, 4)
    ..lineTo(66, 22)
    ..quadraticBezierTo(50, 17, 34, 22)
    ..close(),
  MzArt.gold,
  material: MzMaterial.metal,
);

/// Outlined with a darker tone of its own color, like the shared cat.
void _shape(
  Canvas c,
  Path path,
  Color color, {
  double stroke = 1.7,
  MzMaterial material = MzMaterial.fur,
}) {
  mzArtShape(c, path, color, stroke: 0, material: material);
  if (stroke > 0) {
    mzArtLine(
      c,
      path,
      Color.lerp(color, const Color(0xff1d2420), .68)!,
      stroke,
    );
  }
}

void _oval(
  Canvas c,
  Rect rect,
  Color color, {
  double stroke = 1.7,
  MzMaterial material = MzMaterial.fur,
}) =>
    _shape(c, Path()..addOval(rect), color, stroke: stroke, material: material);

void _slab(
  Canvas c,
  Rect rect,
  Color color, {
  double radius = 4,
  double stroke = 1.7,
  MzMaterial material = MzMaterial.metal,
}) => _shape(
  c,
  Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius))),
  color,
  stroke: stroke,
  material: material,
);

void _shine(Canvas c, Rect rect, [double alpha = .45]) =>
    c.drawOval(rect, Paint()..color = Colors.white.withValues(alpha: alpha));

Path _polygon(List<Offset> points) => Path()..addPolygon(points, true);

/// Only the head of the shared model, centered between its eyes.
void _head(
  Canvas c,
  CatKind cat,
  Offset center,
  double scale, {
  double phase = 0,
  double turn = 0,
  double joy = 0,
  double anger = 0,
  double tilt = 0,
  bool blink = false,
  bool undead = false,
}) {
  c.save();
  c.translate(center.dx, center.dy);
  c.rotate(tilt);
  c.scale(scale);
  c.translate(-50, -43);
  if (undead) _undeadLayer(c, anger);
  WalkingCatPainter(
    cat: cat,
    part: CatPart.head,
    phase: phase,
    turn: turn,
    joy: joy,
    anger: anger,
    blink: blink,
    undead: undead,
  ).paint(c, const Size.square(100));
  if (undead) c.restore();
  c.restore();
}

/// The body of the shared model with its paws, four units lower to meet the
/// floor of this canvas.
void _catBody(
  Canvas c,
  CatKind cat,
  double phase, {
  double turn = 0,
  double step = 0,
  bool undead = false,
}) {
  c.save();
  c.translate(0, 4);
  if (undead) _undeadLayer(c);
  WalkingCatPainter(
    cat: cat,
    part: CatPart.body,
    phase: phase,
    turn: turn,
    step: step,
  ).paint(c, const Size.square(100));
  if (undead) c.restore();
  c.restore();
}

void _undeadLayer(Canvas c, [double anger = 0]) => c.saveLayer(
  const Rect.fromLTWH(-20, -20, 140, 140),
  Paint()
    ..colorFilter = ColorFilter.matrix([
      .60 + anger * .2, .22, .10, 0, 0, //
      .20, .66, .08, 0, 10, //
      .16, .24, .38, 0, 4, //
      0, 0, 0, 1, 0,
    ]),
);

void _leg(
  Canvas c,
  CatKind cat,
  Offset shoulder,
  Offset paw, {
  bool undead = false,
}) {
  if (undead) _undeadLayer(c);
  paintCatForeleg(c, cat: cat, shoulder: shoulder, paw: paw, size: 100);
  if (undead) c.restore();
}

void _yarn(Canvas c, Offset p, double radius, Color color) {
  c.save();
  c.translate(p.dx, p.dy);
  final ball = Path()
    ..addOval(Rect.fromCircle(center: Offset.zero, radius: radius));
  _shape(c, ball, color, stroke: radius * .13);
  c.clipPath(ball);
  final thread = Color.lerp(color, MzArt.ink, .35)!;
  for (var i = -2; i < 3; i++) {
    mzArtLine(
      c,
      Path()
        ..moveTo(-radius, i * radius * .42)
        ..quadraticBezierTo(
          0,
          -radius * .8 + i * radius * .42,
          radius,
          i * radius * .42 + radius * .2,
        ),
      thread.withValues(alpha: .75),
      radius * .1,
    );
  }
  _shine(
    c,
    Rect.fromLTWH(-radius * .6, -radius * .7, radius * .6, radius * .4),
  );
  c.restore();
}

void _fish(Canvas c, Offset p, double width, Color color) {
  c.save();
  c.translate(p.dx, p.dy);
  _shape(
    c,
    Path()
      ..moveTo(-width * .45, 0)
      ..quadraticBezierTo(width * .1, -width * .5, width * .5, 0)
      ..quadraticBezierTo(width * .1, width * .5, -width * .45, 0)
      ..lineTo(-width * .7, -width * .28)
      ..quadraticBezierTo(-width * .55, 0, -width * .7, width * .28)
      ..close(),
    color,
    stroke: 1.3,
  );
  mzArtLine(
    c,
    Path()
      ..moveTo(width * .12, -width * .2)
      ..quadraticBezierTo(width * .04, 0, width * .12, width * .2),
    Color.lerp(color, MzArt.ink, .4)!,
    1,
  );
  c.drawCircle(
    Offset(width * .27, -width * .05),
    width * .055,
    Paint()..color = MzArt.ink,
  );
  c.restore();
}

void _bolt(Canvas c, Offset p, double r, [Color color = MzArt.gold]) => _shape(
  c,
  _polygon([
    p + Offset(r * .3, -r),
    p + Offset(-r * .65, r * .15),
    p + Offset(-r * .1, r * .15),
    p + Offset(-r * .35, r),
    p + Offset(r * .65, -r * .25),
    p + Offset(r * .1, -r * .25),
  ]),
  color,
  stroke: 1.3,
);

/// What the plants throw, with the same yarn and fish as in their muzzles.
void mzPaintShot(
  Canvas c,
  Offset p,
  double radius, {
  bool fish = false,
  bool ice = false,
  bool arc = false,
}) {
  if (fish) {
    _fish(c, p, radius * 2.6, const Color(0xffffd95e));
  } else if (ice) {
    c.drawCircle(p, radius * 1.45, Paint()..color = const Color(0x55bdf6ff));
    _oval(
      c,
      Rect.fromCircle(center: p, radius: radius),
      const Color(0xffbdf3ff),
      stroke: radius * .13,
      material: MzMaterial.ice,
    );
    for (var i = 0; i < 3; i++) {
      final d = Offset.fromDirection(i * math.pi / 3, radius * .65);
      mzArtLine(
        c,
        Path()
          ..moveTo(p.dx - d.dx, p.dy - d.dy)
          ..lineTo(p.dx + d.dx, p.dy + d.dy),
        Colors.white,
        radius * .16,
      );
    }
  } else {
    _yarn(
      c,
      p,
      arc ? radius * 1.35 : radius,
      arc ? const Color(0xffe58a3c) : const Color(0xff9be05a),
    );
  }
}

/// A can of tuna, seen from above and in front.
void mzPaintTunaCan(Canvas c, Offset p, double width) {
  final r = Rect.fromCenter(center: p, width: width, height: width * .62);
  _slab(
    c,
    Rect.fromLTRB(r.left, r.top + r.height * .25, r.right, r.bottom),
    const Color(0xff3f9f76),
    radius: width * .12,
    stroke: width * .05,
  );
  _oval(
    c,
    Rect.fromLTWH(r.left, r.top, r.width, r.height * .5),
    const Color(0xffdfe8ea),
    stroke: width * .05,
    material: MzMaterial.metal,
  );
  _fish(
    c,
    Offset(p.dx, r.bottom - r.height * .26),
    width * .42,
    const Color(0xffffe9a8),
  );
}
