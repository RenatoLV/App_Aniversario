import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'cat_character.dart';
import 'game_audio.dart';
import 'store.dart';

/// Where the ball rests, as a fraction of the lawn.
double _spotOf(CatKind? cat) => switch (cat) {
  CatKind.maru => .24,
  CatKind.lady => .70,
  null => .46,
};

/// Passes between both cats. Whoever is asleep does not play.
class PatioBall extends StatefulWidget {
  const PatioBall({
    super.key,
    required this.width,
    required this.awake,
    required this.onPass,
  });
  final double width;
  final bool Function(CatKind cat) awake;

  /// The cat that got it and how many passes in a row.
  final void Function(CatKind cat, int passes) onPass;

  @override
  State<PatioBall> createState() => _PatioBallState();
}

class _PatioBallState extends State<PatioBall>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fly = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
  )..addStatusListener(_landed);
  CatKind? _from, _to;
  int _passes = 0;

  void _throw() {
    if (_fly.isAnimating) return;
    final next = _to == CatKind.maru ? CatKind.lady : CatKind.maru;
    final target = widget.awake(next)
        ? next
        : widget.awake(_other(next))
        ? _other(next)
        : null;
    if (target == null) return;
    GameAudio.instance.play(GameSfx.footballKick);
    setState(() {
      _from = _to;
      _to = target;
    });
    if (MediaQuery.disableAnimationsOf(context)) {
      _fly.value = 1;
    } else {
      _fly.forward(from: 0);
    }
  }

  CatKind _other(CatKind cat) =>
      cat == CatKind.maru ? CatKind.lady : CatKind.maru;

  void _landed(AnimationStatus status) {
    if (status != AnimationStatus.completed || _to == null) return;
    widget.onPass(_to!, ++_passes);
  }

  @override
  void dispose() {
    _fly.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _fly,
    builder: (context, child) {
      final t = _to == null ? 0.0 : _fly.value;
      final from = _spotOf(_from), to = _to == null ? from : _spotOf(_to);
      final x = from + (to - from) * t;
      // A high arc and a small bounce at the end.
      final up = t < .8
          ? math.sin(t / .8 * math.pi) * 96
          : math.sin((t - .8) / .2 * math.pi) * 14;
      return Positioned(
        left: widget.width * x - 24,
        bottom: 2 + up,
        child: Transform.rotate(angle: t * math.pi * 3, child: child),
      );
    },
    child: Semantics(
      button: true,
      label: 'Lanzar la pelotita',
      child: GestureDetector(
        key: const ValueKey('patio-ball'),
        behavior: HitTestBehavior.opaque,
        onTap: _throw,
        child: const SizedBox(
          width: 48,
          height: 48,
          child: CustomPaint(painter: _BallPainter()),
        ),
      ),
    ),
  );
}

class _BallPainter extends CustomPainter {
  const _BallPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    const r = 15.0;
    canvas.drawCircle(c, r, Paint()..color = const Color(0xffe4574c));
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
    canvas.drawRect(
      Rect.fromCenter(center: c, width: 40, height: 9),
      Paint()..color = const Color(0xfffff3d6),
    );
    canvas.restore();
    canvas.drawCircle(
      c - const Offset(5, 6),
      3.5,
      Paint()..color = Colors.white70,
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = const Color(0xff8b2f2b)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_BallPainter old) => false;
}

/// Butterflies by day and fireflies by night. Touching one makes it glide off.
class PatioFlyer extends StatefulWidget {
  const PatioFlyer({
    super.key,
    required this.index,
    required this.size,
    required this.night,
    required this.phase,
    required this.onCaught,
  });
  final int index;
  final Size size;
  final bool night;

  /// Loops from 0 to 1, shared with the breeze.
  final Animation<double> phase;
  final VoidCallback onCaught;

  @override
  State<PatioFlyer> createState() => _PatioFlyerState();
}

class _PatioFlyerState extends State<PatioFlyer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _away = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );

  @override
  void dispose() {
    _away.dispose();
    super.dispose();
  }

  void _touch() {
    if (_away.isAnimating) return;
    widget.onCaught();
    if (!MediaQuery.disableAnimationsOf(context)) _away.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([widget.phase, _away]),
    builder: (context, _) {
      final still = MediaQuery.disableAnimationsOf(context);
      final turn =
          (still ? .2 : widget.phase.value) * math.pi * 2 + widget.index * 2.1;
      final gone = math.sin(_away.value * math.pi);
      final center = Offset(
        widget.size.width * (.2 + widget.index * .3) + math.sin(turn) * 24,
        widget.size.height * (.44 + widget.index % 2 * .07) +
            math.sin(turn * 2) * 12 -
            gone * widget.size.height * .3,
      );
      return Positioned(
        left: center.dx - 24,
        top: center.dy - 24,
        child: Opacity(
          opacity: 1 - gone * .9,
          child: Semantics(
            button: true,
            label: widget.night ? 'Tocar la luciérnaga' : 'Tocar la mariposa',
            child: GestureDetector(
              key: ValueKey('patio-flyer-${widget.index}'),
              behavior: HitTestBehavior.opaque,
              onTap: _touch,
              child: SizedBox(
                width: 48,
                height: 48,
                child: CustomPaint(
                  painter: _FlyerPainter(
                    night: widget.night,
                    color: const [
                      Color(0xffffa94d),
                      Color(0xff8f7bea),
                      Color(0xfff27fa5),
                    ][widget.index % 3],
                    // Whole flaps per loop, so the seam never shows.
                    flap: still ? .8 : math.sin(turn * 14).abs(),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _FlyerPainter extends CustomPainter {
  const _FlyerPainter({
    required this.night,
    required this.color,
    required this.flap,
  });
  final bool night;
  final Color color;
  final double flap;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    if (night) {
      canvas.drawCircle(
        c,
        15,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xfffff29a).withValues(alpha: .35 + .5 * flap),
              const Color(0x00fff29a),
            ],
          ).createShader(Rect.fromCircle(center: c, radius: 15)),
      );
      canvas.drawCircle(c, 3, Paint()..color = const Color(0xfffffbd6));
      return;
    }
    final open = .3 + .7 * flap;
    final wing = Paint()..color = color;
    final edge = Paint()
      ..color = const Color(0xff4b3a5c)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final side in [-1.0, 1.0]) {
      for (final (w, h, dy) in [(12.0, 14.0, -5.0), (9.0, 10.0, 5.0)]) {
        final rect = Rect.fromCenter(
          center: c + Offset(side * (w / 2 + 1) * open, dy),
          width: w * open,
          height: h,
        );
        canvas
          ..drawOval(rect, wing)
          ..drawOval(rect, edge);
      }
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: c, width: 3, height: 17),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xff4b3a5c),
    );
  }

  @override
  bool shouldRepaint(_FlyerPainter old) =>
      old.flap != flap || old.night != night || old.color != color;
}

/// Catnip that grows with one watering a day.
class CatnipPot extends StatefulWidget {
  const CatnipPot({super.key, required this.store, required this.onMessage});
  final GameStore store;
  final ValueChanged<String> onMessage;

  @override
  State<CatnipPot> createState() => _CatnipPotState();
}

class _CatnipPotState extends State<CatnipPot>
    with SingleTickerProviderStateMixin {
  late final _drink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  bool _bloom = false, _busy = false;
  GameStore get store => widget.store;

  @override
  void dispose() {
    _drink.dispose();
    super.dispose();
  }

  Future<void> _water() async {
    if (_busy) return;
    if (!store.canWaterCatnip) {
      widget.onMessage('Ya la regaste hoy. Vuelve mañana.');
      return;
    }
    _busy = true;
    try {
      final harvest = await store.waterCatnip();
      GameAudio.instance.play(harvest ? GameSfx.reveal : GameSfx.place);
      if (!mounted) return;
      _bloom = harvest;
      if (!MediaQuery.disableAnimationsOf(context)) {
        unawaited(_drink.forward(from: 0));
      }
      widget.onMessage(
        harvest
            ? '¡Cosecha de hierba gatera! +${GameStore.catnipCoins} monedas'
            : 'Hierba gatera: ${store.catnipGrowth} de ${GameStore.catnipDays} riegos',
      );
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) => Semantics(
      button: true,
      label: store.canWaterCatnip
          ? 'Regar la hierba gatera, ${store.catnipGrowth} de ${GameStore.catnipDays}'
          : 'Hierba gatera regada hoy',
      child: GestureDetector(
        key: const ValueKey('patio-catnip'),
        behavior: HitTestBehavior.opaque,
        onTap: _water,
        child: SizedBox(
          width: 56,
          height: 64,
          child: AnimatedBuilder(
            animation: _drink,
            builder: (context, _) => CustomPaint(
              painter: _PotPainter(
                store.catnipGrowth,
                store.canWaterCatnip,
                drink: _drink.isAnimating ? _drink.value : 1,
                bloom: _bloom,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _PotPainter extends CustomPainter {
  const _PotPainter(
    this.growth,
    this.thirsty, {
    this.drink = 1,
    this.bloom = false,
  });

  /// From the first drop to the grown stem, 0 to 1.
  final double drink;

  /// The harvest: it flowers and the coins go up.
  final bool bloom;
  final int growth;
  final bool thirsty;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2, soil = size.height - 24;
    final stem = Paint()
      ..color = const Color(0xff3f8f4f)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final sprout = Curves.elasticOut.transform(
      ((drink - .35) / .65).clamp(0.0, 1.0),
    );
    final watering = drink < 1;
    final height = bloom && watering ? GameStore.catnipDays : growth;
    final tall = 9.0 + height * 11 - (watering ? 11 * (1 - sprout) : 0);
    for (final lean in [-.35, 0.0, .35]) {
      final tip = Offset(x + lean * tall, soil - tall * (1 - lean.abs() * .5));
      canvas.drawLine(Offset(x, soil), tip, stem);
      for (var i = 1; i <= height + 1; i++) {
        final at = Offset.lerp(Offset(x, soil), tip, i / (height + 1))!;
        for (final side in [-1.0, 1.0]) {
          canvas.drawOval(
            Rect.fromCenter(
              center: at + Offset(side * 4, -1),
              width: 8,
              height: 5,
            ),
            Paint()..color = const Color(0xff67b96b),
          );
        }
      }
    }
    final pot = Path()
      ..moveTo(x - 17, soil)
      ..lineTo(x + 17, soil)
      ..lineTo(x + 12, size.height - 2)
      ..lineTo(x - 12, size.height - 2)
      ..close();
    canvas
      ..drawPath(pot, Paint()..color = const Color(0xffc8714a))
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(x - 20, soil - 3, x + 20, soil + 5),
          const Radius.circular(3),
        ),
        Paint()..color = const Color(0xffdd8a60),
      );
    if (watering) {
      final water = Paint()
        ..color = const Color(0xff58b4ec)
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 7; i++) {
        final t = (drink / .45 - i * .09).clamp(0.0, 1.0);
        if (t == 0 || t == 1) continue;
        final at = Offset(x - 13 + i * 13 % 27, soil * t);
        canvas.drawLine(at, at + const Offset(0, 5), water);
      }
      if (bloom && drink > .35) {
        final open = Curves.easeOutBack.transform(
          ((drink - .35) / .3).clamp(0.0, 1.0),
        );
        for (final (dx, dy) in [(-13.0, 26.0), (0.0, 38.0), (13.0, 26.0)]) {
          for (var i = 0; i < 5; i++) {
            canvas.drawCircle(
              Offset(x + dx, soil - dy) +
                  Offset.fromDirection(i * math.pi * 2 / 5, 4.2 * open),
              3 * open,
              Paint()..color = const Color(0xffb58cf0),
            );
          }
          canvas.drawCircle(
            Offset(x + dx, soil - dy),
            2.4 * open,
            Paint()..color = const Color(0xffffe08a),
          );
        }
        final rise = ((drink - .45) / .55).clamp(0.0, 1.0);
        final label = TextPainter(
          text: TextSpan(
            text: '+${GameStore.catnipCoins}',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: const Color(
                0xfffff0a8,
              ).withValues(alpha: math.sin(rise * math.pi)),
              shadows: const [Shadow(color: Color(0xff5a3a00), blurRadius: 3)],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        label.paint(canvas, Offset(x - label.width / 2, 2 - rise * 26));
        label.dispose();
      }
    }
    if (!thirsty) return;
    // A drop says that today's watering is still pending.
    const drop = Offset(47, 13);
    canvas.drawPath(
      Path()
        ..moveTo(drop.dx, drop.dy - 10)
        ..quadraticBezierTo(drop.dx + 9, drop.dy + 2, drop.dx, drop.dy + 6)
        ..quadraticBezierTo(drop.dx - 9, drop.dy + 2, drop.dx, drop.dy - 10),
      Paint()..color = const Color(0xff3a9bdc),
    );
  }

  @override
  bool shouldRepaint(_PotPainter old) =>
      old.growth != growth ||
      old.thirsty != thirsty ||
      old.drink != drink ||
      old.bloom != bloom;
}

/// Held over a cat while it rains; it sways with the breeze.
class RainUmbrella extends StatelessWidget {
  const RainUmbrella({
    super.key,
    required this.color,
    required this.size,
    required this.phase,
  });
  final Color color;
  final double size;
  final Animation<double> phase;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: AnimatedBuilder(
        animation: phase,
        builder: (context, child) => Transform.rotate(
          angle: math.sin(phase.value * math.pi * 8) * .05,
          child: child,
        ),
        child: CustomPaint(
          size: Size(size, size * .5),
          painter: _UmbrellaPainter(color),
        ),
      ),
    ),
  );
}

class _UmbrellaPainter extends CustomPainter {
  const _UmbrellaPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height * .78;
    final edge = Paint()
      ..color = const Color(0xff4b3a5c)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w / 2, h * .2), Offset(w / 2, size.height), edge);
    final top = Path()
      ..moveTo(0, h)
      ..quadraticBezierTo(w * .04, 0, w / 2, 0)
      ..quadraticBezierTo(w * .96, 0, w, h);
    for (var i = 3; i >= 0; i--) {
      top.quadraticBezierTo(w * (i + .5) / 4, h * .8, w * i / 4, h);
    }
    top.close();
    canvas
      ..drawPath(top, Paint()..color = color)
      ..drawPath(top, edge);
    for (final side in [-1.0, 1.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(w / 2, 0)
          ..quadraticBezierTo(
            w / 2 + side * w * .2,
            h * .3,
            w / 2 + side * w * .25,
            h,
          ),
        edge,
      );
    }
  }

  @override
  bool shouldRepaint(_UmbrellaPainter old) => old.color != color;
}
