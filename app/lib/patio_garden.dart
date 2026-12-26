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
class CatnipPot extends StatelessWidget {
  const CatnipPot({super.key, required this.store, required this.onMessage});
  final GameStore store;
  final ValueChanged<String> onMessage;

  Future<void> _water() async {
    if (!store.canWaterCatnip) {
      onMessage('Ya la regaste hoy. Vuelve mañana.');
      return;
    }
    final harvest = await store.waterCatnip();
    GameAudio.instance.play(harvest ? GameSfx.reveal : GameSfx.place);
    onMessage(
      harvest
          ? '¡Cosecha de hierba gatera! +${GameStore.catnipCoins} monedas'
          : 'Hierba gatera: ${store.catnipGrowth} de ${GameStore.catnipDays} riegos',
    );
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
          child: CustomPaint(
            painter: _PotPainter(store.catnipGrowth, store.canWaterCatnip),
          ),
        ),
      ),
    ),
  );
}

class _PotPainter extends CustomPainter {
  const _PotPainter(this.growth, this.thirsty);
  final int growth;
  final bool thirsty;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2, soil = size.height - 24;
    final stem = Paint()
      ..color = const Color(0xff3f8f4f)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final tall = 9.0 + growth * 11;
    for (final lean in [-.35, 0.0, .35]) {
      final tip = Offset(x + lean * tall, soil - tall * (1 - lean.abs() * .5));
      canvas.drawLine(Offset(x, soil), tip, stem);
      for (var i = 1; i <= growth + 1; i++) {
        final at = Offset.lerp(Offset(x, soil), tip, i / (growth + 1))!;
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
      old.growth != growth || old.thirsty != thirsty;
}
