part of 'mz_character_art.dart';

/// Loops of the drawings, in seconds: the board caches a few frames of each.
const mzIdleLoop = 2.4, mzWalkLoop = 1.2;

CatKind _invaderCat(MzEnemy kind) => switch (kind) {
  MzEnemy.bucket ||
  MzEnemy.thief ||
  MzEnemy.corsair ||
  MzEnemy.parrot ||
  MzEnemy.miner ||
  MzEnemy.paper ||
  MzEnemy.imp ||
  MzEnemy.ghost => CatKind.lady,
  _ => CatKind.maru,
};

/// Everyone in the horde walks to the left, towards the house.
void _invader(
  Canvas c,
  MzEnemy kind,
  double phase, {
  bool armor = false,
  bool armed = false,
  double attack = 0,
  double hurt = 0,
  double performance = 0,
  bool walking = true,
}) {
  if (kind == MzEnemy.boss) {
    _boss(c, phase, hurt, performance);
    return;
  }
  final cat = _invaderCat(kind);
  final ghost = kind == MzEnemy.ghost;
  if (ghost) {
    c.saveLayer(
      const Rect.fromLTWH(-40, -50, 180, 170),
      Paint()..color = const Color(0xc4ffffff),
    );
    c.translate(0, -7 + math.sin(phase * math.pi * 2 / mzWalkLoop) * 3);
  }
  final wave = phase * math.pi * 2 / mzWalkLoop;
  final step = walking ? math.sin(wave) : 0.0;
  final flying = kind == MzEnemy.parrot;
  final fury = kind == MzEnemy.paper && !armor ? 1.0 : 0.0;
  // The dragging gait: leaning forward, with a dip at every step.
  c.translate(50, 98);
  c.rotate(-.05 + step * .035 - attack * .06);
  c.translate(-50, -98 + step.abs() * 1.6);
  if (flying) {
    c.translate(0, -12 + math.sin(wave * 2) * 3);
    _wings(c, math.sin(wave * 2));
  }
  if (kind == MzEnemy.giant) _giantLoad(c, armed, step);
  if (kind == MzEnemy.thief) _sack(c);

  _catBody(
    c,
    cat,
    (phase / mzWalkLoop) % 1,
    turn: -.3,
    step: step,
    undead: true,
  );
  // Both arms reach for the garden, unless they carry something. The far one
  // passes behind the clothes.
  final reach = 6 + attack * 6, sag = step * 2.5;
  final free = ![MzEnemy.pianist, MzEnemy.cannon, MzEnemy.paper].contains(kind);
  if (free && kind != MzEnemy.pharaoh) {
    _leg(
      c,
      cat,
      const Offset(45, 68),
      Offset(17 - reach, 67 + sag),
      undead: true,
    );
    _sleeve(c, kind, const Offset(47, 68), Offset(28, 68 + sag * .5));
  }
  _clothes(c, kind);
  if (free) {
    _leg(
      c,
      cat,
      const Offset(66, 75),
      Offset(26 - reach, 82 - sag),
      undead: true,
    );
    _sleeve(c, kind, const Offset(68, 74), Offset(45, 79 - sag * .5));
  }

  c.save();
  c.translate(50 - attack * 5, 43);
  c.rotate(-.07 + step * .045 - attack * .10 + performance * .06);
  c.translate(-50, -43);
  _head(
    c,
    cat,
    const Offset(50, 43),
    1,
    turn: -.36,
    anger: math.max(fury, hurt * .4),
    undead: true,
  );
  _headGear(c, kind, armor, performance);
  c.restore();
  _equipment(c, kind, armor, step, attack, performance);
  if (ghost) c.restore();
}

Color? _cloth(MzEnemy kind) => switch (kind) {
  MzEnemy.common => const Color(0xff7a5a48),
  MzEnemy.cone => const Color(0xff8a6a3f),
  MzEnemy.bucket => const Color(0xff7c5f8d),
  MzEnemy.flag => const Color(0xff9a4a48),
  MzEnemy.thief => const Color(0xff51456b),
  MzEnemy.corsair => const Color(0xffa8413f),
  MzEnemy.parrot => const Color(0xff3f8a73),
  MzEnemy.cannon => const Color(0xff415f83),
  MzEnemy.pianist => const Color(0xff4a3c5a),
  MzEnemy.miner => const Color(0xffa6702f),
  MzEnemy.paper => const Color(0xff8c5470),
  MzEnemy.giant => const Color(0xff5e4a3c),
  MzEnemy.imp => const Color(0xffb0503a),
  MzEnemy.ghost => const Color(0xffdfe8ff),
  _ => null,
};

void _sleeve(Canvas c, MzEnemy kind, Offset from, Offset to) {
  final cloth = _cloth(kind);
  if (cloth == null) return;
  final path = Path()
    ..moveTo(from.dx, from.dy)
    ..lineTo(to.dx, to.dy);
  mzArtLine(c, path, Color.lerp(cloth, const Color(0xff1d2420), .68)!, 14);
  mzArtLine(c, path, cloth, 11);
}

void _clothes(Canvas c, MzEnemy kind) {
  if (kind == MzEnemy.mummy || kind == MzEnemy.pharaoh) {
    for (var i = 0; i < 5; i++) {
      final y = 64.0 + i * 6.5;
      _shape(
        c,
        Path()
          ..moveTo(26, y + (i.isEven ? 2 : -1))
          ..quadraticBezierTo(50, y + 6, 75, y + (i.isEven ? -1 : 2))
          ..lineTo(76, y + 6)
          ..quadraticBezierTo(50, y + 12, 25, y + 7)
          ..close(),
        const Color(0xffe9dcb6),
        stroke: 1.1,
      );
    }
    return;
  }
  if (kind == MzEnemy.mecha || kind == MzEnemy.shield) {
    final plate = kind == MzEnemy.mecha
        ? const Color(0xff7f9fb0)
        : const Color(0xff6f79a8);
    _slab(c, const Rect.fromLTWH(22, 61, 57, 32), plate, radius: 11);
    _slab(
      c,
      const Rect.fromLTWH(31, 67, 33, 17),
      const Color(0xff2f4450),
      radius: 5,
    );
    for (var i = 0; i < 3; i++) {
      c.drawCircle(
        Offset(39 + i * 8.0, 75.5),
        2.6,
        Paint()
          ..color = const [
            Color(0xffff6a5a),
            Color(0xffffd35c),
            Color(0xff6ff0c4),
          ][i],
      );
    }
    return;
  }
  if (kind == MzEnemy.ghost) {
    // A torn sheet that hides the feet.
    final sheet = Path()
      ..moveTo(30, 60)
      ..quadraticBezierTo(50, 54, 71, 60)
      ..lineTo(82, 101);
    for (var x = 82.0; x > 20; x -= 12) {
      sheet
        ..quadraticBezierTo(x - 3, 92, x - 6, 93)
        ..quadraticBezierTo(x - 9, 94, x - 12, 103);
    }
    _shape(c, sheet..close(), const Color(0xffdfe8ff));
    return;
  }
  final cloth = _cloth(kind)!;
  final jacket = Path()
    ..moveTo(28, 64)
    ..quadraticBezierTo(50, 57, 73, 64)
    ..lineTo(79, 89)
    ..lineTo(71, 86)
    ..lineTo(66, 93)
    ..lineTo(59, 87)
    ..lineTo(50, 94)
    ..lineTo(42, 87)
    ..lineTo(35, 93)
    ..lineTo(30, 86)
    ..lineTo(22, 89)
    ..close();
  _shape(c, jacket, cloth);
  // Shirt, crooked tie and a patch.
  _shape(
    c,
    _polygon(const [Offset(35, 62), Offset(55, 61), Offset(47, 84)]),
    const Color(0xffe9e5cf),
    stroke: 1.2,
  );
  if (kind == MzEnemy.corsair) {
    for (final y in [67.0, 74.0]) {
      mzArtLine(
        c,
        Path()
          ..moveTo(38.5, y)
          ..lineTo(52, y),
        const Color(0xff3d5a80),
        2.2,
      );
    }
  } else if (kind != MzEnemy.imp) {
    _shape(
      c,
      _polygon(const [
        Offset(43, 63),
        Offset(49, 63),
        Offset(51, 78),
        Offset(45, 85),
        Offset(41, 77),
      ]),
      kind == MzEnemy.pianist
          ? const Color(0xffe4b64a)
          : const Color(0xffc8413c),
      stroke: 1.2,
    );
  }
  _slab(
    c,
    const Rect.fromLTWH(61, 72, 9, 8),
    Color.lerp(cloth, Colors.white, .28)!,
    radius: 1.5,
    stroke: 1,
    material: MzMaterial.fur,
  );
}

void _wings(Canvas c, double flap) {
  for (final side in [-1.0, 1.0]) {
    c.save();
    c.translate(50 + side * 14, 66);
    c.scale(side, 1);
    c.rotate(-.25 - flap * .4);
    for (final (l, w, y, color) in const [
      (46.0, 13.0, 0.0, Color(0xff2f7fb8)),
      (38.0, 12.0, 7.0, Color(0xffe8b53d)),
      (29.0, 11.0, 13.0, Color(0xffd24a42)),
    ]) {
      _leaf(c, Offset(0, y), .1, l, w, color);
    }
    c.restore();
  }
}

void _sack(Canvas c) {
  _shape(
    c,
    Path()
      ..moveTo(70, 52)
      ..quadraticBezierTo(62, 60, 64, 76)
      ..quadraticBezierTo(68, 94, 88, 92)
      ..quadraticBezierTo(104, 88, 98, 68)
      ..quadraticBezierTo(94, 56, 82, 53)
      ..lineTo(86, 45)
      ..lineTo(68, 45)
      ..close(),
    const Color(0xffb7925c),
  );
  mzPaintLooseLeaf(c, const Offset(84, 74));
}

void mzPaintLooseLeaf(Canvas c, Offset p) =>
    _leaf(c, p - const Offset(8, -3), -.4, 18, 6);

void _giantLoad(Canvas c, bool little, double step) {
  if (little) {
    // The little one rides in a basket on its back.
    c.save();
    c.translate(84, 46 + step * 1.5);
    _head(c, CatKind.lady, const Offset(0, -9), .42, turn: -.3, undead: true);
    _slab(
      c,
      const Rect.fromLTWH(-16, 0, 32, 26),
      const Color(0xffa8743c),
      material: MzMaterial.wood,
    );
    for (var i = 0; i < 3; i++) {
      mzArtLine(
        c,
        Path()
          ..moveTo(-14, 6 + i * 7)
          ..lineTo(14, 6 + i * 7),
        const Color(0xff704a22),
        1.6,
      );
    }
    c.restore();
  }
}

void _headGear(Canvas c, MzEnemy kind, bool armor, double performance) {
  switch (kind) {
    case MzEnemy.cone when armor:
      final cone = Path()
        ..moveTo(26, 25)
        ..lineTo(42, -19)
        ..quadraticBezierTo(47, -23, 52, -19)
        ..lineTo(72, 25)
        ..quadraticBezierTo(49, 32, 26, 25)
        ..close();
      _oval(c, const Rect.fromLTWH(16, 17, 67, 15), const Color(0xffd9641e));
      _shape(c, cone, const Color(0xfff5822a), stroke: 2);
      c.save();
      c.clipPath(cone);
      for (final (y, h) in const [(-7.0, 9.0), (10.0, 9.0)]) {
        c.drawRect(
          Rect.fromLTWH(20, y, 60, h),
          Paint()..color = const Color(0xfffff6e2),
        );
      }
      c.restore();
      mzArtLine(c, cone, const Color(0xff5e2c10), 2);
    case MzEnemy.bucket when armor:
      final bucket = Path()
        ..moveTo(20, 28)
        ..lineTo(28, -9)
        ..lineTo(70, -9)
        ..lineTo(78, 27)
        ..quadraticBezierTo(49, 36, 20, 28)
        ..close();
      mzArtLine(
        c,
        Path()
          ..moveTo(23, 20)
          ..cubicTo(8, 26, 14, 50, 26, 52),
        const Color(0xff53626a),
        2.8,
      );
      _shape(
        c,
        bucket,
        const Color(0xffa9b9bf),
        stroke: 2.1,
        material: MzMaterial.metal,
      );
      _oval(
        c,
        const Rect.fromLTWH(28, -14, 42, 10),
        const Color(0xffd8e2e4),
        material: MzMaterial.metal,
      );
      mzArtLine(
        c,
        Path()
          ..moveTo(23, 14)
          ..quadraticBezierTo(49, 21, 75, 13),
        const Color(0xff7b8c94),
        2.4,
      );
      _oval(
        c,
        const Rect.fromLTWH(57, 1, 12, 8),
        const Color(0xff9a6a48),
        stroke: 0,
      );
    case MzEnemy.mummy:
      for (final (a, b, d) in const [
        (Offset(22, 26), Offset(79, 19), 8.0),
        (Offset(17, 51), Offset(82, 59), 7.0),
      ]) {
        _shape(
          c,
          _polygon([a, b, b + Offset(0, d), a + Offset(0, d)]),
          const Color(0xffeee2bf),
          stroke: 1.1,
        );
      }
    case MzEnemy.pharaoh:
      for (final side in [-1.0, 1.0]) {
        _shape(
          c,
          Path()
            ..moveTo(50 + side * 26, 20)
            ..quadraticBezierTo(50 + side * 44, 40, 50 + side * 40, 72)
            ..lineTo(50 + side * 25, 70)
            ..quadraticBezierTo(50 + side * 33, 44, 50 + side * 22, 28)
            ..close(),
          const Color(0xff2f6ea0),
        );
        for (var i = 0; i < 4; i++) {
          mzArtLine(
            c,
            Path()
              ..moveTo(50 + side * 30, 36 + i * 9)
              ..lineTo(50 + side * 40, 38 + i * 9),
            MzArt.gold,
            3,
          );
        }
      }
      _shape(
        c,
        Path()
          ..moveTo(20, 30)
          ..quadraticBezierTo(22, 2, 50, 1)
          ..quadraticBezierTo(78, 2, 80, 30)
          ..quadraticBezierTo(50, 18, 20, 30)
          ..close(),
        MzArt.gold,
        material: MzMaterial.metal,
      );
      _oval(c, const Rect.fromLTWH(43, 3, 13, 15), const Color(0xff36a3a8));
    case MzEnemy.corsair:
      _shape(
        c,
        Path()
          ..moveTo(9, 27)
          ..quadraticBezierTo(20, 2, 34, -2)
          ..quadraticBezierTo(50, -12, 66, -2)
          ..quadraticBezierTo(82, 2, 91, 27)
          ..quadraticBezierTo(50, 12, 9, 27)
          ..close(),
        const Color(0xff33344d),
        stroke: 2,
      );
      _fish(c, const Offset(50, 6), 19, const Color(0xfff5efda));
      c.drawOval(
        const Rect.fromLTWH(47, 35, 21, 18),
        Paint()..color = const Color(0xff24202c),
      );
      mzArtLine(
        c,
        Path()
          ..moveTo(20, 32)
          ..lineTo(82, 42),
        const Color(0xff24202c),
        2.4,
      );
    case MzEnemy.miner:
      _shape(
        c,
        Path()
          ..moveTo(19, 26)
          ..quadraticBezierTo(20, -4, 50, -5)
          ..quadraticBezierTo(80, -4, 81, 26)
          ..quadraticBezierTo(50, 14, 19, 26)
          ..close(),
        const Color(0xffffc739),
        material: MzMaterial.metal,
      );
      _oval(
        c,
        const Rect.fromLTWH(28, 1, 17, 16),
        const Color(0xfffff9d4),
        material: MzMaterial.ice,
      );
    case MzEnemy.thief:
      _shape(
        c,
        Path()
          ..moveTo(17, 34)
          ..quadraticBezierTo(17, 0, 50, 2)
          ..quadraticBezierTo(83, 0, 83, 34)
          ..quadraticBezierTo(50, 14, 17, 34)
          ..close(),
        const Color(0xff3e3557),
      );
      mzArtLine(
        c,
        Path()
          ..moveTo(19, 37)
          ..quadraticBezierTo(48, 29, 81, 37),
        const Color(0xcc2b2440),
        6,
      );
    case MzEnemy.mecha || MzEnemy.shield:
      final steel = kind == MzEnemy.mecha
          ? const Color(0xff8fb0bf)
          : const Color(0xff7f8ac0);
      _shape(
        c,
        Path()
          ..moveTo(16, 32)
          ..quadraticBezierTo(18, 0, 50, 0)
          ..quadraticBezierTo(82, 0, 84, 32)
          ..lineTo(72, 30)
          ..quadraticBezierTo(50, 17, 28, 30)
          ..close(),
        steel,
        material: MzMaterial.metal,
      );
      mzArtLine(
        c,
        Path()
          ..moveTo(52, 1)
          ..lineTo(55, -13),
        const Color(0xff455964),
        2.6,
      );
      _oval(
        c,
        const Rect.fromLTWH(50, -20, 10, 10),
        kind == MzEnemy.mecha
            ? const Color(0xffff6a55)
            : const Color(0xff72f2df),
      );
      _slab(
        c,
        const Rect.fromLTWH(24, 36, 20, 13),
        const Color(0xffff5d4f),
        radius: 5,
      );
      _shine(c, const Rect.fromLTWH(27, 38, 7, 4), .7);
    case MzEnemy.pianist:
      c.save();
      c.translate(50, 16);
      c.rotate(-.12 + performance * .12);
      _slab(
        c,
        const Rect.fromLTWH(-18, -27, 36, 30),
        const Color(0xff34304a),
        material: MzMaterial.fur,
      );
      c.drawRect(
        const Rect.fromLTWH(-17, -7, 34, 6),
        Paint()..color = const Color(0xffd5a63e),
      );
      _slab(
        c,
        const Rect.fromLTWH(-31, 0, 62, 7),
        const Color(0xff34304a),
        material: MzMaterial.fur,
      );
      c.restore();
    case MzEnemy.cannon:
      _shape(
        c,
        Path()
          ..moveTo(18, 30)
          ..quadraticBezierTo(24, 4, 50, 5)
          ..quadraticBezierTo(76, 4, 82, 30)
          ..quadraticBezierTo(50, 14, 18, 30)
          ..close(),
        const Color(0xffc33f3a),
      );
      for (final (x, y) in const [(34.0, 14.0), (50.0, 10.0), (66.0, 15.0)]) {
        c.drawCircle(
          Offset(x, y),
          2.6,
          Paint()..color = const Color(0xfffff1dc),
        );
      }
    case MzEnemy.paper:
      // Reading glasses, crooked once the paper is gone.
      c.save();
      c.translate(46, 44);
      c.rotate(armor ? 0 : .22);
      for (final x in [-13.0, 11.0]) {
        c.drawCircle(
          Offset(x, 0),
          11.5,
          Paint()
            ..color = const Color(0xff2c2430)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6,
        );
      }
      c.restore();
    case MzEnemy.flag:
      _shape(
        c,
        Path()
          ..moveTo(18, 30)
          ..quadraticBezierTo(50, 14, 82, 30)
          ..lineTo(81, 23)
          ..quadraticBezierTo(50, 6, 19, 23)
          ..close(),
        const Color(0xffc9423d),
      );
    case MzEnemy.giant:
      // Stitches and a bump: it has headbutted many fences.
      mzArtLine(
        c,
        Path()
          ..moveTo(58, 22)
          ..lineTo(72, 30)
          ..moveTo(62, 21)
          ..lineTo(60, 27)
          ..moveTo(67, 24)
          ..lineTo(65, 30),
        const Color(0xff3a2f36),
        2,
      );
    case MzEnemy.imp:
      for (final side in [-1.0, 1.0]) {
        _shape(
          c,
          Path()
            ..moveTo(50 + side * 12, 21)
            ..quadraticBezierTo(50 + side * 14, 6, 50 + side * 23, 2)
            ..quadraticBezierTo(50 + side * 25, 13, 50 + side * 22, 24)
            ..close(),
          const Color(0xffd8443a),
        );
      }
    default:
      break;
  }
}

void _equipment(
  Canvas c,
  MzEnemy kind,
  bool armor,
  double step,
  double attack,
  double performance,
) {
  switch (kind) {
    case MzEnemy.flag:
      mzArtLine(
        c,
        Path()
          ..moveTo(12, 98)
          ..lineTo(15, -14),
        const Color(0xff4e3118),
        5,
      );
      _shape(
        c,
        Path()
          ..moveTo(15, -13)
          ..quadraticBezierTo(38, -22 + step * 4, 60, -10 - step * 4)
          ..lineTo(54, 6)
          ..lineTo(61, 21 - step * 3)
          ..quadraticBezierTo(37, 12 + step * 3, 14, 23)
          ..close(),
        const Color(0xffd34a43),
      );
      _head(c, CatKind.maru, const Offset(35, 3), .29, undead: true);
    case MzEnemy.paper:
      if (!armor) {
        for (final x in [16.0, 28.0]) {
          _shape(
            c,
            _polygon([
              Offset(x, 93),
              Offset(x + 9, 90),
              Offset(x + 11, 96),
              Offset(x + 3, 99),
            ]),
            const Color(0xffe9e4d2),
            stroke: 1,
          );
        }
        return;
      }
      c.save();
      c.translate(22, 74);
      c.rotate(-.08 + step * .03);
      for (final (left, tone) in const [
        (-25.0, Color(0xfff4f0e1)),
        (0.0, Color(0xffe2dcc6)),
      ]) {
        final page = _polygon([
          Offset(left, left < 0 ? -14 : -18),
          Offset(left + 25, left < 0 ? -18 : -14),
          Offset(left + 25, left < 0 ? 18 : 22),
          Offset(left, left < 0 ? 22 : 18),
        ]);
        _shape(c, page, tone, stroke: 1.5);
        c.drawRect(
          Rect.fromLTWH(left + 4, -10, 17, 5),
          Paint()..color = const Color(0xff4a4650),
        );
        for (var i = 0; i < 5; i++) {
          c.drawRect(
            Rect.fromLTWH(left + 4, -1 + i * 4, i == 4 ? 10 : 17, 1.4),
            Paint()..color = const Color(0xff9b958a),
          );
        }
      }
      c.restore();
      for (final p in const [Offset(1, 76), Offset(45, 77)]) {
        _leg(c, CatKind.lady, p + const Offset(9, 5), p, undead: true);
      }
    case MzEnemy.pharaoh when armor:
      _shape(
        c,
        Path()
          ..moveTo(8, 60)
          ..quadraticBezierTo(20, 48, 33, 60)
          ..lineTo(36, 97)
          ..lineTo(5, 97)
          ..close(),
        MzArt.gold,
        material: MzMaterial.metal,
      );
      for (final y in [72.0, 82.0, 91.0]) {
        mzArtLine(
          c,
          Path()
            ..moveTo(8, y)
            ..lineTo(34, y),
          const Color(0xff2f6ea0),
          3.4,
        );
      }
      _head(c, CatKind.maru, const Offset(20.5, 62), .24);
    case MzEnemy.cannon:
      _shape(
        c,
        Path()
          ..moveTo(66, 66)
          ..lineTo(8, 60)
          ..quadraticBezierTo(2, 72, 8, 84)
          ..lineTo(66, 86)
          ..quadraticBezierTo(78, 76, 66, 66)
          ..close(),
        const Color(0xff566370),
        material: MzMaterial.metal,
      );
      _oval(
        c,
        const Rect.fromLTWH(-2, 57, 15, 30),
        const Color(0xff7d8c99),
        material: MzMaterial.metal,
      );
      c.drawOval(
        const Rect.fromLTWH(1, 62, 9, 20),
        Paint()
          ..color = Color.lerp(
            const Color(0xff1c2027),
            const Color(0xffffa53a),
            performance,
          )!,
      );
      for (final x in [22.0, 58.0]) {
        _oval(
          c,
          Rect.fromCircle(center: Offset(x, 89), radius: 10),
          const Color(0xff8c5a2c),
          material: MzMaterial.wood,
        );
        mzArtLine(
          c,
          Path()
            ..moveTo(x - 8, 89)
            ..lineTo(x + 8, 89)
            ..moveTo(x, 81)
            ..lineTo(x, 97),
          const Color(0xff4e3015),
          2,
        );
      }
      _leg(
        c,
        CatKind.maru,
        const Offset(66, 72),
        const Offset(52, 68),
        undead: true,
      );
    case MzEnemy.pianist:
      _shape(
        c,
        Path()
          ..moveTo(-3, 68)
          ..lineTo(8, 60)
          ..lineTo(82, 60)
          ..lineTo(80, 69)
          ..lineTo(80, 97)
          ..lineTo(-3, 97)
          ..close(),
        const Color(0xff7b4327),
        material: MzMaterial.wood,
      );
      c.drawRect(
        const Rect.fromLTWH(2, 70, 73, 13),
        Paint()..color = const Color(0xfffff6df),
      );
      for (var i = 0; i < 12; i++) {
        final down = performance > 0 && i % 4 == 1;
        if (down) {
          c.drawRect(
            Rect.fromLTWH(2 + i * 6.1, 70, 6, 13),
            Paint()..color = const Color(0xffffcf63),
          );
        }
        c.drawRect(
          Rect.fromLTWH(1.6 + i * 6.1, 70, .8, 13),
          Paint()..color = const Color(0xff6d6257),
        );
        if (i % 4 != 0) {
          c.drawRect(
            Rect.fromLTWH(i * 6.1, 70, 3.6, 7.5),
            Paint()..color = const Color(0xff241f28),
          );
        }
      }
      for (final x in [20.0, 53.0]) {
        _leg(
          c,
          CatKind.maru,
          Offset(x + 9, 60),
          Offset(x, 69 + (x < 30 ? step : -step) * 2 + performance * 3),
          undead: true,
        );
      }
    case MzEnemy.miner:
      c.save();
      c.translate(20, 76);
      c.rotate(-.5 - attack * .9 + step * .06);
      _slab(
        c,
        const Rect.fromLTWH(-2.5, -34, 5, 46),
        const Color(0xff9a6630),
        radius: 2,
        material: MzMaterial.wood,
      );
      _shape(
        c,
        Path()
          ..moveTo(-24, -24)
          ..quadraticBezierTo(0, -46, 24, -24)
          ..quadraticBezierTo(0, -35, -24, -24)
          ..close(),
        const Color(0xffaebcc4),
        material: MzMaterial.metal,
      );
      c.restore();
    case MzEnemy.corsair:
      c.save();
      c.translate(8, 78);
      c.rotate(-.5 - attack * 1.0);
      _shape(
        c,
        Path()
          ..moveTo(-3, 0)
          ..quadraticBezierTo(-11, -22, 3, -38)
          ..quadraticBezierTo(3, -18, 5, 0)
          ..close(),
        const Color(0xffd7e1e6),
        material: MzMaterial.metal,
      );
      _slab(c, const Rect.fromLTWH(-8, -3, 18, 5), MzArt.gold, radius: 2);
      c.restore();
    case MzEnemy.shield when armor:
      final hex = Path();
      for (var i = 0; i < 6; i++) {
        final a = i * math.pi / 3 + math.pi / 6;
        final p = Offset(48 + math.cos(a) * 58, 51 + math.sin(a) * 58);
        i == 0 ? hex.moveTo(p.dx, p.dy) : hex.lineTo(p.dx, p.dy);
      }
      hex.close();
      c.drawPath(hex, Paint()..color = const Color(0x3370f0ff));
      mzArtLine(c, hex, const Color(0xffa5f6ff), 2.4);
      _shine(c, const Rect.fromLTWH(14, 16, 26, 10), .35);
    case MzEnemy.giant:
      // A whole scratching post for a club; it falls with the blow.
      c.save();
      c.translate(20, 76);
      c.rotate(-.42 - attack * 1.05);
      _slab(
        c,
        const Rect.fromLTWH(-7, -62, 14, 72),
        const Color(0xffcfa66a),
        radius: 5,
        material: MzMaterial.wood,
      );
      for (var i = 0; i < 9; i++) {
        mzArtLine(
          c,
          Path()
            ..moveTo(-7, -54 + i * 6.5)
            ..lineTo(7, -57 + i * 6.5),
          const Color(0xff8c6a38),
          1.7,
        );
      }
      _slab(
        c,
        const Rect.fromLTWH(-17, -70, 34, 10),
        const Color(0xff7d5a86),
        material: MzMaterial.fur,
      );
      c.restore();
      _leg(
        c,
        CatKind.maru,
        const Offset(36, 72),
        const Offset(20, 77),
        undead: true,
      );
    default:
      break;
  }
}

/// Dr. Maru Cat-trófico pilots a mechanical cat, like Zombot and its doctor.
void _boss(Canvas c, double phase, double hurt, double performance) {
  final wave = phase * math.pi * 2 / mzIdleLoop, sway = math.sin(wave);
  const steel = Color(0xff7d8fa8), dark = Color(0xff3b4660);
  for (final side in [-1.0, 1.0]) {
    c.save();
    c.translate(50 + side * 38, 54);
    c.scale(side, 1);
    c.rotate(-.12 + sway * .05 - performance * .75);
    _slab(c, const Rect.fromLTWH(-6, -4, 15, 30), steel, radius: 6);
    _slab(c, const Rect.fromLTWH(-9, 22, 22, 17), dark, radius: 6);
    for (var i = 0; i < 3; i++) {
      _shape(
        c,
        _polygon([
          Offset(-8 + i * 7.0, 37),
          Offset(-2 + i * 7.0, 37),
          Offset(-5 + i * 7.0, 47),
        ]),
        const Color(0xffe8eef0),
        stroke: 1.2,
        material: MzMaterial.metal,
      );
    }
    c.restore();
  }
  for (final x in [18.0, 58.0]) {
    _slab(c, Rect.fromLTWH(x, 80, 24, 19), dark, radius: 7);
  }
  _slab(c, const Rect.fromLTWH(14, 46, 72, 42), steel, radius: 17);
  _slab(c, const Rect.fromLTWH(32, 62, 36, 18), dark, radius: 6);
  final heat = Color.lerp(
    const Color(0xffff7a3c),
    const Color(0xfffff2b5),
    math.max(performance, hurt) * .8 + .2 * (sway + 1) / 2,
  )!;
  for (var i = 0; i < 4; i++) {
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(36 + i * 7.5, 65, 5, 12),
        const Radius.circular(2),
      ),
      Paint()..color = heat,
    );
  }
  // The machine's head, with ears of plate and lamps for eyes.
  for (final side in [-1.0, 1.0]) {
    _shape(
      c,
      _polygon([
        Offset(50 + side * 18, 14),
        Offset(50 + side * 35, -9),
        Offset(50 + side * 42, 24),
      ]),
      steel,
      material: MzMaterial.metal,
    );
  }
  _slab(c, const Rect.fromLTWH(6, 10, 88, 46), steel, radius: 20);
  for (final x in [12.0, 63.0]) {
    _oval(c, Rect.fromLTWH(x, 22, 25, 21), dark);
    _oval(
      c,
      Rect.fromLTWH(x + 4, 25, 17, 15),
      hurt > .1 ? Colors.white : const Color(0xffff5247),
      material: MzMaterial.ice,
      stroke: 1.2,
    );
    c.drawOval(
      Rect.fromLTWH(x + 7, 27, 4, 11),
      Paint()..color = const Color(0xff4a0f18),
    );
  }
  _slab(c, const Rect.fromLTWH(24, 45, 52, 9), dark, radius: 4);
  for (var i = 0; i < 6; i++) {
    _shape(
      c,
      _polygon([
        Offset(28 + i * 8.0, 46),
        Offset(33 + i * 8.0, 46),
        Offset(30.5 + i * 8.0, 52),
      ]),
      const Color(0xffeef2ef),
      stroke: .8,
    );
  }
  // The doctor under the glass dome.
  _head(c, CatKind.maru, Offset(50, 1 + sway), .47, turn: -.2, undead: true);
  _shape(
    c,
    _polygon([
      const Offset(37, 12),
      const Offset(63, 12),
      const Offset(67, 19),
      const Offset(33, 19),
    ]),
    const Color(0xfff4f4ee),
    stroke: 1.2,
  );
  final dome = Path()
    ..moveTo(24, 17)
    ..cubicTo(22, -27, 78, -27, 76, 17)
    ..close();
  c.drawPath(dome, Paint()..color = const Color(0x3a9fe8f2));
  mzArtLine(c, dome, const Color(0xffd6f7fb), 2);
  _shine(c, const Rect.fromLTWH(31, -14, 9, 16), .5);
}
