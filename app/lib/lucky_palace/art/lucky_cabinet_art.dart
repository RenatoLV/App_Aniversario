import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../sprite_cache.dart';
import '../../cat_character.dart';
import '../lucky_palace_theme.dart';
import '../casino_outfit.dart';
import 'lucky_symbol_art.dart';
import 'lucky_cabinet_geometry.dart';
import 'lucky_reward_burst.dart';
import '../lucky_demo.dart';

/// Static cabinet and animated foreground have separate repaint boundaries.
class LuckyCabinetArt extends StatelessWidget {
  const LuckyCabinetArt({
    super.key,
    required this.portrait,
    required this.spinButton,
    required this.frame,
    required this.onPull,
    required this.onRelease,
    required this.onLeverTap,
    this.integrated = false,
  });
  final bool portrait;
  final bool integrated;
  final Widget spinButton;
  final LuckyDemoFrame frame;
  final ValueChanged<double> onPull;
  final VoidCallback onRelease, onLeverTap;

  Rect _buttonRect(LuckyCabinetGeometry geometry, Size size) {
    final base = geometry.button(size);
    if (integrated) {
      final diameter = geometry
          .project(geometry.spin, size)
          .height
          .clamp(68.0, 86.0);
      final top = math.max(
        base.center.dy - diameter / 2,
        geometry.project(geometry.board, size).bottom + 6,
      );
      return Rect.fromLTWH(
        base.center.dx - diameter / 2,
        top,
        diameter,
        diameter,
      );
    }
    final top = math.max(
      base.top,
      geometry.project(geometry.board, size).bottom + 6,
    );
    return Rect.fromLTWH(base.left, top, base.width, base.height);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label:
        'Maru Lucky 777. Gabinete ilustrado de cinco rodillos y tres filas, '
        'con Maru y Lady como anfitriones. ${frame.referenceCost == null ? 'Muestra de arte sin apuestas.' : 'Juego con fichas del casino.'}',
    child: RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          final geometry = LuckyCabinetGeometry(portrait);
          return Stack(
            children: [
              Positioned.fromRect(
                rect: geometry.project(Offset.zero & geometry.design, size),
                child: const IgnorePointer(
                  child: SizedBox(key: ValueKey('lucky-art-bounds')),
                ),
              ),
              Positioned.fromRect(
                rect: geometry.project(geometry.board, size),
                child: const IgnorePointer(
                  child: SizedBox(key: ValueKey('lucky-reels-bounds')),
                ),
              ),
              Positioned.fill(
                child: integrated
                    ? (portrait
                          ? const RepaintBoundary(
                              child: CustomPaint(
                                painter: LuckyCabinetPainter(
                                  portrait: true,
                                  foreground: false,
                                  room: false,
                                ),
                              ),
                            )
                          : const RepaintBoundary(
                              child: CustomPaint(
                                painter: LuckyCabinetPainter(
                                  portrait: false,
                                  foreground: false,
                                  room: false,
                                ),
                              ),
                            ))
                    : portrait
                    ? const RepaintBoundary(
                        child: CustomPaint(
                          painter: LuckyCabinetPainter(
                            portrait: true,
                            foreground: false,
                          ),
                        ),
                      )
                    : const RepaintBoundary(
                        child: CustomPaint(
                          painter: LuckyCabinetPainter(
                            portrait: false,
                            foreground: false,
                          ),
                        ),
                      ),
              ),
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: LuckyCabinetPainter(
                      portrait: portrait,
                      frame: frame,
                      maru: casinoOutfit(context, CatKind.maru),
                      lady: casinoOutfit(context, CatKind.lady),
                    ),
                  ),
                ),
              ),
              Positioned.fromRect(
                rect: geometry.leverHit(size),
                child: Semantics(
                  button: true,
                  label: 'Accionar palanca',
                  onTap: onLeverTap,
                  child: GestureDetector(
                    key: const ValueKey('lucky-lever'),
                    excludeFromSemantics: true,
                    behavior: HitTestBehavior.opaque,
                    onTap: onLeverTap,
                    onVerticalDragUpdate: (details) =>
                        onPull(details.delta.dy / (90 * geometry.scale(size))),
                    onVerticalDragEnd: (_) => onRelease(),
                    onVerticalDragCancel: onRelease,
                  ),
                ),
              ),
              Positioned.fromRect(
                rect: _buttonRect(geometry, size),
                child: spinButton,
              ),
            ],
          );
        },
      ),
    ),
  );
}

class LuckyCabinetPainter extends CustomPainter {
  const LuckyCabinetPainter({
    required this.portrait,
    this.foreground = true,
    this.room = true,
    this.frame = const LuckyDemoFrame(),
    this.maru = casinoMaru,
    this.lady = casinoLady,
  });
  final bool portrait, foreground, room;
  final LuckyDemoFrame frame;
  final CatOutfit maru, lady;

  static const symbols = [
    LuckySymbol.wild,
    LuckySymbol.churu,
    LuckySymbol.seven,
    LuckySymbol.lady,
    LuckySymbol.bell,
    LuckySymbol.fish,
    LuckySymbol.maru,
    LuckySymbol.yarn,
    LuckySymbol.scatter,
    LuckySymbol.seven,
    LuckySymbol.bell,
    LuckySymbol.scatter,
    LuckySymbol.fish,
    LuckySymbol.churu,
    LuckySymbol.yarn,
  ];

  static final _symbols = SpriteCache(maxBytes: 12 << 20);

  /// When the machine closes.
  static void release() => _symbols.clear();

  @override
  void paint(Canvas c, Size size) {
    final geometry = LuckyCabinetGeometry(portrait);
    final design = geometry.design;
    final scale = geometry.scale(size);
    if (!foreground && room) _room(c, size);
    c.save();
    c.translate(
      (size.width - design.width * scale) / 2,
      (size.height - design.height * scale) / 2,
    );
    c.scale(scale);
    if (!foreground) {
      _pedestal(c, geometry.console);
      // Rear metal spine makes the sign part of the same cabinet.
      final sign = portrait
          ? const Rect.fromLTWH(100, 4, 260, 78)
          : const Rect.fromLTWH(320, 0, 360, 66);
      for (final x in [sign.left + 28, sign.right - 28]) {
        final support = Rect.fromLTRB(
          x,
          sign.bottom - 9,
          x + 12,
          geometry.board.top + 5,
        );
        c.drawRect(
          support,
          Paint()..shader = LuckyPalette.goldGradient.createShader(support),
        );
        LuckyDrawing.line(
          c,
          support.topLeft,
          support.bottomLeft,
          LuckyPalette.goldLight,
          2,
        );
      }
      _marquee(c, sign);
      _cabinet(c, geometry.board, scale);
      _console(c, geometry.console);
      c.restore();
      return;
    }
    _host(c, geometry.maru, true);
    _host(c, geometry.lady, false);
    final grip = geometry.leverGrip(frame.pull);
    _lever(c, geometry.pivot, grip);
    _cabinet(c, geometry.board, scale);
    final rest = geometry.ladyRest;
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: rest + const Offset(0, 5),
          width: 48,
          height: 12,
        ),
        const Radius.circular(5),
      ),
      LuckyDrawing.fill(LuckyPalette.goldDark),
    );
    LuckyDrawing.line(
      c,
      rest - const Offset(24, 1),
      rest + const Offset(24, -1),
      LuckyPalette.goldLight,
      3,
    );
    _arm(c, geometry.maru, grip, true);
    _arm(c, geometry.lady, geometry.ladyRest, false);
    _cost(c, geometry.console);
    _prize(c, geometry.console);
    if (frame.settled && frame.hasReward) _celebration(c, geometry);
    if (frame.settled && frame.bigWin && !frame.reduced) {
      _coinRain(c, -geometry.origin(size) / scale & size / scale);
    }
    c.restore();
  }

  /// Deterministic coins over the whole cabinet, only for a 20x prize or more.
  void _coinRain(Canvas c, Rect area) {
    final t = (frame.seconds - 3.35) / 2.6;
    if (t <= 0 || t >= 1) return;
    c.save();
    c.clipRect(area);
    for (var i = 0; i < 40; i++) {
      final age = t * 1.7 - (i * 37 % 40) / 40 * .7;
      if (age <= 0 || age >= 1) continue;
      final x =
          area.left +
          ((i * 61 + 17) % 100) / 100 * area.width +
          math.sin(age * 5 + i) * 7;
      final y = area.top - 14 + (area.height + 28) * age * (.45 + .55 * age);
      final radius = 6.0 + i % 3 * 1.6;
      final alpha = ((1 - age) / .2).clamp(0.0, 1.0);
      c.save();
      c.translate(x, y);
      c.rotate(math.sin(age * 7 + i) * .5);
      c.scale(.25 + .75 * math.cos(age * 13 + i).abs(), 1);
      c.drawCircle(
        Offset.zero,
        radius,
        LuckyDrawing.fill(LuckyPalette.goldDark.withValues(alpha: alpha)),
      );
      c.drawCircle(
        const Offset(0, -1),
        radius - 1.2,
        LuckyDrawing.fill(LuckyPalette.gold.withValues(alpha: alpha)),
      );
      c.drawCircle(
        const Offset(0, -1),
        radius - 3,
        LuckyDrawing.stroke(LuckyPalette.goldLight.withValues(alpha: alpha), 1),
      );
      c.restore();
    }
    c.restore();
  }

  void _celebration(Canvas c, LuckyCabinetGeometry g) {
    if (frame.reduced) return;
    final free = frame.round?.grantedSpins ?? 0;
    final cost = frame.round?.simulatedCost ?? 0;
    final profit = frame.amount - cost;
    if (profit <= 0 && free == 0) return;
    LuckyRewardBurst.paint(
      c,
      g.board.deflate(6),
      // The winning lines are drawn first, then the plaque covers them.
      progress: (frame.seconds - 3.85) / 1.95,
      accent: free > 0 ? LuckyPalette.mint : LuckyPalette.goldLight,
      amount: frame.amount > 0 ? frame.shownAmount : free,
      heading: frame.amount == 0 && free > 0
          ? '¡GIROS GRATIS!'
          : profit <= 0
          ? 'PREMIO BRUTO'
          : frame.legendaryWin
          ? '¡PREMIO LEGENDARIO!'
          : frame.bigWin
          ? '¡GRAN PREMIO!'
          : '¡PREMIO!',
      extra: frame.amount > 0 && free > 0
          ? '+ $free ${free == 1 ? 'giro' : 'giros'} gratis'
          : null,
      grand: profit > 0 && frame.bigWin || free > 0,
    );
  }

  void _pedestal(Canvas c, Rect console) {
    final r = Rect.fromLTWH(
      console.left + 12,
      console.bottom - 4,
      console.width - 24,
      45,
    );
    c.drawOval(
      Rect.fromLTWH(console.left - 8, r.bottom - 7, console.width + 45, 25),
      LuckyDrawing.fill(const Color(0x66000000)),
    );
    c.drawRRect(
      RRect.fromRectAndRadius(r, const Radius.circular(13)),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xff241c2e), Color(0xff653249), Color(0xff251e2e)],
        ).createShader(r),
    );
    final tray = Rect.fromLTWH(
      r.left + r.width * .22,
      r.top + 8,
      r.width * .56,
      24,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(tray, const Radius.circular(8)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff110e1d), Color(0xff392c3d), Color(0xff9a6961)],
        ).createShader(tray),
    );
    LuckyDrawing.line(
      c,
      tray.bottomLeft,
      tray.bottomRight,
      LuckyPalette.gold,
      3,
    );
    LuckyDrawing.line(
      c,
      Offset(r.left + 12, r.bottom - 2),
      Offset(r.right - 12, r.bottom - 2),
      LuckyPalette.goldDark,
      5,
    );
  }

  void _console(Canvas c, Rect r) {
    final plane = Path()
      ..moveTo(r.left + 14, r.top)
      ..lineTo(r.right - 20, r.top)
      ..lineTo(r.right, r.bottom)
      ..quadraticBezierTo(r.center.dx, r.bottom + 10, r.left, r.bottom)
      ..close();
    c.drawPath(
      plane.shift(const Offset(0, 9)),
      LuckyDrawing.fill(LuckyPalette.goldDark),
    );
    c.drawPath(
      plane,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xffd47994), Color(0xff802848), Color(0xff431d36)],
        ).createShader(r),
    );
    c.drawPath(plane, LuckyDrawing.stroke(LuckyPalette.gold, 3));
    LuckyDrawing.line(
      c,
      r.topLeft + const Offset(22, 3),
      r.topRight - const Offset(25, -3),
      LuckyPalette.goldLight,
      2,
    );
  }

  void _cost(Canvas c, Rect r) {
    final w = r.width * .24;
    _plaque(
      c,
      Rect.fromCenter(
        center: Offset(r.left + w * .62, r.center.dy),
        width: w,
        height: r.height * .55,
      ),
      frame.referenceCost == null ? 'MODO' : 'COSTO',
      frame.referenceCost == null
          ? 'TALLER'
          : frame.referenceCost == 0
          ? 'GRATIS'
          : '${frame.referenceCost}',
    );
  }

  void _prize(Canvas c, Rect r) {
    final w = r.width * .24;
    _plaque(
      c,
      Rect.fromCenter(
        center: Offset(r.right - w * .62, r.center.dy),
        width: w,
        height: r.height * .55,
      ),
      frame.referenceCost != null
          ? 'PREMIO'
          : frame.round == null
          ? 'PREMIO DEMO'
          : 'CRÉDITOS',
      frame.settled ? '+${frame.shownAmount}' : '—',
    );
  }

  void _arm(Canvas c, Rect cat, Offset grip, bool maru) {
    // Attach below the neck rather than at the cheek. The curved foreleg follows
    // the host's bounce while its paw stays anchored to the lever or shelf.
    final unit = cat.width / 145;
    final shoulder =
        cat.topLeft +
        Offset(cat.width * (maru ? .62 : .64), cat.height * .76 - _hostLift);
    final wrist = grip + Offset(maru ? -2 * unit : 0, -2 * unit);
    final elbow = shoulder + Offset((maru ? 23 : 12) * unit, 13 * unit);
    final limb = Path()
      ..moveTo(shoulder.dx, shoulder.dy)
      ..quadraticBezierTo(elbow.dx, elbow.dy, wrist.dx, wrist.dy);
    final fur = maru ? const Color(0xff797565) : const Color(0xfffbf7ee);
    final shadow = maru ? const Color(0xff55594c) : const Color(0xffd9cfc3);
    final thickness = 13 * unit;
    c.drawPath(
      limb,
      Paint()
        ..isAntiAlias = true
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = thickness
        ..shader = LinearGradient(
          colors: [Color.lerp(fur, Colors.white, .16)!, fur, shadow],
          stops: const [0, .45, 1],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(limb.getBounds().inflate(thickness)),
    );
    Offset along(double t) =>
        shoulder * ((1 - t) * (1 - t)) +
        elbow * (2 * (1 - t) * t) +
        wrist * (t * t);
    if (maru) {
      // A short sleeve of whatever he is wearing; the bands belong to the fur.
      final body = this.maru.body;
      final cloth = body == null ? null : clothingById(body);
      if (cloth != null) {
        final tux = cloth.id == 'shirt_tux';
        LuckyDrawing.line(
          c,
          shoulder,
          along(.17),
          tux ? const Color(0xff383e40) : cloth.color,
          thickness,
        );
        final seam = along(.18);
        LuckyDrawing.line(
          c,
          seam + Offset(0, -5 * unit),
          seam + Offset(1 * unit, 5 * unit),
          tux
              ? const Color(0xffb6b9a4)
              : Color.lerp(cloth.color, Colors.white, .45)!,
          unit,
        );
      }
      for (final t in [.42, .62]) {
        final band = along(t);
        final tangent = (elbow - shoulder) * (1 - t) + (wrist - elbow) * t;
        final normal = Offset(-tangent.dy, tangent.dx) / tangent.distance;
        final stripe = Path()
          ..moveTo((band - normal * 4 * unit).dx, (band - normal * 4 * unit).dy)
          ..quadraticBezierTo(
            band.dx - unit,
            band.dy + unit,
            (band + normal * 3 * unit).dx,
            (band + normal * 3 * unit).dy,
          );
        c.drawPath(
          stripe,
          LuckyDrawing.stroke(const Color(0xff3f463a), 2 * unit),
        );
      }
    }
    // A rounded mitten silhouette, with small toe separations rather than a
    // pointed wedge or an oval pasted onto the end of the arm.
    c.save();
    c.translate(wrist.dx, wrist.dy);
    if (maru) {
      c.rotate(math.atan2(wrist.dy - elbow.dy, wrist.dx - elbow.dx) * .25);
    }
    c.scale(unit);
    c.drawOval(
      const Rect.fromLTWH(-10, 5, 22, 5),
      LuckyDrawing.fill(const Color(0x4030382f)),
    );
    final paw = Path()
      ..moveTo(-8, -5)
      ..cubicTo(-5, -8, 0, -8, 3, -6)
      ..cubicTo(8, -8, 12, -2, 10, 2)
      ..cubicTo(10, 6, 7, 8, 4, 7)
      ..cubicTo(2, 9, -1, 9, -3, 7)
      ..cubicTo(-7, 9, -10, 6, -9, 2)
      ..cubicTo(-11, 0, -10, -3, -8, -5)
      ..close();
    c.drawPath(
      paw,
      Paint()
        ..isAntiAlias = true
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(fur, Colors.white, .22)!, fur, shadow],
          stops: const [0, .65, 1],
        ).createShader(paw.getBounds()),
    );
    for (final x in [-3.0, 3.0]) {
      final toe = Path()
        ..moveTo(x, 3)
        ..quadraticBezierTo(x + .8, 5, x, 7);
      c.drawPath(
        toe,
        LuckyDrawing.stroke(
          maru ? const Color(0xff444d3d) : const Color(0xffbcae9e),
          .85,
        ),
      );
    }
    c.restore();
  }

  /// Bulbs travel around the frame while spinning, and faster on a prize.
  int get _lightStep {
    if (!foreground || !frame.started || frame.reduced) return 0;
    if (frame.celebration > 0) return (frame.seconds * 12).floor();
    if (frame.tensionColumn != null) return (frame.seconds * 45).floor();
    return frame.seconds < 3.35 ? (frame.seconds * 8).floor() : 0;
  }

  double get _hostLift => frame.hasReward
      ? frame.celebration *
            math.sin((frame.seconds - 3.35) * 13).abs() *
            (frame.bigWin ? 5 : 2)
      : 0;

  void _room(Canvas c, Size size) {
    final all = Offset.zero & size;
    c.drawRect(
      all,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -.2),
          radius: .95,
          colors: [Color(0xff3b2355), LuckyPalette.night],
        ).createShader(all),
    );
    // Broad theatrical beams, intentionally quiet behind the illustrations.
    for (var i = 0; i < 4; i++) {
      final x = size.width * (i / 3);
      final p = Path()
        ..moveTo(x, 0)
        ..lineTo(size.width * .5 + (i - 1.5) * 70, size.height * .84)
        ..lineTo(size.width * .5 + (i - 1.5) * 145, size.height * .84)
        ..close();
      c.drawPath(
        p,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              i.isEven ? const Color(0x2263e0d3) : const Color(0x22ef7ea8),
              Colors.transparent,
            ],
          ).createShader(all),
      );
    }
    for (final right in [false, true]) {
      c.save();
      if (right) {
        c.translate(size.width, 0);
        c.scale(-1, 1);
      }
      final curtain = Path()
        ..moveTo(0, 0)
        ..lineTo(size.width * .16, 0)
        ..cubicTo(
          size.width * .14,
          size.height * .3,
          size.width * .02,
          size.height * .38,
          size.width * .065,
          size.height,
        )
        ..lineTo(0, size.height)
        ..close();
      c.drawPath(
        curtain,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xff22152d), Color(0xff562449), Color(0xff2b1635)],
          ).createShader(Rect.fromLTWH(0, 0, size.width * .16, size.height)),
      );
      c.restore();
    }
    final floor = Rect.fromLTWH(
      0,
      size.height * .87,
      size.width,
      size.height * .13,
    );
    c.drawRect(
      floor,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff3e1e42), Color(0xff191329)],
        ).createShader(floor),
    );
    for (var i = 0; i < 14; i++) {
      final x = ((i * 137 + 43) % 997) / 997 * size.width;
      final y = ((i * 83 + 31) % 431) / 431 * size.height * .84;
      LuckyDrawing.star(
        c,
        Offset(x, y),
        i % 3 == 0 ? 5 : 2,
        i.isEven ? const Color(0x99ffe6a0) : const Color(0x7763e0d3),
      );
    }
  }

  void _marquee(Canvas c, Rect rect) {
    c.save();
    c.translate(rect.left, rect.top);
    c.scale(rect.width / 360, rect.height / 112);
    final p = Path()
      ..moveTo(10, 93)
      ..lineTo(13, 22)
      ..quadraticBezierTo(12, -4, 50, 14)
      ..lineTo(73, 23)
      ..quadraticBezierTo(180, 0, 287, 23)
      ..lineTo(310, 14)
      ..quadraticBezierTo(348, -4, 347, 22)
      ..lineTo(350, 93)
      ..quadraticBezierTo(180, 122, 10, 93);
    c.drawPath(
      p.shift(const Offset(0, 6)),
      LuckyDrawing.fill(LuckyPalette.ink),
    );
    c.drawPath(
      p,
      Paint()
        ..shader = LuckyPalette.goldGradient.createShader(
          const Rect.fromLTWH(0, 0, 360, 112),
        ),
    );
    c.drawPath(p, LuckyDrawing.stroke(LuckyPalette.goldDark, 3));
    c.save();
    c.translate(180, 56);
    c.scale(.94, .84);
    c.translate(-180, -56);
    c.drawPath(
      p,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xffc14678), Color(0xff721f4b), Color(0xff431c3c)],
        ).createShader(const Rect.fromLTWH(0, 0, 360, 112)),
    );
    c.restore();
    for (var i = 0; i < 15; i++) {
      c.drawCircle(
        Offset(28 + i * 21.7, 26 + math.sin(i / 14 * math.pi) * -9),
        2.6,
        LuckyDrawing.fill(LuckyPalette.goldLight),
      );
    }
    LuckyDrawing.text(
      c,
      'MARU',
      const Offset(180, 41),
      29,
      color: LuckyPalette.goldLight,
      outline: LuckyPalette.ink,
      width: 5,
    );
    LuckyDrawing.text(
      c,
      'LUCKY 777',
      const Offset(180, 79),
      39,
      color: LuckyPalette.goldLight,
      outline: const Color(0xff702240),
      width: 5,
    );
    c.restore();
  }

  void _host(Canvas c, Rect rect, bool maru) {
    if (!portrait) {
      for (final x in [rect.left + 33, rect.right - 42]) {
        final leg = Rect.fromLTWH(x, rect.bottom - 8, 12, 112);
        c.drawRRect(
          RRect.fromRectAndRadius(leg, const Radius.circular(4)),
          Paint()
            ..shader = const LinearGradient(
              colors: [Color(0xffb67c43), Color(0xff422638)],
            ).createShader(leg),
        );
      }
    }
    final shelf = Rect.fromLTWH(
      rect.left + 16,
      rect.bottom - 12,
      rect.width - 28,
      14,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(shelf, const Radius.circular(5)),
      LuckyDrawing.fill(LuckyPalette.goldDark),
    );
    LuckyDrawing.line(
      c,
      shelf.topLeft,
      shelf.topRight,
      LuckyPalette.goldLight,
      3,
    );
    c.drawOval(
      Rect.fromLTWH(
        rect.left + rect.width * .14,
        rect.bottom - 12,
        rect.width * .72,
        16,
      ),
      LuckyDrawing.fill(const Color(0x66000000)),
    );
    c.save();
    c.translate(rect.left, rect.top - _hostLift);
    final painter = maru
        ? MaruPainter(
            phase: .16 + frame.pull * .08,
            joy: frame.hasReward ? frame.celebration * .45 : 0,
            blink:
                frame.started &&
                    !frame.hasReward &&
                    frame.seconds > 3.35 &&
                    frame.seconds < 3.7
                ? 1
                : 0,
            showWorkingPaw: false,
            outfit: this.maru,
          )
        : LadyPainter(
            phase: .35 + frame.celebration * .08,
            joy: frame.hasReward ? frame.celebration * .6 : 0,
            blink:
                frame.started &&
                    !frame.hasReward &&
                    frame.seconds > 3.4 &&
                    frame.seconds < 3.8
                ? 1
                : 0,
            showWorkingPaw: false,
            outfit: lady,
          );
    painter.paint(c, rect.size);
    c.restore();
  }

  void _plaque(Canvas c, Rect rect, String first, String second) {
    final border = RRect.fromRectAndRadius(rect, const Radius.circular(13));
    c.drawRRect(
      border,
      Paint()..shader = LuckyPalette.goldGradient.createShader(rect),
    );
    c.drawRRect(border.deflate(3), LuckyDrawing.fill(LuckyPalette.night));
    LuckyDrawing.text(
      c,
      first,
      rect.center - const Offset(0, 9),
      portrait ? 13 : 17,
      color: LuckyPalette.goldLight,
    );
    LuckyDrawing.text(
      c,
      second,
      rect.center + const Offset(0, 11),
      portrait ? 18 : 23,
      color: LuckyPalette.mint,
    );
  }

  void _lever(Canvas c, Offset base, Offset end) {
    c.drawCircle(base, 21, LuckyDrawing.fill(LuckyPalette.goldDark));
    c.drawCircle(
      base - const Offset(0, 3),
      17,
      LuckyDrawing.fill(LuckyPalette.gold),
    );
    LuckyDrawing.line(c, base, end, LuckyPalette.ink, 12);
    LuckyDrawing.line(c, base, end, LuckyPalette.gold, 7);
    final r = Rect.fromCircle(center: end, radius: 18);
    c.drawCircle(
      end,
      18,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.4, -.5),
          colors: [
            LuckyPalette.goldLight,
            LuckyPalette.gold,
            LuckyPalette.goldDark,
          ],
        ).createShader(r),
    );
    c.drawCircle(end, 18, LuckyDrawing.stroke(LuckyPalette.ink, 2));
  }

  void _cabinet(Canvas c, Rect rect, double viewportScale) {
    c.save();
    c.translate(rect.left, rect.top);
    c.scale(rect.width / 760, rect.height / 420);
    const faceRect = Rect.fromLTWH(0, 0, 760, 420);
    final outer = RRect.fromRectAndRadius(faceRect, const Radius.circular(36));
    if (!foreground) {
      // Extruded right side and lower lip remain visible beyond the face.
      c.drawRRect(
        outer.shift(const Offset(25, 28)),
        LuckyDrawing.fill(const Color(0xff251a2c)),
      );
      final side = Path()
        ..moveTo(728, 9)
        ..lineTo(780, 40)
        ..lineTo(784, 405)
        ..quadraticBezierTo(784, 445, 733, 443)
        ..lineTo(718, 401)
        ..close();
      c.drawPath(
        side,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xffd49b4e), Color(0xff5f283e), Color(0xff321a2c)],
          ).createShader(const Rect.fromLTWH(718, 9, 66, 434)),
      );
      LuckyDrawing.line(
        c,
        const Offset(775, 55),
        const Offset(778, 401),
        const Color(0xffbb7951),
        3,
      );
      c.drawRRect(
        outer.shift(const Offset(0, 12)),
        LuckyDrawing.fill(const Color(0xff392033)),
      );
      c.drawRRect(
        outer,
        Paint()..shader = LuckyPalette.goldGradient.createShader(faceRect),
      );
      c.drawRRect(outer.deflate(6), LuckyDrawing.fill(LuckyPalette.enamel));
      c.drawRRect(
        outer.deflate(10),
        LuckyDrawing.stroke(const Color(0xfff7a5b0), 2),
      );
    }
    const innerRect = Rect.fromLTWH(28, 28, 704, 348);
    final bezel = RRect.fromRectAndRadius(innerRect, const Radius.circular(20));
    if (!foreground) {
      c.drawRRect(
        bezel,
        Paint()..shader = LuckyPalette.goldGradient.createShader(innerRect),
      );
    }
    final window = bezel.deflate(8);
    if (!foreground) c.drawRRect(window, LuckyDrawing.fill(LuckyPalette.cream));
    c.save();
    c.clipRRect(window);
    final cellW = window.width / 5;
    final cellH = window.height / 3;
    for (var column = 0; column < 5; column++) {
      final strip = Rect.fromLTWH(
        window.left + column * cellW,
        window.top,
        cellW,
        window.height,
      );
      if (!foreground) {
        c.drawRect(
          strip,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                Color(0xffaa7867),
                Color(0xfffff0d4),
                Color(0xfffffbed),
                Color(0xfffff0d4),
                Color(0xffad7c68),
              ],
              stops: [0, .16, .44, .82, 1],
            ).createShader(strip),
        );
      }
      if (!foreground && column > 0) {
        LuckyDrawing.line(
          c,
          strip.topLeft,
          strip.bottomLeft,
          const Color(0xffae7a62),
          2,
        );
        LuckyDrawing.line(
          c,
          strip.topLeft + const Offset(3, 0),
          strip.bottomLeft + const Offset(3, 0),
          const Color(0xfffff8db),
          2,
        );
      }
      if (foreground) {
        final pos = frame.reelPosition(column);
        final base = pos.floor();
        final fraction = pos - base;
        c.save();
        c.clipRect(strip);
        // Fifteen symbols of dozens of strokes each: drawn once, then copied.
        _symbols.begin(c);
        for (var row = -1; row <= 3; row++) {
          final center = Offset(
            strip.center.dx,
            window.top + (row + .5 - fraction) * cellH,
          );
          final aspect = (rect.width / 760) / (rect.height / 420);
          final symbolSize = math.min(cellW - 14, (cellH - 8) / aspect);
          final depth =
              (1 - .16 * ((center.dy - window.center.dy) / cellH).abs()).clamp(
                .65,
                1.0,
              );
          final winner = frame.settled && frame.winningCell(column, row);
          final pulse = winner
              ? 1 + frame.celebration * .08 * math.sin(frame.seconds * 12).abs()
              : 1.0;
          c.save();
          c.translate(center.dx, center.dy);
          final landingTime = frame.seconds - (2 + column * .22);
          final landing =
              frame.started &&
                  !frame.reduced &&
                  landingTime >= 0 &&
                  landingTime < .26
              ? math.sin(landingTime / .26 * math.pi) * .045
              : 0.0;
          c.scale(
            pulse * (1 + landing),
            depth * aspect * pulse * (1 - landing),
          );
          c.translate(-symbolSize / 2, -symbolSize / 2);
          final symbol = frame.symbolAt(column, base + row);
          final optical = symbolSize * (rect.width / 760) * viewportScale;
          _symbols.paint(
            c,
            (symbol, symbolSize, optical <= 40),
            Offset.zero & Size.square(symbolSize),
            (c) => LuckySymbolPainter(
              symbol,
              opticalSize: optical,
            ).paint(c, Size.square(symbolSize)),
          );
          c.restore();
        }
        _reelEffects(c, strip, column, cellH);
        c.restore();
      }
      if (foreground) {
        // Cylindrical roll-off above the printed symbols, under the glass.
        c.drawRect(
          strip,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0x99522d36),
                Color(0x00522d36),
                Color(0x00ffffff),
                Color(0x00522d36),
                Color(0xaa522d36),
              ],
              stops: [0, .16, .5, .84, 1],
            ).createShader(strip),
        );
      }
    }
    if (foreground) {
      c.drawPath(
        Path()
          ..moveTo(window.left + 2, window.top)
          ..lineTo(window.left + 86, window.top)
          ..lineTo(window.left + 222, window.bottom)
          ..lineTo(window.left + 198, window.bottom)
          ..close(),
        LuckyDrawing.fill(const Color(0x28ffffff)),
      );
    }
    if (foreground && frame.settled && frame.amount > 0) {
      const colors = [
        LuckyPalette.gold,
        LuckyPalette.mint,
        LuckyPalette.pink,
        Color(0xffbda5ff),
        Color(0xffffb67a),
      ];
      for (var i = 0; i < frame.wins.length; i++) {
        final win = frame.wins[i];
        final path = Path();
        for (var col = 0; col < win.count; col++) {
          final point = Offset(
            window.left + (col + .5) * cellW,
            window.top + (win.line.rows[col] + .5) * cellH,
          );
          if (col == 0) {
            path.moveTo(point.dx, point.dy);
          } else {
            path.lineTo(point.dx, point.dy);
          }
          c.drawCircle(
            point,
            6,
            LuckyDrawing.stroke(colors[i % colors.length], 2),
          );
        }
        final color = colors[i % colors.length];
        if (frame.lineReveal >= 1) {
          c.drawPath(
            path,
            LuckyDrawing.stroke(color.withValues(alpha: .72), 3),
          );
        } else {
          for (final metric in path.computeMetrics()) {
            final reach = metric.length * frame.lineReveal;
            c.drawPath(
              metric.extractPath(0, reach),
              LuckyDrawing.stroke(color, 6),
            );
            final tip = metric.getTangentForOffset(reach)?.position;
            if (tip != null) {
              LuckyDrawing.star(c, tip, 17, LuckyPalette.goldLight);
            }
          }
        }
      }
    }
    c.restore();
    // The layer in front draws them all; behind it they would only be hidden.
    // Off, lit and highlighted bulbs with bounded radial light on the metal.
    for (var i = 0; foreground && i < 27; i++) {
      final x = 27.0 + i * 27.2;
      for (final y in [16.0, 388.0]) {
        c.drawCircle(
          Offset(x, y + 1),
          5,
          LuckyDrawing.fill(const Color(0xff62213d)),
        );
        _bulb(c, Offset(x, y), (i + _lightStep) % 5);
      }
    }
    for (var i = 0; foreground && i < 11; i++) {
      for (final x in [15.0, 745.0]) {
        _bulb(c, Offset(x, 42 + i * 31), (i + _lightStep) % 5);
      }
    }
    LuckyDrawing.line(
      c,
      const Offset(264, 405),
      const Offset(355, 405),
      LuckyPalette.gold,
      1.5,
    );
    LuckyDrawing.paw(c, const Offset(380, 406), .24, LuckyPalette.goldLight);
    LuckyDrawing.line(
      c,
      const Offset(405, 405),
      const Offset(496, 405),
      LuckyPalette.gold,
      1.5,
    );
    c.restore();
  }

  /// Speed streaks, landing flash, suspense glow and prize spotlight.
  void _reelEffects(Canvas c, Rect strip, int column, double cellH) {
    if (!frame.started || frame.reduced) return;
    final speed = frame.reelSpeed(column);
    if (speed > .12) {
      c.drawRect(
        strip,
        LuckyDrawing.fill(
          const Color(0xfffff4dc).withValues(alpha: .42 * speed),
        ),
      );
      for (var i = 0; i < 5; i++) {
        final x = strip.left + strip.width * (.16 + i * .17);
        final length = strip.height * (.25 + (i * 3 % 5) * .09);
        final y =
            strip.top +
            (frame.seconds * 1900 + i * 131) % (strip.height + length) -
            length;
        LuckyDrawing.line(
          c,
          Offset(x, y),
          Offset(x, y + length),
          (i.isEven ? LuckyPalette.gold : LuckyPalette.pink).withValues(
            alpha: .55 * speed,
          ),
          4,
        );
      }
    }
    final landed = frame.seconds - (2 + column * .22);
    if (landed >= 0 && landed < .22) {
      c.drawRect(
        strip,
        LuckyDrawing.fill(
          Colors.white.withValues(alpha: .4 * (1 - landed / .22)),
        ),
      );
    }
    if (frame.tensionColumn case final target?) {
      if (column == target) {
        const glow = Color(0xff00a894);
        final beat = .5 + .5 * math.sin(frame.seconds * 70);
        c.drawRect(
          strip,
          Paint()
            ..shader = LinearGradient(
              colors: [
                glow.withValues(alpha: .55 + .3 * beat),
                glow.withValues(alpha: 0),
                glow.withValues(alpha: 0),
                glow.withValues(alpha: .55 + .3 * beat),
              ],
              stops: const [0, .3, .7, 1],
            ).createShader(strip),
        );
        c.drawRect(
          strip.deflate(3),
          LuckyDrawing.stroke(glow.withValues(alpha: .7 + .3 * beat), 10),
        );
      } else if (column < target) {
        for (var row = 0; row < 3; row++) {
          if (frame.result[row * 5 + column] != LuckySymbol.scatter) continue;
          c.drawCircle(
            Offset(strip.center.dx, strip.top + (row + .5) * cellH),
            cellH * .47,
            LuckyDrawing.stroke(const Color(0xff00a894), 7),
          );
        }
      } else {
        c.drawRect(
          strip,
          LuckyDrawing.fill(const Color(0xff24102c).withValues(alpha: .4)),
        );
      }
    }
    final spotlight = frame.spotlight;
    if (spotlight > 0) {
      for (var row = 0; row < 3; row++) {
        final cell = Rect.fromLTWH(
          strip.left,
          strip.top + row * cellH,
          strip.width,
          cellH,
        );
        if (frame.winningCell(column, row)) {
          c.drawRRect(
            RRect.fromRectAndRadius(cell.deflate(5), const Radius.circular(12)),
            LuckyDrawing.stroke(
              LuckyPalette.gold.withValues(
                alpha:
                    spotlight *
                    (.55 + .45 * math.sin(frame.seconds * 10).abs()),
              ),
              6,
            ),
          );
        } else {
          c.drawRect(
            cell,
            LuckyDrawing.fill(
              const Color(0xff24102c).withValues(alpha: .5 * spotlight),
            ),
          );
        }
      }
    }
  }

  void _bulb(Canvas c, Offset point, int level) {
    if (level == 0) {
      c.drawCircle(point, 3.3, LuckyDrawing.fill(const Color(0xff965c4c)));
      return;
    }
    if (level == 2 || level == 3) {
      c.drawCircle(
        point,
        11,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0x99ffedaf), Color(0x00ffedaf)],
          ).createShader(Rect.fromCircle(center: point, radius: 11)),
      );
    }
    c.drawCircle(
      point,
      3.5,
      LuckyDrawing.fill(
        level == 3 ? const Color(0xfffffff0) : LuckyPalette.gold,
      ),
    );
    c.drawCircle(
      point - const Offset(.8, .8),
      1.1,
      LuckyDrawing.fill(LuckyPalette.goldLight),
    );
  }

  @override
  bool shouldRepaint(LuckyCabinetPainter oldDelegate) =>
      oldDelegate.portrait != portrait ||
      oldDelegate.foreground != foreground ||
      oldDelegate.room != room ||
      (foreground &&
          (oldDelegate.frame != frame ||
              oldDelegate.maru != maru ||
              oldDelegate.lady != lady));
}

/// One continuous room under game and controls; no rectangular scene behind the cabinet.
class LuckyRoomPainter extends CustomPainter {
  const LuckyRoomPainter();
  @override
  void paint(Canvas canvas, Size size) =>
      const LuckyCabinetPainter(portrait: true)._room(canvas, size);
  @override
  bool shouldRepaint(covariant LuckyRoomPainter oldDelegate) => false;
}
