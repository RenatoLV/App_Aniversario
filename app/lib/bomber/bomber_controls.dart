import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'bomber_ai.dart';
import 'bomber_art.dart';
import 'bomber_config.dart';

/// Last choices on this phone. They are not progress, so they do not sync.
class BomberSettings {
  BomberSettings(this.prefs) {
    try {
      final saved = jsonDecode(prefs.getString(key) ?? '{}');
      if (saved is! Map) return;
      cat = BomberCat.values.asNameMap()[saved['cat']] ?? cat;
      level = BomberLevel.values.asNameMap()[saved['level']] ?? level;
      if (saved['map'] case final int map when map >= 0 && map < 4) {
        mapId = map;
      }
      leftHanded = saved['left'] == true;
      arrows = saved['arrows'] == true;
    } on FormatException {
      // Unreadable choices fall back to the defaults.
    }
  }
  static const key = 'bomber.settings';
  final SharedPreferences prefs;
  BomberCat cat = BomberCat.maru;
  BomberLevel level = BomberLevel.normal;
  int mapId = 0;
  bool leftHanded = false, arrows = false;

  Future<void> save() => prefs.setString(
    key,
    jsonEncode({
      'cat': cat.name,
      'level': level.name,
      'map': mapId,
      'left': leftHanded,
      'arrows': arrows,
    }),
  );
}

/// Steering for the whole area it is given. The stick appears under the thumb
/// and follows it if it drifts away; the arrows stay in place.
class BomberJoystick extends StatefulWidget {
  const BomberJoystick({
    super.key,
    required this.onChanged,
    required this.color,
    this.arrows = false,
  });
  final ValueChanged<Offset> onChanged;
  final Color color;
  final bool arrows;

  /// Side of each fixed arrow in an area of this size.
  static double arrowSize(Size size) {
    final radius = math.min(84.0, size.shortestSide / 2 - 1);
    return math.min(radius, math.max(48, radius * .667));
  }

  @override
  State<BomberJoystick> createState() => _BomberJoystickState();
}

class _BomberJoystickState extends State<BomberJoystick>
    with WidgetsBindingObserver {
  static const _reach = 44.0;
  int? _pointer;
  Offset? _origin;
  Offset _knob = Offset.zero, _sent = Offset.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _pointer != null) _end(_pointer!);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _send(Offset direction) {
    if (direction == _sent) return;
    _sent = direction;
    widget.onChanged(direction);
  }

  void _update(Offset at, Offset centre) {
    var delta = at - (_origin ?? centre);
    if (!widget.arrows && delta.distance > _reach) {
      _origin = at - delta / delta.distance * _reach;
      delta = at - _origin!;
    }
    setState(() => _knob = delta);
    if (delta.distance < 9) return _send(Offset.zero);
    final x = delta.dx.abs(), y = delta.dy.abs();
    // A clear diagonal keeps both axes: the kitten takes whichever is open,
    // so a corner can be asked for before reaching it.
    if (!widget.arrows && math.min(x, y) > math.max(x, y) * .55) {
      return _send(Offset(delta.dx.sign, delta.dy.sign));
    }
    // Stay on the current axis until the thumb clearly leaves it.
    final keepX = _sent.dx != 0 && x * 1.25 > y,
        keepY = _sent.dy != 0 && y * 1.25 > x;
    final horizontal = keepX || !keepY && x > y;
    _send(horizontal ? Offset(delta.dx.sign, 0) : Offset(0, delta.dy.sign));
  }

  void _end(int id) {
    if (_pointer != id) return;
    _pointer = null;
    setState(() {
      _origin = null;
      _knob = Offset.zero;
    });
    _send(Offset.zero);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.arrows
        ? 'Flechas de movimiento'
        : 'Control de movimiento. Desliza el pulgar hacia donde quieras ir.',
    child: LayoutBuilder(
      builder: (context, box) {
        final size = Size(
              box.hasBoundedWidth ? box.maxWidth : 160,
              box.hasBoundedHeight ? box.maxHeight : 160,
            ),
            centre = size.center(Offset.zero);
        return Listener(
          key: const ValueKey('bomber-joystick'),
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            if (_pointer != null) return;
            _pointer = e.pointer;
            _sent = Offset.zero;
            _origin = widget.arrows ? null : e.localPosition;
            _update(e.localPosition, centre);
          },
          onPointerMove: (e) {
            if (e.pointer == _pointer) _update(e.localPosition, centre);
          },
          onPointerUp: (e) => _end(e.pointer),
          onPointerCancel: (e) => _end(e.pointer),
          child: CustomPaint(
            size: size,
            painter: _StickPainter(
              centre: _origin ?? centre,
              knob: _knob,
              direction: _pointer == null ? Offset.zero : _sent,
              color: widget.color,
              arrows: widget.arrows,
              held: _pointer != null,
            ),
          ),
        );
      },
    ),
  );
}

class _StickPainter extends CustomPainter {
  const _StickPainter({
    required this.centre,
    required this.knob,
    required this.direction,
    required this.color,
    required this.arrows,
    required this.held,
  });
  final Offset centre, knob, direction;
  final Color color;
  final bool arrows, held;

  @override
  void paint(Canvas c, Size size) {
    final radius = arrows
        ? math.min(84.0, size.shortestSide / 2 - 1)
        : math.min(66.0, size.shortestSide / 2 - 4);
    if (radius <= 0) return;
    // Three equal squares per side: 48 or more in the space of a phone.
    final square = BomberJoystick.arrowSize(size) / 2;
    for (final d in const [
      Offset(1, 0),
      Offset(-1, 0),
      Offset(0, 1),
      Offset(0, -1),
    ]) {
      final on =
              d.dx != 0 && d.dx == direction.dx ||
              d.dy != 0 && d.dy == direction.dy,
          at = centre + d * (arrows ? radius - square : radius * .74),
          half = arrows ? square : radius * .15;
      if (arrows) {
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCircle(center: at, radius: half),
            const Radius.circular(12),
          ),
          Paint()..color = on ? color : Colors.white.withValues(alpha: .16),
        );
      }
      final tip = arrows ? half * .5 : half, side = Offset(d.dy, d.dx);
      c.drawPath(
        Path()
          ..moveTo(at.dx + d.dx * tip, at.dy + d.dy * tip)
          ..lineTo(
            at.dx - d.dx * tip * .6 + side.dx * tip,
            at.dy - d.dy * tip * .6 + side.dy * tip,
          )
          ..lineTo(
            at.dx - d.dx * tip * .6 - side.dx * tip,
            at.dy - d.dy * tip * .6 - side.dy * tip,
          )
          ..close(),
        Paint()
          ..color = on
              ? (arrows ? const Color(0xff2a2430) : color)
              : Colors.white.withValues(alpha: .6),
      );
    }
    if (arrows) return;
    c.drawCircle(
      centre,
      radius,
      Paint()..color = Colors.white.withValues(alpha: held ? .12 : .07),
    );
    c.drawCircle(
      centre,
      radius,
      Paint()
        ..color = Colors.white.withValues(alpha: held ? .5 : .28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final at = centre + (knob.distance > 30 ? knob / knob.distance * 30 : knob);
    c.drawCircle(at + const Offset(0, 3), 27, Paint()..color = Colors.black38);
    c.drawCircle(at, 27, Paint()..color = color);
    paintPaw(c, at, 14, const Color(0xff2a2430));
  }

  @override
  bool shouldRepaint(_StickPainter old) =>
      centre != old.centre ||
      knob != old.knob ||
      direction != old.direction ||
      color != old.color ||
      arrows != old.arrows ||
      held != old.held;
}

class BomberBombButton extends StatefulWidget {
  const BomberBombButton({
    super.key,
    required this.ready,
    required this.color,
    required this.onPressed,
    this.size = 104,
  });

  /// Bombs that can be placed right now.
  final int ready;
  final Color color;
  final VoidCallback onPressed;
  final double size;
  @override
  State<BomberBombButton> createState() => _BomberBombButtonState();
}

class _BomberBombButtonState extends State<BomberBombButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.ready > 0, size = widget.size;
    return Semantics(
      button: true,
      enabled: on,
      label: 'Colocar bomba',
      value: on ? 'Quedan ${widget.ready}' : 'Espera a que explote la tuya',
      onTap: widget.onPressed,
      child: Listener(
        key: const ValueKey('bomber-bomb'),
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) {
          setState(() => _down = true);
          widget.onPressed();
        },
        onPointerUp: (_) => setState(() => _down = false),
        onPointerCancel: (_) => setState(() => _down = false),
        child: AnimatedScale(
          scale: _down ? .9 : 1,
          duration: const Duration(milliseconds: 70),
          child: ExcludeSemantics(
            child: SizedBox.square(
              dimension: size,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: on ? widget.color : const Color(0xff68707f),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: on ? .85 : .3),
                          width: 4,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black38,
                            offset: Offset(0, 5),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Center(
                    child: Opacity(
                      opacity: on ? 1 : .45,
                      child: SizedBox.square(
                        dimension: size * .64,
                        child: CustomPaint(
                          painter: BomberBombSymbol(collar: widget.color),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: size * .33,
                      height: size * .33,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xff2a2430),
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: Text(
                        '${widget.ready}',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: size * .17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
