import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'paw_art.dart';
import 'card_media.dart';
import 'christmas_decor.dart';
import 'christmas_season.dart';
import 'house_day_cycle.dart';
import 'house_decor.dart';
import 'house_items.dart';
import 'house_items_art.dart';

// The rooms and the option thumbnails share these drawings, so what you pick is
// exactly what appears in the scene.

const _warm = Color(0xffc9a58a);

Paint _ink(Color color, [double? width]) => Paint()
  ..color = color
  ..style = width == null ? PaintingStyle.fill : PaintingStyle.stroke
  ..strokeWidth = width ?? 1
  ..strokeCap = StrokeCap.round;

void paintPaw(Canvas c, Offset at, double size, Color color) =>
    paintPawMark(c, at, size * .96, color);

void paintRug(Canvas c, Rect at, String kind, Color? accent) {
  if (kind == 'none') return;
  final base = accent ?? _warm;
  final light = Color.lerp(base, Colors.white, .42)!;
  if (kind == 'heart') {
    c.save();
    c.translate(at.center.dx, at.center.dy);
    c.scale(at.width / 100, at.height / 100);
    for (final (s, color) in [(1.0, base), (.86, light)]) {
      c.drawPath(
        Path()
          ..moveTo(0, 50 * s)
          ..cubicTo(-70 * s, 5 * s, -45 * s, -75 * s, 0, -26 * s)
          ..cubicTo(45 * s, -75 * s, 70 * s, 5 * s, 0, 50 * s),
        _ink(color),
      );
    }
    c.restore();
    return;
  }
  if (kind == 'fish') {
    c.drawPath(
      Path()
        ..moveTo(at.right - at.width * .2, at.center.dy)
        ..lineTo(at.right, at.top)
        ..lineTo(at.right - at.width * .05, at.center.dy)
        ..lineTo(at.right, at.bottom)
        ..close(),
      _ink(base),
    );
    final body = Rect.fromLTRB(
      at.left,
      at.top,
      at.right - at.width * .13,
      at.bottom,
    );
    c.drawOval(body, _ink(light));
    c.drawOval(body.deflate(at.height * .1), _ink(base, 1.6));
    for (var i = 0; i < 3; i++) {
      c.drawArc(
        Rect.fromCenter(
          center: Offset(at.left + at.width * (.36 + i * .14), at.center.dy),
          width: at.width * .1,
          height: at.height * .56,
        ),
        -math.pi / 2,
        math.pi,
        false,
        _ink(base, 2),
      );
    }
    c.drawCircle(
      Offset(at.left + at.width * .13, at.center.dy - at.height * .1),
      at.height * .07,
      _ink(const Color(0xff4a3a35)),
    );
    return;
  }
  if (kind == 'flower') {
    for (var i = 0; i < 8; i++) {
      final angle = i * math.pi / 4;
      c.drawOval(
        Rect.fromCenter(
          center:
              at.center +
              Offset(
                math.cos(angle) * at.width * .33,
                math.sin(angle) * at.height * .31,
              ),
          width: at.width * .34,
          height: at.height * .4,
        ),
        _ink(i.isEven ? base : light),
      );
    }
    c.drawOval(
      Rect.fromCenter(
        center: at.center,
        width: at.width * .4,
        height: at.height * .5,
      ),
      _ink(const Color(0xffffe1a0)),
    );
    return;
  }
  if (kind == 'rainbow') {
    const colors = [
      Color(0xffe58b87),
      Color(0xfff3c676),
      Color(0xff9cc79a),
      Color(0xff8fbdd8),
      Color(0xffb4a5d8),
    ];
    for (final (i, color) in colors.indexed) {
      final s = 1 - i * .19;
      c.drawOval(
        Rect.fromCenter(
          center: at.center,
          width: at.width * s,
          height: at.height * s,
        ),
        _ink(color),
      );
    }
    return;
  }
  c.drawOval(at, _ink(light));
  if (kind == 'stripes') {
    c.save();
    c.clipPath(Path()..addOval(at));
    for (var i = 0; i < 9; i += 2) {
      c.drawRect(
        Rect.fromLTWH(
          at.left + at.width * i / 9,
          at.top,
          at.width / 9,
          at.height,
        ),
        _ink(base.withValues(alpha: .7)),
      );
    }
    c.restore();
  }
  if (kind == 'stars') {
    for (final x in [.2, .4, .6, .8]) {
      _star(
        c,
        Offset(at.left + at.width * x, at.center.dy),
        at.height * .2,
        const Color(0xfffff0b8),
      );
    }
  }
  c.drawOval(
    at.deflate(at.height * .13),
    _ink(base.withValues(alpha: .6), 1.6),
  );
  if (kind == 'paw') {
    for (final x in [.24, .5, .76]) {
      paintPaw(
        c,
        Offset(at.left + at.width * x, at.center.dy),
        at.height * .42,
        base.withValues(alpha: .75),
      );
    }
  }
}

void paintSeat(Canvas c, Rect at, String kind, Color? accent) {
  if (kind == 'none') return;
  final base = accent ?? const Color(0xffd79a9f);
  final soft = Color.lerp(base, Colors.white, .5)!;
  final h = at.height;
  c.drawOval(
    Rect.fromLTWH(at.left, at.bottom - h * .2, at.width, h * .28),
    _ink(const Color(0x22382420)),
  );
  if (kind == 'box') {
    final side = Rect.fromLTWH(
      at.left + at.width * .05,
      at.top + h * .34,
      at.width * .9,
      h * .66,
    );
    c.drawRect(
      Rect.fromLTRB(side.left, at.top + h * .1, side.right, side.top + 1),
      _ink(const Color(0xff9a7049)),
    );
    c.drawRect(side, _ink(const Color(0xffcf9f6c)));
    c.drawRect(
      Rect.fromCenter(center: side.center, width: h * .2, height: side.height),
      _ink(const Color(0x55fff0d0)),
    );
    paintPaw(
      c,
      Offset(side.left + side.width * .2, side.center.dy),
      h * .42,
      const Color(0x997d5636),
    );
    return;
  }
  if (kind == 'heart') {
    for (final (s, color) in [(1.0, base), (.8, soft)]) {
      c.save();
      c.translate(at.center.dx, at.center.dy);
      c.scale(at.width / 100 * s, h / 100 * s);
      c.drawPath(
        Path()
          ..moveTo(0, 50)
          ..cubicTo(-72, 8, -46, -72, 0, -28)
          ..cubicTo(46, -72, 72, 8, 0, 50),
        _ink(color),
      );
      c.restore();
    }
    return;
  }
  if (kind == 'donut') {
    c.drawOval(
      Rect.fromLTWH(at.left, at.top + h * .1, at.width, h * .9),
      _ink(const Color(0xffd9a56e)),
    );
    c.drawOval(Rect.fromLTWH(at.left, at.top, at.width, h * .84), _ink(base));
    c.drawOval(
      Rect.fromCenter(
        center: Offset(at.center.dx, at.top + h * .38),
        width: at.width * .5,
        height: h * .34,
      ),
      _ink(soft),
    );
    const sprinkles = [
      Color(0xffffd35c),
      Color(0xff8fd8ff),
      Color(0xffffffff),
      Color(0xffa9d8a0),
    ];
    for (var i = 0; i < 12; i++) {
      final angle = i * math.pi / 6 + .2;
      final p = Offset(
        at.center.dx + math.cos(angle) * at.width * .38,
        at.top + h * .42 + math.sin(angle) * h * .31,
      );
      c.drawLine(
        p,
        p + Offset.fromDirection(angle * 2.3, h * .09),
        _ink(sprinkles[i % 4], h * .055),
      );
    }
    return;
  }
  if (kind == 'leaf') {
    final leaf = Path()
      ..moveTo(at.left, at.center.dy + h * .15)
      ..quadraticBezierTo(
        at.left + at.width * .3,
        at.top,
        at.right,
        at.top + h * .3,
      )
      ..quadraticBezierTo(
        at.left + at.width * .75,
        at.bottom + h * .1,
        at.left,
        at.center.dy + h * .15,
      );
    c.drawPath(leaf, _ink(const Color(0xff7fae85)));
    c.drawLine(
      Offset(at.left + at.width * .06, at.center.dy + h * .13),
      Offset(at.right - at.width * .06, at.top + h * .36),
      _ink(const Color(0xff5c8d69), 2.4),
    );
    for (final x in [.3, .5, .7]) {
      final from = Offset(
        at.left + at.width * x,
        at.center.dy + h * (.12 - x * .22),
      );
      c.drawLine(
        from,
        from + Offset(at.width * .09, -h * .2),
        _ink(const Color(0xff5c8d69), 1.6),
      );
      c.drawLine(
        from,
        from + Offset(at.width * .05, h * .24),
        _ink(const Color(0xff5c8d69), 1.6),
      );
    }
    return;
  }
  if (kind == 'royal') {
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(at.left, at.top + h * .1, at.width, h * .8),
        Radius.circular(h * .26),
      ),
      _ink(const Color(0xff8c4a74)),
    );
    c.drawOval(
      Rect.fromLTWH(
        at.left + at.width * .1,
        at.top + h * .16,
        at.width * .8,
        h * .44,
      ),
      _ink(const Color(0xffb0668f)),
    );
    for (final x in [.03, .97]) {
      final p = Offset(at.left + at.width * x, at.bottom - h * .18);
      c.drawCircle(p, h * .11, _ink(const Color(0xffffc95c)));
      c.drawLine(p, p + Offset(0, h * .22), _ink(const Color(0xffe2a53a), 3));
    }
    _star(
      c,
      Offset(at.center.dx, at.bottom - h * .26),
      h * .14,
      const Color(0xffffc95c),
    );
    return;
  }
  if (kind == 'basket') {
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(at.left, at.top + h * .25, at.width, h * .75),
      Radius.circular(h * .36),
    );
    c.drawRRect(body, _ink(const Color(0xffb68c63)));
    c.save();
    c.clipRRect(body);
    for (var y = at.top + h * .42; y < at.bottom; y += h * .15) {
      c.drawLine(
        Offset(at.left, y),
        Offset(at.right, y),
        _ink(const Color(0xffd2ad80), 2),
      );
    }
    c.restore();
    c.drawOval(
      Rect.fromLTWH(at.left + at.width * .05, at.top, at.width * .9, h * .56),
      _ink(soft),
    );
    return;
  }
  if (kind == 'cloud') {
    for (var i = 0; i < 5; i++) {
      c.drawCircle(
        Offset(at.left + at.width * (.14 + i * .18), at.bottom - h * .3),
        h * .3,
        _ink(soft),
      );
    }
  }
  c.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(at.left, at.top + h * .12, at.width, h * .74),
      Radius.circular(h * .37),
    ),
    _ink(soft),
  );
  c.drawOval(
    Rect.fromLTWH(
      at.left + at.width * .08,
      at.top + h * .1,
      at.width * .84,
      h * .46,
    ),
    _ink(base.withValues(alpha: .6)),
  );
  if (kind == 'star') {
    for (var i = 0; i < 4; i++) {
      _star(
        c,
        Offset(at.left + at.width * (.17 + i * .22), at.bottom - h * .27),
        h * .12,
        const Color(0xfffff0b8),
      );
    }
  }
}

void _star(Canvas c, Offset at, double r, Color color) {
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final angle = -math.pi / 2 + i * math.pi / 5;
    final p = at + Offset.fromDirection(angle, i.isEven ? r : r * .48);
    i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
  }
  c.drawPath(path..close(), _ink(color));
}

/// A soft pattern over the wall. The color comes from the wall itself, so it
/// works in every palette and also at night.
void paintWallpaper(
  Canvas c,
  Rect at,
  String kind,
  Color? accent, {
  double night = 0,
}) {
  if (kind == 'plain') return;
  final ink = Color.lerp(
    accent ?? _warm,
    night > .5 ? Colors.white : const Color(0xff7a5a48),
    .12,
  )!.withValues(alpha: .34 - night * .12);
  c.save();
  c.clipRect(at);
  c.translate(at.left, at.top);
  final w = at.width, h = at.height;
  if (kind == 'stripes') {
    for (var x = 0.0; x < w; x += 30) {
      c.drawRect(
        Rect.fromLTWH(x, 0, 14, h),
        _ink(ink.withValues(alpha: ink.a * .6)),
      );
      c.drawLine(Offset(x + 21, 0), Offset(x + 21, h), _ink(ink, 1));
    }
  } else if (kind == 'checks') {
    final band = _ink(ink.withValues(alpha: ink.a * .45));
    for (var x = 0.0; x < w; x += 32) {
      c.drawRect(Rect.fromLTWH(x, 0, 16, h), band);
    }
    for (var y = 0.0; y < h; y += 32) {
      c.drawRect(Rect.fromLTWH(0, y, w, 16), band);
    }
  } else if (kind == 'bricks') {
    for (var (row, y) = (0, 0.0); y < h; row++, y += 17) {
      c.drawLine(Offset(0, y), Offset(w, y), _ink(ink, 1.4));
      for (var x = row.isEven ? 0.0 : 20.0; x < w; x += 40) {
        c.drawLine(Offset(x, y), Offset(x, y + 17), _ink(ink, 1.4));
      }
    }
  } else {
    for (var (row, y) = (0, 16.0); y < h + 12; row++, y += 31) {
      for (var x = row.isEven ? 16.0 : 36.0; x < w + 12; x += 40) {
        final p = Offset(x, y);
        switch (kind) {
          case 'dots':
            c.drawCircle(p, 4, _ink(ink));
          case 'paws':
            paintPaw(c, p, 15, ink);
          case 'stars':
            _star(c, p, row.isEven ? 7 : 4.5, ink);
          case 'hearts':
            c.drawPath(
              Path()
                ..moveTo(x, y + 6)
                ..cubicTo(x - 11, y - 1, x - 6, y - 8, x, y - 2)
                ..cubicTo(x + 6, y - 8, x + 11, y - 1, x, y + 6),
              _ink(ink),
            );
          case 'leaves':
            c.save();
            c.translate(x, y);
            c.rotate((row + x ~/ 40).isEven ? .7 : -.7);
            c.drawPath(
              Path()
                ..moveTo(0, 9)
                ..quadraticBezierTo(-8, 0, 0, -9)
                ..quadraticBezierTo(8, 0, 0, 9),
              _ink(ink),
            );
            c.restore();
          case 'fish':
            c.drawOval(
              Rect.fromCenter(center: p, width: 16, height: 9),
              _ink(ink),
            );
            c.drawPath(
              Path()
                ..moveTo(x + 6, y)
                ..lineTo(x + 13, y - 5)
                ..lineTo(x + 13, y + 5)
                ..close(),
              _ink(ink),
            );
          case 'clouds':
            // One path: overlapping circles would show darker joints.
            c.drawPath(
              Path()
                ..moveTo(x - 13, y + 5)
                ..cubicTo(x - 18, y - 3, x - 9, y - 7, x - 7, y - 3)
                ..cubicTo(x - 5, y - 12, x + 7, y - 11, x + 6, y - 3)
                ..cubicTo(x + 13, y - 7, x + 17, y + 2, x + 12, y + 5)
                ..close(),
              _ink(ink),
            );
        }
      }
    }
  }
  c.restore();
}

/// Another floor over the boards. «wood» leaves the room's own.
void paintHouseFloor(
  Canvas c,
  Rect at,
  String kind,
  Color? accent, {
  double night = 0,
}) {
  if (kind == 'wood') return;
  Color dim(Color color) =>
      Color.lerp(color, const Color(0xff2f2b40), night * .55)!;
  final base = accent ?? _warm;
  c.save();
  c.clipRect(at);
  final h = at.height;
  // Rows get taller toward the viewer: enough to read it as a floor.
  final rows = [0.0, .2, .46, .78, 1.2];
  Offset spot(double u, double v) =>
      Offset(at.center.dx + (u - .5) * at.width * (1 + v * .3), at.top + v * h);
  void tile(double u, double v, double u2, double v2, Color color) {
    final a = spot(u, v), b = spot(u2, v), d = spot(u2, v2), e = spot(u, v2);
    c.drawPath(
      Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..lineTo(d.dx, d.dy)
        ..lineTo(e.dx, e.dy)
        ..close(),
      _ink(color),
    );
  }

  void grid(int columns, Color Function(int x, int y) color, [double gap = 0]) {
    for (var y = 0; y < rows.length - 1; y++) {
      for (var x = 0; x < columns; x++) {
        tile(
          x / columns + gap,
          rows[y] + gap * 2,
          (x + 1) / columns - gap,
          rows[y + 1] - gap * 2,
          color(x, y),
        );
      }
    }
  }

  switch (kind) {
    case 'dark':
      c.drawRect(at, _ink(dim(const Color(0xff8a6148))));
      for (final v in rows) {
        c.drawLine(spot(0, v), spot(1, v), _ink(const Color(0x55402a20), 1.4));
      }
      for (var i = 0; i < 9; i++) {
        final v = rows[i % 4], v2 = rows[i % 4 + 1];
        c.drawLine(
          spot(i / 9 + .04, v),
          spot(i / 9 + .04, v2),
          _ink(const Color(0x55402a20), 1.4),
        );
      }
    case 'checks':
      grid(
        12,
        (x, y) => dim(
          (x + y).isEven
              ? const Color(0xfffdf4e4)
              : Color.lerp(base, const Color(0xff5a4a55), .25)!,
        ),
      );
    case 'tiles':
      c.drawRect(at, _ink(dim(const Color(0xffc9b8a6))));
      grid(
        10,
        (x, y) => dim(
          Color.lerp(
            const Color(0xfffaf3e8),
            base,
            (x * 7 + y * 3) % 5 == 0 ? .4 : .1,
          )!,
        ),
        .004,
      );
    case 'carpet':
      c.drawRect(at, _ink(dim(Color.lerp(base, Colors.white, .25)!)));
      for (var i = 0; i < 150; i++) {
        final p = Offset(
          at.left + (i * 61.8) % at.width,
          at.top + (i * 37.3) % h,
        );
        c.drawLine(
          p,
          p + const Offset(2.4, -2),
          _ink(dim(i.isEven ? base : Colors.white).withValues(alpha: .4), 1.2),
        );
      }
    case 'parquet':
      c.drawRect(at, _ink(dim(const Color(0xffa87b52))));
      for (var y = 0; y < rows.length - 1; y++) {
        for (var x = 0; x < 14; x++) {
          final u = x / 14, v = rows[y], v2 = rows[y + 1];
          final color = dim(
            (x + y).isEven ? const Color(0xffd3a878) : const Color(0xffbd8f61),
          );
          for (var i = 0; i < 3; i++) {
            (x + y).isEven
                ? tile(
                    u + .002,
                    v + (v2 - v) * i / 3 + .01,
                    u + .069,
                    v + (v2 - v) * (i + 1) / 3 - .01,
                    color,
                  )
                : tile(
                    u + i * .0238 + .002,
                    v + .01,
                    u + (i + 1) * .0238,
                    v2 - .01,
                    color,
                  );
          }
        }
      }
    case 'stone':
      c.drawRect(at, _ink(dim(const Color(0xff9d968f))));
      for (var y = 0; y < rows.length - 1; y++) {
        for (var x = -1; x < 9; x++) {
          final a = spot(x / 9 + (y.isOdd ? .05 : 0) + .006, rows[y] + .03);
          final b = spot(
            (x + 1) / 9 + (y.isOdd ? .05 : 0) - .006,
            rows[y + 1] - .03,
          );
          c.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromPoints(a, b),
              Radius.circular((b.dy - a.dy).abs() * .4),
            ),
            _ink(
              dim(
                const [
                  Color(0xffcdc5bc),
                  Color(0xffbdb5ad),
                  Color(0xffd8d1c7),
                ][(x * 5 + y * 2 + 5) % 3],
              ),
            ),
          );
        }
      }
  }
  c.drawLine(at.topLeft, at.topRight, _ink(const Color(0x33382420), 1.6));
  c.restore();
}

/// Plant, books or toys drawn in a 100 × 130 box that rests on its bottom edge.
class CornerPainter extends CustomPainter {
  final String kind;
  final Color? accent;
  const CornerPainter(this.kind, this.accent);

  @override
  void paint(Canvas c, Size size) {
    if (RoomDecor.cornerItems.contains(kind)) {
      final aspect = houseItemById(kind)!.aspect;
      final h = math.min(size.height, size.width * 1.1 / aspect);
      paintHouseItem(
        c,
        Rect.fromLTWH(
          (size.width - h * aspect) / 2,
          size.height - h,
          h * aspect,
          h,
        ),
        kind,
        accent: accent,
      );
      return;
    }
    final scale = math.min(size.width / 100, size.height / 130);
    c.save();
    c.translate((size.width - 100 * scale) / 2, size.height - 130 * scale);
    c.scale(scale);
    final base = accent ?? const Color(0xffd7967c);
    RRect round(double l, double t, double w, double h, double r) =>
        RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(r));
    c.drawOval(
      const Rect.fromLTWH(12, 119, 76, 11),
      _ink(const Color(0x24382420)),
    );
    switch (kind) {
      case 'plant':
        const leaves = [
          (18.0, 44.0, -.7),
          (34.0, 20.0, -.3),
          (52.0, 8.0, .04),
          (69.0, 22.0, .36),
          (84.0, 46.0, .75),
        ];
        for (final (i, (x, y, turn)) in leaves.indexed) {
          c.drawPath(
            Path()
              ..moveTo(50, 90)
              ..quadraticBezierTo(50, 60, x, y + 12),
            _ink(const Color(0xff4f7a62), 3),
          );
          c.save();
          c.translate(x, y + 14);
          c.rotate(turn);
          c.drawPath(
            Path()
              ..moveTo(0, 20)
              ..cubicTo(-16, 8, -12, -12, 0, -22)
              ..cubicTo(12, -12, 16, 8, 0, 20),
            _ink(i.isEven ? const Color(0xff6f9f80) : const Color(0xff87b594)),
          );
          c.drawLine(
            const Offset(0, 16),
            const Offset(0, -14),
            _ink(const Color(0x66426a53), 1.4),
          );
          c.restore();
        }
        c.drawPath(
          Path()
            ..moveTo(28, 86)
            ..lineTo(72, 86)
            ..lineTo(66, 124)
            ..lineTo(34, 124)
            ..close(),
          _ink(base),
        );
        c.drawRRect(
          round(24, 80, 52, 11, 5),
          _ink(Color.lerp(base, Colors.white, .22)!),
        );
        paintPaw(c, const Offset(50, 106), 17, const Color(0x99fff6e8));
      case 'books':
        final colors = [
          base,
          const Color(0xffb5ccce),
          const Color(0xffe3bd79),
          const Color(0xff8798b7),
        ];
        for (var i = 0; i < 4; i++) {
          final y = 111 - i * 14.0, x = 14 + (i.isEven ? 0 : 6) + i * 2.0;
          final w = 74 - i * 5.0;
          c.drawRRect(round(x, y, w, 13, 3), _ink(colors[i]));
          c.drawRRect(
            round(x + w - 10, y + 2.5, 9, 8, 1.5),
            _ink(const Color(0xfffff7e6)),
          );
          c.drawLine(
            Offset(x + 9, y + 1),
            Offset(x + 9, y + 12),
            _ink(const Color(0x66ffffff), 2),
          );
        }
        c.drawRRect(round(38, 49, 22, 20, 5), _ink(const Color(0xfffff4e2)));
        c.drawArc(
          const Rect.fromLTWH(55, 52, 13, 12),
          -math.pi / 2,
          math.pi,
          false,
          _ink(const Color(0xfffff4e2), 3),
        );
        paintPaw(c, const Offset(49, 59), 10, base);
        for (final x in [44.0, 53.0]) {
          c.drawPath(
            Path()
              ..moveTo(x, 45)
              ..quadraticBezierTo(x - 5, 39, x, 34)
              ..quadraticBezierTo(x + 4, 29, x, 24),
            _ink(const Color(0x66ffffff), 2),
          );
        }
      case 'toys':
        c.drawRRect(round(12, 86, 76, 38, 8), _ink(const Color(0xffc69a6d)));
        c.drawCircle(const Offset(34, 78), 19, _ink(base));
        for (var i = 0; i < 3; i++) {
          c.drawArc(
            Rect.fromCircle(center: const Offset(34, 78), radius: 6 + i * 5.0),
            -2.4 + i * .5,
            2.1,
            false,
            _ink(const Color(0x99fff0dc), 2),
          );
        }
        c.drawOval(
          const Rect.fromLTWH(56, 68, 34, 20),
          _ink(const Color(0xffaaa0bd)),
        );
        c.drawCircle(const Offset(60, 67), 6, _ink(const Color(0xffc5bbd5)));
        c.drawCircle(const Offset(65, 76), 1.7, _ink(const Color(0xff40384c)));
        c.drawPath(
          Path()
            ..moveTo(89, 78)
            ..quadraticBezierTo(98, 66, 90, 56),
          _ink(const Color(0xffaaa0bd), 2.4),
        );
        c.drawLine(
          const Offset(48, 80),
          const Offset(50, 26),
          _ink(const Color(0xff9d7b60), 3),
        );
        for (final (x, turn) in const [(-7.0, -.5), (0.0, 0.0), (7.0, .5)]) {
          c.save();
          c.translate(50 + x, 22);
          c.rotate(turn);
          c.drawOval(
            const Rect.fromLTWH(-5, -18, 10, 25),
            _ink(turn == 0 ? const Color(0xffffd98c) : base),
          );
          c.restore();
        }
        c.drawRRect(round(12, 92, 76, 32, 8), _ink(const Color(0xffd6ad80)));
        paintPaw(c, const Offset(50, 107), 18, const Color(0xaa9b704b));
    }
    c.restore();
  }

  @override
  bool shouldRepaint(CornerPainter old) =>
      old.kind != kind || old.accent != accent;
}

/// Changes pop in gently instead of jumping.
class DecorSwap extends StatelessWidget {
  final Widget child;
  const DecorSwap({super.key, required this.child});
  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 380),
    switchInCurve: Curves.easeOutBack,
    switchOutCurve: Curves.easeIn,
    transitionBuilder: (child, animation) => ScaleTransition(
      scale: animation,
      alignment: Alignment.bottomCenter,
      child: child,
    ),
    child: child,
  );
}

/// The corner item. Christmas trees keep their own lights and animation.
class HouseCorner extends StatelessWidget {
  final String kind;
  final Color? accent;
  final double width, height;
  final HouseLight? light;
  final Key? treeKey;
  final double? phase;
  const HouseCorner({
    super.key,
    required this.kind,
    required this.width,
    required this.height,
    this.accent,
    this.light,
    this.treeKey,
    this.phase,
  });
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: height,
        child: DecorSwap(
          child: switch (kind) {
            'none' => const SizedBox.shrink(key: ValueKey('corner-none')),
            'tree' => ChristmasTreeWidget(
              key: treeKey ?? const ValueKey('corner-tree'),
              width: width,
              height: height,
              light: light,
              phase: phase,
              continuous: phase == null && isChristmasSeason,
            ),
            _ => CustomPaint(
              key: ValueKey('corner-$kind'),
              size: Size(width, height),
              painter: CornerPainter(kind, accent),
            ),
          },
        ),
      ),
    ),
  );
}

/// A framed picture: the couple's painting, a card or a paw print.
class HouseWallArt extends StatelessWidget {
  final String kind;
  final int? poster;
  final bool ownsPoster;
  final Color? accent;
  const HouseWallArt({
    super.key,
    required this.kind,
    this.poster,
    this.ownsPoster = true,
    this.accent,
  });
  @override
  Widget build(BuildContext context) {
    final card = kind == 'card' && poster != null && ownsPoster;
    return DecorSwap(
      child: kind == 'none'
          ? const SizedBox.shrink(key: ValueKey('wall-none'))
          : Container(
              key: ValueKey('wall-$kind-$poster'),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xfffff5dd),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xffae886a), width: 4),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x26382b28),
                    blurRadius: 6,
                    offset: Offset(1, 3),
                  ),
                ],
              ),
              child: SizedBox.expand(
                child: card
                    ? CardMedia(cardId: poster!, thumbnail: true)
                    : kind == 'picture'
                    ? LayoutBuilder(
                        builder: (context, box) => Image.asset(
                          'assets/cuadro.jpg',
                          fit: BoxFit.cover,
                          cacheWidth:
                              (box.maxWidth *
                                      MediaQuery.devicePixelRatioOf(context))
                                  .ceil()
                                  .clamp(64, 512),
                          semanticLabel:
                              'Nuestro cuadro: dos monitos besándose frente a un corazón',
                        ),
                      )
                    : CustomPaint(painter: _PawPicture(accent)),
              ),
            ),
    );
  }
}

class _PawPicture extends CustomPainter {
  final Color? accent;
  const _PawPicture(this.accent);
  @override
  void paint(Canvas c, Size size) => paintPaw(
    c,
    size.center(Offset.zero),
    size.shortestSide * .72,
    accent ?? const Color(0xffbb8c78),
  );
  @override
  bool shouldRepaint(_PawPicture old) => old.accent != accent;
}

/// Preview of one option in the decorating tray.
class DecorThumb extends CustomPainter {
  final DecorSlot slot;
  final String id;
  final Color? accent;
  const DecorThumb(this.slot, this.id, this.accent);

  @override
  void paint(Canvas c, Size size) {
    final box = Offset.zero & size;
    if (id == 'none') {
      final r = size.shortestSide * .26;
      c.drawCircle(box.center, r, _ink(const Color(0xffa99c8c), 2.5));
      c.drawLine(
        box.center + Offset(-r * .7, r * .7),
        box.center + Offset(r * .7, -r * .7),
        _ink(const Color(0xffa99c8c), 2.5),
      );
      return;
    }
    switch (slot) {
      case DecorSlot.items:
        HouseItemThumb(id, accent).paint(c, size);
      case DecorSlot.paper || DecorSlot.floor:
        final card = RRect.fromRectAndRadius(
          box.deflate(4),
          const Radius.circular(12),
        );
        c.save();
        c.clipRRect(card);
        c.drawRect(
          box,
          _ink(
            slot == DecorSlot.paper
                ? const Color(0xfffff6e8)
                : const Color(0xffdfc4a8),
          ),
        );
        if (slot == DecorSlot.paper) {
          paintWallpaper(c, box, id, accent);
        } else {
          if (id == 'wood') {
            for (var y = 10.0; y < size.height; y += 14) {
              c.drawLine(
                Offset(0, y),
                Offset(size.width, y),
                _ink(const Color(0x88987962), 1),
              );
            }
          }
          paintHouseFloor(c, box, id, accent);
        }
        c.restore();
      case DecorSlot.palette:
        final color = decorAccent(id);
        final wall = RRect.fromRectAndRadius(
          box.deflate(4),
          const Radius.circular(12),
        );
        c.save();
        c.clipRRect(wall);
        c.drawRect(box, _ink(decorWall(const Color(0xfff8eddf), id)));
        c.drawRect(
          Rect.fromLTWH(0, size.height * .7, size.width, size.height),
          _ink(const Color(0xffdfc4a8)),
        );
        c.drawCircle(
          Offset(size.width / 2, size.height * .42),
          size.shortestSide * .17,
          _ink(color ?? const Color(0xfffffaf0)),
        );
        c.restore();
      case DecorSlot.window:
        final glass = RRect.fromRectAndRadius(
          box.deflate(6),
          const Radius.circular(8),
        );
        c.save();
        c.clipRRect(glass);
        c.drawRect(box, _ink(const Color(0xffbfe4ee)));
        c.drawCircle(
          Offset(size.width * .7, size.height * .28),
          size.width * .09,
          _ink(const Color(0xffffd776)),
        );
        final base = size.height * .62;
        if (id == 'hills') {
          c.drawOval(
            Rect.fromLTWH(-8, base, size.width * .8, size.height),
            _ink(const Color(0xff80b18a)),
          );
          c.drawOval(
            Rect.fromLTWH(size.width * .35, base + 5, size.width, size.height),
            _ink(const Color(0xff5f9571)),
          );
        } else if (id == 'rooftops') {
          for (var i = 0; i < 3; i++) {
            final x = size.width * (.08 + i * .3);
            c.drawPath(
              Path()
                ..moveTo(x - 3, base + 6)
                ..lineTo(x + size.width * .13, base - 9 - i * 3)
                ..lineTo(x + size.width * .29, base + 6)
                ..lineTo(x + size.width * .29, size.height)
                ..lineTo(x - 3, size.height)
                ..close(),
              _ink(
                [
                  const Color(0xffc97f68),
                  const Color(0xffb06a63),
                  const Color(0xffd79a72),
                ][i],
              ),
            );
          }
        } else {
          c.drawRect(
            Rect.fromLTWH(0, base, size.width, size.height),
            _ink(const Color(0xff6fb0c9)),
          );
          if (id == 'lake') {
            c.drawPath(
              Path()
                ..moveTo(0, base)
                ..lineTo(size.width * .3, base - 20)
                ..lineTo(size.width * .5, base - 6)
                ..lineTo(size.width * .74, base - 24)
                ..lineTo(size.width, base)
                ..close(),
              _ink(const Color(0xff8c9fb5)),
            );
          } else {
            c.drawRect(
              Rect.fromLTWH(size.width * .3, base - 21, 7, 24),
              _ink(const Color(0xfffff7ea)),
            );
            c.drawRect(
              Rect.fromLTWH(size.width * .3 - 1, base - 26, 9, 6),
              _ink(const Color(0xffd06a5e)),
            );
          }
        }
        c.restore();
        c.drawRRect(glass, _ink(const Color(0xffb59273), 3.5));
      case DecorSlot.wall:
        paintPaw(c, box.center, size.shortestSide * .5, _warm);
      case DecorSlot.seat:
        paintSeat(
          c,
          Rect.fromCenter(
            center: box.center,
            width: size.width * .84,
            height: size.height * .46,
          ),
          id,
          accent,
        );
      case DecorSlot.corner:
        CornerPainter(id, accent).paint(c, size);
      case DecorSlot.rug:
        paintRug(
          c,
          Rect.fromCenter(
            center: box.center,
            width: size.width * .9,
            height: size.height * .42,
          ),
          id,
          accent,
        );
    }
  }

  @override
  bool shouldRepaint(DecorThumb old) =>
      old.slot != slot || old.id != id || old.accent != accent;
}
