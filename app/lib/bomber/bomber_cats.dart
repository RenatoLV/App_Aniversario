import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../cat_character.dart';
import 'bomber_config.dart';

enum CatMood { calm, scared, happy, dizzy }

/// Milo and Nube are Maru's model with another coat.
const _coats = {
  BomberCat.milo: ColorFilter.matrix([
    1.15, .35, .05, 0, 24, //
    .4, .62, .1, 0, 8, //
    .1, .3, .5, 0, 2, //
    0, 0, 0, 1, 0,
  ]),
  BomberCat.nube: ColorFilter.matrix([
    .45, .55, .12, 0, 34, //
    .4, .62, .2, 0, 42, //
    .35, .62, .42, 0, 58, //
    0, 0, 0, 1, 0,
  ]),
};

/// The shared Maru and Lady walking in a 100 × 100 box, feet near y = 94.
void paintBomberCat(
  Canvas c,
  BomberCat cat, {
  CatOutfit outfit = const CatOutfit(),
  Offset facing = const Offset(0, 1),
  double stride = 0,
  bool walking = false,
  CatMood mood = CatMood.calm,
  double time = 0,
}) {
  final step = walking ? math.sin(stride * math.pi * 2.4) : 0.0,
      coat = _coats[cat];
  c.save();
  c.translate(50, 94 - step.abs() * 5);
  c.rotate(
    step * .045 +
        facing.dx * (walking ? .05 : 0) +
        (mood == CatMood.dizzy ? math.sin(time * 14) * .12 : 0),
  );
  c.translate(-50, -94);
  if (coat != null) {
    c.saveLayer(
      const Rect.fromLTWH(-20, -20, 140, 140),
      Paint()..colorFilter = coat,
    );
  }
  WalkingCatPainter(
    cat: cat == BomberCat.lady ? CatKind.lady : CatKind.maru,
    outfit: outfit,
    phase: (time * (walking ? .9 : .4)) % 1,
    turn: facing.dy < 0 ? 1 : facing.dx * .6,
    step: step,
    joy: mood == CatMood.happy ? .5 : 0,
    blink: mood == CatMood.dizzy,
  ).paint(c, const Size.square(100));
  if (coat != null) c.restore();
  if (mood == CatMood.scared) {
    final drop = (time * 1.6) % 1, y = 14 + drop * 10;
    c.drawPath(
      Path()
        ..moveTo(88, y)
        ..quadraticBezierTo(97, y + 13, 88, y + 14)
        ..quadraticBezierTo(79, y + 13, 88, y),
      Paint()..color = const Color(0xff8fdcff).withValues(alpha: 1 - drop * .6),
    );
  } else if (mood == CatMood.dizzy) {
    for (var i = 0; i < 3; i++) {
      final a = time * 5 + i * math.pi * 2 / 3;
      c.drawCircle(
        Offset(50 + math.cos(a) * 30, 10 + math.sin(a) * 7),
        4,
        Paint()..color = const Color(0xffffe27a),
      );
    }
  }
  c.restore();
}

/// Portrait for menus and the scoreboard.
class BomberKittenPainter extends CustomPainter {
  const BomberKittenPainter(
    this.cat, {
    this.outfit = const CatOutfit(),
    this.mood = CatMood.calm,
  });
  final BomberCat cat;
  final CatOutfit outfit;
  final CatMood mood;
  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 100, size.height / 100);
    paintBomberCat(c, cat, outfit: outfit, mood: mood, time: .5);
    c.restore();
  }

  @override
  bool shouldRepaint(BomberKittenPainter old) =>
      cat != old.cat || outfit != old.outfit || mood != old.mood;
}
