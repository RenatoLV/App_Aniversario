part of 'mz_character_art.dart';

const _stemGreen = Color(0xff57a83c), _leafGreen = Color(0xff74c344);

CatKind _defenderCat(MzCat kind) => switch (kind) {
  MzCat.sunflower ||
  MzCat.barrier ||
  MzCat.mine ||
  MzCat.catapult ||
  MzCat.laser => CatKind.maru,
  _ => CatKind.lady,
};

void _leaf(
  Canvas c,
  Offset root,
  double angle,
  double length,
  double width, [
  Color color = _leafGreen,
]) {
  c.save();
  c.translate(root.dx, root.dy);
  c.rotate(angle);
  _shape(
    c,
    Path()
      ..moveTo(0, 0)
      ..cubicTo(length * .2, -width, length * .7, -width, length, 0)
      ..cubicTo(length * .7, width * .75, length * .2, width * .8, 0, 0)
      ..close(),
    color,
    stroke: 1.5,
  );
  mzArtLine(
    c,
    Path()
      ..moveTo(length * .08, 0)
      ..quadraticBezierTo(length * .5, -width * .16, length * .86, 0),
    Color.lerp(color, const Color(0xff1c4a22), .5)!,
    1.2,
  );
  c.restore();
}

/// Stem and base leaves shared by every plant with a flower-like head.
void _stem(
  Canvas c,
  double sway, {
  double top = 66,
  Color stem = _stemGreen,
  Color leaf = _leafGreen,
}) {
  final path = Path()
    ..moveTo(50, 97)
    ..quadraticBezierTo(46, (97 + top) / 2, 50, top);
  mzArtLine(c, path, Color.lerp(stem, const Color(0xff10301c), .6)!, 11.5);
  mzArtLine(c, path, stem, 8.5);
  mzArtLine(
    c,
    path.shift(const Offset(-1.8, 0)),
    Color.lerp(stem, Colors.white, .4)!,
    2,
  );
  _leaf(c, const Offset(50, 95), math.pi + .30 + sway, 35, 11, leaf);
  _leaf(c, const Offset(50, 95), -.30 - sway, 35, 11, leaf);
  _leaf(
    c,
    const Offset(50, 97),
    math.pi - .08 + sway * .5,
    24,
    8,
    Color.lerp(leaf, stem, .6)!,
  );
  _leaf(
    c,
    const Offset(50, 97),
    .08 - sway * .5,
    24,
    8,
    Color.lerp(leaf, stem, .6)!,
  );
}

/// The round snout of a pea shooter, with whatever it throws waiting inside.
void _muzzle(
  Canvas c,
  Color color, {
  required double attack,
  required double prepare,
  required void Function(Canvas) load,
}) {
  c.save();
  c.translate(68, 54);
  c.scale(1 + attack * .16 - prepare * .14, 1 + prepare * .16);
  _shape(
    c,
    Path()
      ..moveTo(5, -9)
      ..quadraticBezierTo(14, -9, 22, -13)
      ..lineTo(22, 13)
      ..quadraticBezierTo(14, 9, 5, 9)
      ..quadraticBezierTo(-4, 0, 5, -9)
      ..close(),
    color,
  );
  _oval(
    c,
    const Rect.fromLTWH(16, -14, 14, 28),
    Color.lerp(color, Colors.white, .22)!,
  );
  c.drawOval(
    const Rect.fromLTWH(19.5, -9.5, 8, 19),
    Paint()..color = const Color(0xff1f3a28),
  );
  if (attack < .25) load(c);
  c.restore();
}

void _defender(
  Canvas c,
  MzCat kind,
  double phase, {
  bool armor = false,
  bool armed = false,
  double attack = 0,
  double prepare = 0,
  double power = 0,
  double wear = 0,
}) {
  final wave = phase * math.pi * 2 / mzIdleLoop;
  final sway = math.sin(wave) * .05, bob = math.sin(wave) * 1.2;
  final blink = (phase % mzIdleLoop) > mzIdleLoop * .93;
  final cat = _defenderCat(kind);
  final accent = MzArt.accent(kind);
  void head(
    Offset p,
    double scale, {
    double turn = .34,
    double joy = 0,
    double anger = 0,
    double tilt = 0,
    CatKind? who,
  }) => _head(
    c,
    who ?? cat,
    p,
    scale,
    turn: turn,
    joy: joy,
    anger: math.max(anger, math.max(power, prepare) * .7),
    tilt: tilt + sway * .5 + attack * .05 - prepare * .07,
    blink: blink && attack == 0,
  );

  switch (kind) {
    case MzCat.launcher:
      _stem(c, sway);
      c.translate(attack * -3, bob);
      // The pod wraps the head and leaves a curl behind.
      _leaf(c, const Offset(26, 34), math.pi + .55 - sway, 27, 9);
      _leaf(c, const Offset(24, 46), math.pi - .15 + sway, 22, 8);
      _oval(c, const Rect.fromLTWH(10, 8, 76, 68), const Color(0xff68bd3d));
      _shine(c, const Rect.fromLTWH(20, 13, 22, 9), .4);
      head(const Offset(47, 43), .83, anger: attack * .5);
      _muzzle(
        c,
        const Color(0xff7ed047),
        attack: attack,
        prepare: prepare,
        load: (c) =>
            _yarn(c, const Offset(23.5, 0), 7, const Color(0xff9be05a)),
      );
    case MzCat.sunflower:
      _stem(c, sway);
      c.translate(0, bob);
      for (final (count, radius, length, color) in const [
        (14, 27.0, 25.0, Color(0xffee9d1c)),
        (13, 25.0, 20.0, Color(0xffffd23f)),
      ]) {
        for (var i = 0; i < count; i++) {
          c.save();
          c.translate(50, 43);
          c.rotate(
            i * math.pi * 2 / count +
                (count.isEven ? .22 : 0) +
                math.sin(wave + i) * .03 +
                power * .4,
          );
          _shape(
            c,
            Path()
              ..moveTo(radius - 8, -7)
              ..cubicTo(
                radius + length * .4,
                -11,
                radius + length * .8,
                -7,
                radius + length,
                0,
              )
              ..cubicTo(
                radius + length * .8,
                7,
                radius + length * .4,
                11,
                radius - 8,
                7,
              )
              ..close(),
            Color.lerp(color, const Color(0xfffffbd0), power * .75)!,
            stroke: 1.4,
          );
          c.restore();
        }
      }
      _oval(c, const Rect.fromLTWH(18, 12, 64, 62), const Color(0xff9a5a24));
      head(
        const Offset(50, 44),
        .8,
        turn: .12,
        joy: power > 0 || prepare > .1 ? .5 : 0,
      );
    case MzCat.barrier:
      _nut(c, wear, back: true);
      head(const Offset(51, 47), .86, turn: .22, anger: wear * .8);
      _nut(c, wear, back: false);
      if (armor) {
        _slab(
          c,
          const Rect.fromLTWH(11, 70, 80, 12),
          const Color(0xffa9bcc4),
          radius: 5,
        );
        _slab(
          c,
          const Rect.fromLTWH(24, 12, 54, 13),
          const Color(0xffc3d2d6),
          radius: 6,
        );
        for (final x in [18.0, 50.0, 82.0]) {
          _oval(
            c,
            Rect.fromCircle(center: Offset(x, 76), radius: 2.6),
            MzArt.gold,
            stroke: 1,
          );
        }
      }
    case MzCat.ice:
      const leaf = Color(0xff67c3d8);
      _stem(c, sway, stem: const Color(0xff4b9db4), leaf: leaf);
      c.translate(attack * -3, bob);
      for (final (y, a, l) in const [
        (24.0, .75, 26.0),
        (38.0, .22, 30.0),
        (53.0, -.28, 25.0),
      ]) {
        c.save();
        c.translate(24, y);
        c.rotate(math.pi + a + sway);
        _shape(
          c,
          _polygon([
            const Offset(-4, -8),
            Offset(l * .6, -6),
            Offset(l, 0),
            Offset(l * .6, 5),
            const Offset(-4, 8),
          ]),
          const Color(0xffbdf1fb),
          material: MzMaterial.ice,
          stroke: 1.4,
        );
        c.restore();
      }
      _oval(c, const Rect.fromLTWH(10, 8, 76, 68), const Color(0xff74cfe6));
      _shine(c, const Rect.fromLTWH(20, 13, 22, 9), .6);
      head(const Offset(47, 43), .83, anger: attack * .4);
      _muzzle(
        c,
        const Color(0xff93dff0),
        attack: attack,
        prepare: prepare,
        load: (c) => _oval(
          c,
          const Rect.fromLTWH(17, -7, 14, 14),
          const Color(0xffeafcff),
          material: MzMaterial.ice,
          stroke: 1,
        ),
      );
    case MzCat.mine:
      final up = armed ? 0.0 : 24.0;
      c.save();
      c.clipRect(const Rect.fromLTWH(-20, -40, 140, 130));
      _oval(
        c,
        Rect.fromLTWH(16, 27 + up - power * 6, 70, 68),
        const Color(0xffd9ab63),
      );
      for (final (x, y) in const [(24.0, 66.0), (77.0, 60.0), (73.0, 76.0)]) {
        c.drawOval(
          Rect.fromCenter(center: Offset(x, y + up), width: 5, height: 3.4),
          Paint()..color = const Color(0xff9a6e36),
        );
      }
      head(
        Offset(51, 58 + up - power * 6 + (armed ? bob * .4 : 0)),
        .78,
        turn: .1,
        anger: armed ? .55 : 0,
      );
      final tip = Offset(51 + math.sin(wave * 2) * 1.5, 14 + up - power * 6);
      mzArtLine(
        c,
        Path()
          ..moveTo(51, 36 + up)
          ..lineTo(tip.dx, tip.dy),
        const Color(0xff4a4a4d),
        2.6,
      );
      final lit = armed && math.sin(wave * 4) > -.2;
      if (lit) {
        c.drawCircle(tip, 10, Paint()..color = const Color(0x55ff5a4a));
      }
      _oval(
        c,
        Rect.fromCircle(center: tip, radius: 5.5),
        lit ? const Color(0xffff5a48) : const Color(0xff9c4a42),
      );
      c.restore();
      _shape(
        c,
        Path()
          ..moveTo(8, 97)
          ..quadraticBezierTo(8, 82, 22, 84)
          ..quadraticBezierTo(29, 74, 42, 81)
          ..quadraticBezierTo(55, 73, 66, 81)
          ..quadraticBezierTo(80, 75, 84, 86)
          ..quadraticBezierTo(95, 87, 94, 97)
          ..quadraticBezierTo(50, 104, 8, 97)
          ..close(),
        const Color(0xff875630),
      );
      for (final x in [23.0, 46.0, 71.0]) {
        c.drawOval(
          Rect.fromLTWH(x, 90, 8, 4),
          Paint()..color = const Color(0xffa9764a),
        );
      }
    case MzCat.bomb:
      final swell = 1 + prepare * .22, shake = math.sin(phase * 60) * prepare;
      mzArtLine(
        c,
        Path()
          ..moveTo(28, 46)
          ..quadraticBezierTo(34, 18, 56, 10)
          ..quadraticBezierTo(70, 22, 72, 38),
        const Color(0xff2f5d2a),
        5.5,
      );
      mzArtLine(
        c,
        Path()
          ..moveTo(28, 46)
          ..quadraticBezierTo(34, 18, 56, 10)
          ..quadraticBezierTo(70, 22, 72, 38),
        _leafGreen,
        3,
      );
      _leaf(c, const Offset(55, 11), -.25 + sway, 30, 10);
      for (final (who, x, y, r, side) in const [
        (CatKind.maru, 28.0, 68.0, 27.0, -1),
        (CatKind.lady, 73.0, 62.0, 25.0, 1),
      ]) {
        c.save();
        c.translate(x + side * prepare * 3 + shake, y + bob * side);
        c.scale(swell);
        _oval(
          c,
          Rect.fromCircle(center: Offset.zero, radius: r),
          Color.lerp(
            const Color(0xffd92c3a),
            const Color(0xffffc36a),
            prepare * .6,
          )!,
        );
        _shine(c, Rect.fromLTWH(-r * .72, -r * .82, r * .5, r * .26), .55);
        _head(
          c,
          who,
          const Offset(0, 1),
          r / 46,
          turn: -side * .2,
          anger: .7,
          blink: blink,
        );
        c.restore();
      }
    case MzCat.catapult:
      final throwing = (-.62 + attack * 1.3 - prepare * .4 + sway);
      _leaf(c, const Offset(46, 95), math.pi + .22, 40, 13);
      _leaf(c, const Offset(56, 95), -.22, 40, 13);
      // The spoon grows from behind the cabbage.
      c.save();
      c.translate(38, 66);
      c.rotate(throwing);
      final arm = Path()
        ..moveTo(0, 6)
        ..quadraticBezierTo(-5, -26, 0, -52);
      mzArtLine(c, arm, const Color(0xff28501f), 9);
      mzArtLine(c, arm, _stemGreen, 6);
      if (attack < .2) {
        _yarn(c, const Offset(0, -64), 13, const Color(0xffe58a3c));
      }
      _shape(
        c,
        Path()
          ..moveTo(-15, -60)
          ..quadraticBezierTo(0, -40, 15, -60)
          ..quadraticBezierTo(11, -44, 0, -44)
          ..quadraticBezierTo(-11, -44, -15, -60)
          ..close(),
        const Color(0xff8ed14e),
      );
      c.restore();
      c.translate(0, bob * .6);
      for (final (a, l, w) in const [
        (2.55, 36.0, 17.0),
        (.55, 36.0, 17.0),
        (3.35, 36.0, 15.0),
        (-.22, 36.0, 15.0),
      ]) {
        _leaf(c, const Offset(53, 70), a, l + 6, w, const Color(0xff95d65a));
      }
      head(const Offset(54, 60), .74, turn: .3, anger: attack * .5);
      _shape(
        c,
        Path()
          ..moveTo(20, 80)
          ..quadraticBezierTo(38, 72, 53, 84)
          ..quadraticBezierTo(68, 72, 87, 79)
          ..quadraticBezierTo(80, 98, 53, 98)
          ..quadraticBezierTo(27, 98, 20, 80)
          ..close(),
        const Color(0xffb5e677),
      );
    case MzCat.boomerang:
      _stem(c, sway, leaf: const Color(0xff9cc93f));
      c.translate(0, bob);
      c.save();
      c.translate(47, 42);
      c.rotate(-prepare * .5 + math.max(attack, power) * 2.4);
      for (var i = 0; i < 5; i++) {
        c.save();
        c.rotate(i * math.pi * 2 / 5 - math.pi / 2);
        _shape(
          c,
          Path()
            ..moveTo(18, -16)
            ..quadraticBezierTo(50, -26, 54, 5)
            ..quadraticBezierTo(39, -5, 18, 16)
            ..close(),
          i.isEven ? const Color(0xffffc93e) : const Color(0xfff3a02c),
        );
        c.restore();
      }
      c.restore();
      head(const Offset(47, 43), .76, turn: .4, anger: attack * .6);
      if (attack < .3) {
        c.save();
        c.translate(82, 72);
        c.rotate(-.5 - prepare * .7);
        _fish(c, Offset.zero, 25, const Color(0xffffe07a));
        c.restore();
      }
      _leg(c, cat, const Offset(60, 72), Offset(80 - prepare * 6, 77));
    case MzCat.spring:
      final lift =
          math.sin((1 - math.max(attack, power)) * math.pi * 3) *
              math.max(attack, power) *
              10 -
          math.max(attack, power) * 20 +
          prepare * 9 +
          bob -
          7;
      _slab(
        c,
        const Rect.fromLTWH(20, 88, 62, 10),
        const Color(0xff7b8c96),
        radius: 5,
      );
      final top = 70 + lift;
      for (final (width, color) in const [
        (6.0, Color(0xff46525c)),
        (3.4, Color(0xffe3edf1)),
      ]) {
        final coil = Path()..moveTo(32, top);
        for (var i = 1; i <= 5; i++) {
          final y = top + (90 - top) * i / 5;
          coil.lineTo(i.isOdd ? 71 : 31, y);
        }
        mzArtLine(c, coil, color, width);
      }
      c.translate(0, lift);
      for (final a in [3.5, 2.95, -.36, .2]) {
        _leaf(c, const Offset(51, 68), a, 42, 13, const Color(0xff7fcf57));
      }
      _oval(
        c,
        const Rect.fromLTWH(24, 62, 54, 14),
        const Color(0xffb79be6),
        material: MzMaterial.metal,
      );
      head(const Offset(51, 41), .84, turn: .25, joy: attack > .2 ? .5 : 0);
      _leaf(c, const Offset(49, 14), -1.1 + sway, 18, 6);
      _leaf(c, const Offset(49, 14), -2.0 + sway, 18, 6);
    case MzCat.lightning:
      final charge = math.max(attack, math.max(power, prepare * .6));
      _stem(
        c,
        sway,
        stem: const Color(0xff4d9a8b),
        leaf: const Color(0xff63bfa6),
      );
      c.translate(0, bob);
      if (charge > 0) {
        c.drawCircle(
          const Offset(49, 42),
          48,
          Paint()
            ..shader =
                RadialGradient(
                  colors: [
                    const Color(0xfffff3a0).withValues(alpha: .7 * charge),
                    const Color(0x00fff3a0),
                  ],
                ).createShader(
                  Rect.fromCircle(center: const Offset(49, 42), radius: 48),
                ),
        );
      }
      // A storm cloud for a mane.
      for (final (x, y, r) in const [
        (20.0, 40.0, 16.0),
        (30.0, 22.0, 17.0),
        (50.0, 15.0, 17.0),
        (69.0, 23.0, 17.0),
        (78.0, 41.0, 16.0),
        (66.0, 59.0, 15.0),
        (33.0, 59.0, 15.0),
      ]) {
        _oval(
          c,
          Rect.fromCircle(center: Offset(x, y), radius: r),
          Color.lerp(
            const Color(0xff6b78b0),
            const Color(0xffc7d2ff),
            charge * .7,
          )!,
        );
      }
      c.drawCircle(
        const Offset(49, 40),
        30,
        Paint()..color = const Color(0xff7f8cc4),
      );
      _bolt(c, Offset(17, 12 + bob), 13);
      _bolt(c, Offset(82, 12 - bob), 13);
      head(const Offset(49, 42), .76, turn: .3, anger: charge * .8);
      _bolt(c, const Offset(50, 80), 11);
    case MzCat.laser:
      const teal = Color(0xff3fbfae);
      _stem(c, sway, stem: const Color(0xff2f8f8a), leaf: teal);
      c.translate(attack * -2, bob);
      _leaf(c, const Offset(24, 36), math.pi + .5, 26, 9, teal);
      _oval(c, const Rect.fromLTWH(10, 8, 76, 68), const Color(0xff52d0bd));
      _shine(c, const Rect.fromLTWH(20, 13, 22, 9), .5);
      head(const Offset(47, 43), .83, turn: .3);
      // Goggles over the eyes and an emitter aimed at the lane.
      _slab(
        c,
        const Rect.fromLTWH(24, 35, 54, 17),
        const Color(0xff365b66),
        radius: 8,
      );
      final glow = math.max(attack, math.max(power, prepare));
      c.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(28, 38.5, 46, 10),
          const Radius.circular(5),
        ),
        Paint()
          ..color = Color.lerp(
            const Color(0xff4fe6d6),
            const Color(0xffffffff),
            glow * .8,
          )!,
      );
      _shine(c, const Rect.fromLTWH(31, 39.5, 12, 3.5), .8);
      _slab(
        c,
        const Rect.fromLTWH(74, 36, 20, 14),
        const Color(0xff86a7ad),
        radius: 4,
      );
      _oval(
        c,
        const Rect.fromLTWH(88, 34, 11, 18),
        Color.lerp(accent, Colors.white, .3 + glow * .6)!,
        material: MzMaterial.ice,
      );
      if (glow > 0) {
        c.drawCircle(
          const Offset(95, 43),
          6 + glow * 9,
          Paint()..color = const Color(0x889afff0),
        );
      }
  }
}

void _nut(Canvas c, double wear, {required bool back}) {
  const shell = Color(0xffb9793a);
  if (back) {
    final silhouette = Path()
      ..moveTo(50, 5)
      ..cubicTo(88, 4, 96, 40, 94, 66)
      ..cubicTo(92, 92, 74, 99, 51, 99)
      ..cubicTo(27, 99, 9, 92, 7, 66)
      ..cubicTo(5, 38, 14, 4, 50, 5)
      ..close();
    _shape(c, silhouette, shell, stroke: 2.2);
    c.save();
    c.clipPath(silhouette);
    for (final side in [-1.0, 1.0]) {
      for (var i = 0; i < 3; i++) {
        mzArtLine(
          c,
          Path()
            ..moveTo(50 + side * (12 + i * 12), 2)
            ..quadraticBezierTo(
              50 + side * (34 + i * 9),
              40,
              50 + side * (22 + i * 11),
              100,
            ),
          const Color(0xff8a5324),
          1.8,
        );
      }
    }
    _shine(c, const Rect.fromLTWH(18, 10, 30, 10), .28);
    c.restore();
    return;
  }
  // The lower half of the shell, in front of the chin.
  final front = Path()
    ..moveTo(8, 70)
    ..quadraticBezierTo(29, 77, 51, 74)
    ..quadraticBezierTo(73, 77, 93, 69)
    ..cubicTo(91, 92, 74, 99, 51, 99)
    ..cubicTo(28, 99, 10, 92, 8, 70)
    ..close();
  _shape(c, front, const Color(0xffc98a47), stroke: 2);
  mzArtLine(
    c,
    Path()
      ..moveTo(51, 75)
      ..quadraticBezierTo(48, 88, 51, 98),
    const Color(0xff8a5324),
    1.8,
  );
  const crack = Color(0xff4d2b14);
  if (wear > .33) {
    mzArtLine(
      c,
      Path()
        ..moveTo(72, 74)
        ..lineTo(66, 82)
        ..lineTo(73, 87)
        ..lineTo(68, 96)
        ..moveTo(82, 18)
        ..lineTo(74, 26)
        ..lineTo(84, 33)
        ..lineTo(80, 42),
      crack,
      2.4,
    );
  }
  if (wear > .66) {
    _shape(
      c,
      _polygon(const [
        Offset(6, 62),
        Offset(20, 66),
        Offset(15, 75),
        Offset(27, 80),
        Offset(18, 90),
        Offset(8, 82),
      ]),
      const Color(0xff5c3518),
      stroke: 1.4,
    );
    mzArtLine(
      c,
      Path()
        ..moveTo(16, 24)
        ..lineTo(24, 32)
        ..lineTo(15, 40)
        ..moveTo(38, 77)
        ..lineTo(44, 86)
        ..lineTo(37, 95),
      crack,
      2.4,
    );
  }
}
