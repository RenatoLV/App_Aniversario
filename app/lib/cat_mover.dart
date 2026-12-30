import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

/// How a released cat falls. [at] is measured from its place on the floor:
/// `dy` is negative in the air and zero with its paws down.
class CatFall {
  static const gravity = 2600.0;
  static const _step = 1 / 240;

  /// Slower than this, the floor no longer sends it back up.
  static const _rest = 130.0;
  Offset at = Offset.zero;
  Offset speed = Offset.zero;

  bool get still => at.dy >= 0 && speed == Offset.zero;

  void release(Offset velocity) => speed = Offset(
    velocity.dx.clamp(-1500.0, 1500.0),
    velocity.dy.clamp(-1400.0, 1400.0),
  );

  /// Advances [seconds] and returns the hardest landing on the way, or zero.
  double advance(
    double seconds, {
    required double left,
    required double right,
    required double up,
  }) {
    var impact = 0.0;
    for (var rest = seconds; rest > 1e-9 && !still; rest -= _step) {
      final dt = math.min(rest, _step);
      var vx = speed.dx, vy = speed.dy;
      final grounded = at.dy >= 0 && vy >= 0;
      if (grounded) {
        // Paws brake on the floor; in the air it keeps its push.
        vx *= math.exp(-7 * dt);
        if (vx.abs() < 12) vx = 0;
      } else {
        vy += gravity * dt;
      }
      var x = at.dx + vx * dt, y = grounded ? 0.0 : at.dy + vy * dt;
      if (x < -left || x > right) {
        x = x.clamp(-left, math.max(-left, right));
        vx *= -.35;
      }
      if (y < -up) {
        y = -up;
        vy = 0;
      }
      if (!grounded && y >= 0) {
        y = 0;
        impact = math.max(impact, vy);
        vy = vy < _rest * 2.5 ? 0 : -vy * .3;
        vx *= .7;
      }
      at = Offset(x, y);
      speed = Offset(vx, vy);
    }
    return impact;
  }
}

/// Lets a cat be picked up with a long press and dropped: it falls with the
/// push of the finger, bounces a little and stays on its feet.
///
/// It must be the outermost widget of its place: a parent that checks its own
/// bounds would not let the cat be picked up where it landed.
class CatMover extends StatefulWidget {
  const CatMover({
    super.key,
    required this.left,
    required this.right,
    required this.up,
    required this.builder,
    this.enabled = true,
    this.extra = Offset.zero,
    this.position,
    this.onBusy,
    this.shadow,
  });

  /// Room it has from its place to each side and upwards.
  final double left, right, up;
  final bool enabled;

  /// Another movement on top of this one, such as a hop.
  final Offset extra;

  /// Tells where the cat is, for whoever draws its shadow.
  final ValueNotifier<Offset>? position;

  /// True from the moment it is picked up until it is still on the floor.
  final ValueChanged<bool>? onBusy;

  /// Width of the shadow left on the floor while it is in the air.
  final double? shadow;
  final Widget Function(BuildContext context, bool held, bool airborne) builder;

  @override
  State<CatMover> createState() => _CatMoverState();
}

class _CatMoverState extends State<CatMover>
    with SingleTickerProviderStateMixin {
  final _fall = CatFall();
  late final Ticker _ticker;
  final _frame = ValueNotifier(0);
  Duration _last = Duration.zero;
  Offset _origin = Offset.zero;
  double _heldX = 0, _tilt = 0, _squash = 0;
  bool _held = false, _airborne = false;

  bool get _reduced => MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  void _show() {
    widget.position?.value = _fall.at;
    _frame.value++;
    final airborne = _fall.at.dy < -1;
    if (airborne != _airborne) setState(() => _airborne = airborne);
  }

  void _run() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration now) {
    // After a pause the clock jumps; the cat must not.
    final dt = math.min((now - _last).inMicroseconds / 1e6, 1 / 30);
    _last = now;
    if (dt <= 0) return;
    double sideways;
    if (_held) {
      sideways = (_fall.at.dx - _heldX) / dt;
      _heldX = _fall.at.dx;
    } else {
      sideways = _fall.at.dy < 0 ? _fall.speed.dx : 0;
      final impact = _fall.advance(
        dt,
        left: widget.left,
        right: widget.right,
        up: widget.up,
      );
      if (impact > 0) {
        if (impact > 500 && _squash < .1) HapticFeedback.lightImpact();
        _squash = math.max(_squash, (impact / 1500).clamp(0.0, 1.0));
      }
    }
    // The body hangs behind the hand, and leans while it flies.
    final lean = (sideways / 2600).clamp(-.26, .26) * (_held ? 1 : -1);
    _tilt += (lean - _tilt) * (1 - math.exp(-11 * dt));
    _squash *= math.exp(-9 * dt);
    if (!_held && _fall.still && _tilt.abs() < .004 && _squash < .01) {
      _tilt = _squash = 0;
      _ticker.stop();
      widget.onBusy?.call(false);
    }
    _show();
  }

  void _grab() {
    HapticFeedback.selectionClick();
    _origin = _fall.at;
    _heldX = _fall.at.dx;
    _fall.speed = Offset.zero;
    setState(() => _held = true);
    widget.onBusy?.call(true);
    if (!_reduced) _run();
  }

  void _drag(Offset by) {
    if (!_held) return;
    _fall.at = Offset(
      (_origin.dx + by.dx).clamp(
        -widget.left,
        math.max(-widget.left, widget.right),
      ),
      (_origin.dy + by.dy).clamp(-math.max(0.0, widget.up), 0.0),
    );
    _show();
  }

  void _drop([Offset velocity = Offset.zero]) {
    if (!_held) return;
    setState(() => _held = false);
    if (_reduced) {
      _ticker.stop();
      _fall
        ..at = Offset(_fall.at.dx, 0)
        ..speed = Offset.zero;
      _tilt = _squash = 0;
      widget.onBusy?.call(false);
      _show();
      return;
    }
    _fall.release(velocity);
    _run();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cat = Listener(
      // A long press that is interrupted once accepted does not say so.
      onPointerCancel: (_) => _drop(),
      child: GestureDetector(
        onLongPressStart: widget.enabled ? (_) => _grab() : null,
        onLongPressMoveUpdate: (d) => _drag(d.offsetFromOrigin),
        onLongPressEnd: (d) => _drop(d.velocity.pixelsPerSecond),
        child: AnimatedBuilder(
          animation: _frame,
          // It gives on its paws, and hangs from the scruff.
          builder: (context, child) => Transform.scale(
            alignment: Alignment.bottomCenter,
            scaleX: 1 + _squash * .1,
            scaleY: 1 - _squash * .16,
            child: Transform.rotate(
              angle: _tilt,
              alignment: const Alignment(0, -.5),
              child: child,
            ),
          ),
          child: widget.builder(context, _held, _airborne),
        ),
      ),
    );
    return AnimatedBuilder(
      animation: _frame,
      builder: (context, child) {
        final moved = Transform.translate(
          offset: _fall.at + widget.extra,
          child: child,
        );
        final shadow = widget.shadow;
        if (shadow == null) return moved;
        // Always the same tree: a new one would restart the cat.
        final height = (-_fall.at.dy / math.max(1, widget.up)).clamp(0.0, 1.0);
        return CustomPaint(
          painter: _airborne
              ? _FallShadow(_fall.at.dx, shadow * (1 - height * .45), height)
              : null,
          child: moved,
        );
      },
      child: cat,
    );
  }
}

class _FallShadow extends CustomPainter {
  const _FallShadow(this.x, this.width, this.height);
  final double x, width, height;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawOval(
    Rect.fromCenter(
      center: Offset(size.width / 2 + x, size.height * .95),
      width: width,
      height: width * .095,
    ),
    Paint()
      ..color = const Color(0xff413039).withValues(alpha: .2 - height * .1),
  );

  @override
  bool shouldRepaint(_FallShadow old) =>
      old.x != x || old.width != width || old.height != height;
}
