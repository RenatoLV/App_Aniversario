part of 'sweet_screen.dart';

enum _SweetPower { hammer, switchTiles, extraMoves }

Duration _sweetPhaseDuration(SweetFrame frame) => Duration(
  milliseconds: switch (frame.phase) {
    SweetPhase.swap => 170,
    SweetPhase.input when frame.affected.isNotEmpty => 180,
    SweetPhase.clear => switch (frame.effect) {
      SweetEffect.match => 235,
      SweetEffect.striped => 270,
      SweetEffect.wrapped => 300,
      SweetEffect.bomb || SweetEffect.fusion => 330,
    },
    SweetPhase.enchant => 300,
    SweetPhase.gravity when frame.tileSources.isNotEmpty => 180,
    SweetPhase.spawn when frame.affected.isNotEmpty => 150,
    SweetPhase.shuffle => 240,
    SweetPhase.victory => 440,
    _ => 0,
  },
);

bool _hasSweetEffect(SweetPhase phase) => switch (phase) {
  SweetPhase.clear ||
  SweetPhase.enchant ||
  SweetPhase.shuffle ||
  SweetPhase.victory => true,
  _ => false,
};

// The grid has 5 px of padding and eight 2 px gaps per axis.
double _sweetStep(Size size) => (size.width - 8) / 9;

Offset _sweetCenter(int index, double step) =>
    Offset(4 + (index % 9 + .5) * step, 4 + (index ~/ 9 + .5) * step);

Offset _polar(double angle, double radius) =>
    Offset(math.cos(angle), math.sin(angle)) * radius;

void _drawSweetStar(Canvas canvas, Offset center, double radius, Paint ink) {
  final r = radius * .28;
  canvas.drawPath(
    Path()
      ..moveTo(center.dx, center.dy - radius)
      ..lineTo(center.dx + r, center.dy - r)
      ..lineTo(center.dx + radius, center.dy)
      ..lineTo(center.dx + r, center.dy + r)
      ..lineTo(center.dx, center.dy + radius)
      ..lineTo(center.dx - r, center.dy + r)
      ..lineTo(center.dx - radius, center.dy)
      ..lineTo(center.dx - r, center.dy - r)
      ..close(),
    ink,
  );
}

class _SweetBoardMotion extends CustomPainter {
  _SweetBoardMotion({
    required this.frame,
    required this.moving,
    required this.progress,
    required this.variant,
    required this.mascots,
  }) : super(repaint: progress);

  final SweetFrame frame;
  final Map<int, Offset> moving;
  final Animation<double> progress;
  final int variant;
  final List<CatPainter> mascots;

  @override
  void paint(Canvas canvas, Size size) {
    final step = _sweetStep(size);
    if (step <= 2) return;
    final t = progress.value;
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(20)),
    );
    _paintMoving(canvas, step, t);
    if (t > 0 && t < 1) {
      switch (frame.phase) {
        case SweetPhase.clear || SweetPhase.enchant:
          if (mascots.isNotEmpty) _paintMascots(canvas, size, t);
          _paintMatch(canvas, size, step, t);
        case SweetPhase.shuffle:
          _paintShuffle(canvas, size, t);
        case SweetPhase.victory:
          _paintVictory(canvas, size, t);
        default:
          break;
      }
    }
    canvas.restore();
  }

  void _paintMascots(Canvas canvas, Size size, double t) {
    final scale = math.sin(t * math.pi);
    final extent = math.min(58.0, size.width * .18) * scale;
    if (extent < 1) return;
    final crossed =
        frame.effect == SweetEffect.wrapped ||
        frame.effect == SweetEffect.fusion;
    for (var i = 0; i < mascots.length; i++) {
      final side = i == 0 ? -1.0 : 1.0;
      final drift = (crossed ? math.sin(t * math.pi) : t) * size.width * .35;
      final x = side < 0 ? drift : size.width - drift;
      final y = size.height * (i == variant % 2 ? .25 : .78) - scale * 10;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(side * math.sin(t * math.pi * 2) * .28);
      canvas.translate(-extent / 2, -extent / 2);
      mascots[i].paint(canvas, Size.square(extent));
      canvas.restore();
    }
  }

  void _paintMoving(Canvas canvas, double step, double t) {
    final travel = switch (frame.phase) {
      SweetPhase.gravity => Curves.easeInCubic.transform(t),
      SweetPhase.spawn => Curves.easeOutBack.transform(t),
      _ => Curves.easeInOutCubic.transform(t),
    };
    final extent = step - 2;
    final tail = math.sin(t * math.pi);
    if (tail > 0 && frame.phase != SweetPhase.spawn) {
      final ink = Paint();
      for (final MapEntry(key: i, value: origin) in moving.entries.take(10)) {
        final at = _sweetCenter(i, step) + origin * (step * (1 - travel));
        final direction = origin / origin.distance;
        final color = _sweetColors[(frame.cells[i].color + 6) % 6];
        for (var n = 1; n <= 2; n++) {
          final echo = at + direction * (step * .35 * n * tail);
          ink.color = color.withValues(alpha: (3 - n) * tail * .16);
          if ((i + variant).isEven) {
            canvas.drawCircle(echo, step * (.12 - n * .028), ink);
          } else {
            _drawSweetStar(canvas, echo, step * (.13 - n * .025), ink);
          }
        }
      }
    }
    for (final MapEntry(key: i, value: origin) in moving.entries) {
      final at = _sweetCenter(i, step) + origin * (step * (1 - travel));
      final scale = frame.phase == SweetPhase.spawn ? .72 + .28 * travel : 1.0;
      canvas.save();
      canvas.translate(at.dx - extent * scale / 2, at.dy - extent * scale / 2);
      canvas.scale(scale);
      _SweetPainter(frame.cells[i]).paint(canvas, Size.square(extent));
      canvas.restore();
    }
  }

  void _paintMatch(Canvas canvas, Size size, double step, double t) {
    final alpha = math.sin(t * math.pi);
    final spread = Curves.easeOutCubic.transform(t);
    final ink = Paint()..strokeCap = StrokeCap.round;
    final forming = frame.phase == SweetPhase.enchant;
    final rows = <int>{};
    final columns = <int>{};
    for (final row in frame.beamRows) {
      rows.add(row);
      final y = _sweetCenter(row * 9, step).dy;
      _beam(canvas, Offset(4, y), Offset(size.width - 4, y), ink, alpha);
    }
    for (final column in frame.beamColumns) {
      columns.add(column);
      final x = _sweetCenter(column, step).dx;
      _beam(canvas, Offset(x, 4), Offset(x, size.height - 4), ink, alpha);
    }
    for (final i in frame.affected) {
      if (frame.cells[i].hole) continue;
      final special = frame.cells[i].special;
      final at = _sweetCenter(i, step);
      if (!forming && special == SweetSpecial.row && rows.add(i ~/ 9)) {
        _beam(
          canvas,
          Offset(4, at.dy),
          Offset(size.width - 4, at.dy),
          ink,
          alpha,
        );
      }
      if (!forming && special == SweetSpecial.column && columns.add(i % 9)) {
        _beam(
          canvas,
          Offset(at.dx, 4),
          Offset(at.dx, size.height - 4),
          ink,
          alpha,
        );
      }
    }
    var count = 0;
    for (final i in frame.affected) {
      if (frame.cells[i].hole) continue;
      if (count++ >= 24) break;
      final at = _sweetCenter(i, step);
      final palette = frame.cells[i].color;
      for (var n = 0; n < 3; n++) {
        final style = (variant + i + n) % 3;
        final angle = i * 1.7 + n * math.pi * 2 / 3 + variant * .47;
        final radius = step * (.24 + (forming ? 1 - spread : spread) * .65);
        final point = at + _polar(angle, radius);
        ink.color = _sweetColors[(palette + 6 + n) % 6].withValues(
          alpha: alpha,
        );
        final dot = step * .13 * (1 - t * .5);
        switch (style) {
          case 0:
            _drawSweetStar(canvas, point, dot * 1.35, ink);
          case 1:
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromCenter(center: point, width: dot * 2.4, height: dot),
                Radius.circular(dot / 2),
              ),
              ink,
            );
          case 2:
            _paintPaw(canvas, point, dot / 5, ink.color);
        }
      }
    }
    final highlights = forming ? frame.affected : frame.celebrations;
    for (final index in highlights.take(3)) {
      final at = _sweetCenter(index, step);
      final radius = step * (.35 + spread * 1.35);
      ink
        ..color = const Color(0xffffeeaa).withValues(alpha: alpha)
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke;
      switch (frame.effect) {
        case SweetEffect.match:
          canvas.drawCircle(at, radius * .65, ink);
        case SweetEffect.striped:
          final d = radius * .55;
          canvas.drawLine(at.translate(-d, 0), at.translate(d, 0), ink);
          canvas.drawLine(at.translate(0, -d), at.translate(0, d), ink);
        case SweetEffect.wrapped:
          for (final scale in [1.0, .72]) {
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromCircle(center: at, radius: radius * scale),
                Radius.circular(radius * .28),
              ),
              ink,
            );
          }
        case SweetEffect.bomb || SweetEffect.fusion:
          for (var n = 0; n < 6; n++) {
            ink.color = _sweetColors[n].withValues(alpha: alpha);
            canvas.drawArc(
              Rect.fromCircle(center: at, radius: radius),
              n * math.pi / 3 + t * (variant.isEven ? 2 : -2),
              frame.effect == SweetEffect.fusion ? .9 : .55,
              false,
              ink,
            );
          }
          if (frame.effect == SweetEffect.fusion) {
            canvas.drawCircle(at, radius * .63, ink);
          }
      }
      ink.style = PaintingStyle.fill;
    }
    if (!forming && t > .34) {
      final release = ((t - .34) / .66).clamp(0.0, 1.0);
      final jellyInk = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25
        ..color = const Color(
          0xfff8bde9,
        ).withValues(alpha: math.sin(release * math.pi) * .66);
      for (final i
          in frame.affected.where((i) => frame.cells[i].jelly > 0).take(10)) {
        final at = _sweetCenter(i, step);
        canvas.drawOval(
          Rect.fromCenter(
            center: at.translate(0, step * .12),
            width: step * (.42 + .66 * release),
            height: step * (.19 + .31 * release),
          ),
          jellyInk,
        );
      }
    }
  }

  void _beam(Canvas canvas, Offset a, Offset b, Paint ink, double alpha) {
    ink
      ..strokeWidth = 6
      ..color = const Color(0xffffdd83).withValues(alpha: alpha * .48);
    canvas.drawLine(a, b, ink);
    ink
      ..strokeWidth = 2
      ..color = const Color(0xfffffbdf).withValues(alpha: alpha);
    canvas.drawLine(a, b, ink);
  }

  void _paintShuffle(Canvas canvas, Size size, double t) {
    final radius = size.width * (.1 + .48 * t);
    final ink = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..color = const Color(
        0xffa6fcdf,
      ).withValues(alpha: math.sin(t * math.pi));
    final bounds = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: radius,
    );
    final turn = (variant.isEven ? t : -t) * math.pi * 2;
    canvas.drawArc(bounds, turn, math.pi * .62, false, ink);
    canvas.drawArc(bounds, turn + math.pi, math.pi * .62, false, ink);
  }

  void _paintVictory(Canvas canvas, Size size, double t) {
    final ink = Paint();
    for (var i = 0; i < 24; i++) {
      final age = ((t - (i % 4) * .045) / .86).clamp(0.0, 1.0);
      if (age <= 0 || age >= 1) continue;
      final spread = Curves.easeOutCubic.transform(age);
      final angle = i * 2.399 + variant;
      final point =
          size.center(Offset.zero) +
          _polar(angle, size.width * (.08 + .64 * spread));
      ink.color = _sweetColors[i % 6].withValues(
        alpha: math.sin(age * math.pi),
      );
      if ((i + variant).isEven) {
        _drawSweetStar(canvas, point, 5 + 6 * spread, ink);
      } else {
        _paintPaw(canvas, point, .7 + .45 * spread, ink.color);
      }
    }
  }

  @override
  bool shouldRepaint(_SweetBoardMotion old) =>
      old.frame != frame ||
      old.variant != variant ||
      old.progress != progress ||
      old.mascots != mascots;
}

class _SweetPowerMotion extends CustomPainter {
  _SweetPowerMotion({required this.effect, required this.progress})
    : super(repaint: progress);

  final ({_SweetPower action, int from, int to}) effect;
  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t >= 1 || size.isEmpty) return;
    final step = _sweetStep(size);
    final center = _sweetCenter(effect.to, step);
    final origin = _sweetCenter(effect.from, step);
    final motion = Curves.easeOutCubic.transform(t);
    final ink = Paint();
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(20)),
    );
    switch (effect.action) {
      case _SweetPower.hammer:
        final impact = Curves.easeOut.transform(
          ((t - .28) / .72).clamp(0.0, 1.0),
        );
        final paw =
            center + Offset(-step * (1 - motion), -step * 1.7 * (1 - motion));
        _paintPaw(
          canvas,
          paw,
          1.5 - t * .45,
          const Color(0xffffe4a3).withValues(alpha: 1 - t),
        );
        if (impact > 0) {
          ink
            ..color = const Color(0xffffab67).withValues(alpha: 1 - impact)
            ..strokeWidth = 3
            ..style = PaintingStyle.stroke;
          canvas.drawCircle(center, step * (.2 + impact * 1.4), ink);
          ink.style = PaintingStyle.fill;
          for (var i = 0; i < 6; i++) {
            _drawSweetStar(
              canvas,
              center + _polar(i * math.pi / 3, step * impact * 1.55),
              4,
              ink,
            );
          }
        }
      case _SweetPower.switchTiles:
        final across = center - origin;
        final edge =
            Offset(-across.dy, across.dx) * (.78 * math.sin(t * math.pi));
        final forward = Offset.lerp(origin, center, motion)! + edge;
        final backward = Offset.lerp(center, origin, motion)! - edge;
        _paintPaw(
          canvas,
          forward,
          1.15,
          const Color(0xffbdfbea).withValues(alpha: 1 - t),
        );
        _paintPaw(
          canvas,
          backward,
          1.15,
          const Color(0xffe7c8ff).withValues(alpha: 1 - t),
        );
      case _SweetPower.extraMoves:
        for (var i = 0; i < 5; i++) {
          final fade = math.sin(t * math.pi);
          final point =
              center +
              _polar(-math.pi / 2 + (i - 2) * .46, step * (1 + motion * 3));
          ink.color = _sweetColors[(i + 1) % 6].withValues(alpha: fade);
          _drawSweetStar(canvas, point, step * .25, ink);
        }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SweetPowerMotion old) =>
      old.effect != effect || old.progress != progress;
}

class _SweetComboBadge extends StatelessWidget {
  const _SweetComboBadge({required this.chain, required this.progress});

  final int chain;
  final Animation<double> progress;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: progress,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xff4e305f),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xffffe8a7), width: 2),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            child: Text(
              '${sweetPraise(chain)} ×$chain',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 21,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
      ),
    ),
    builder: (_, child) {
      final t = progress.value;
      final entrance = Curves.easeOutBack.transform((t * 3).clamp(0.0, 1.0));
      return Align(
        alignment: const Alignment(0, -.55),
        child: Transform.translate(
          offset: Offset(0, 6 - t * 14),
          child: Opacity(
            opacity: math.min(t * 7, (1 - t) * 3).clamp(0.0, 1.0),
            child: Transform.scale(scale: .8 + .2 * entrance, child: child),
          ),
        ),
      );
    },
  );
}

/// What Maru and Lady shout at each step of a cascade.
String sweetPraise(int chain) => switch (chain) {
  < 3 => '¡Rico!',
  3 => '¡Wena!',
  4 => '¡Pulento!',
  _ => '¡Bacán!',
};
