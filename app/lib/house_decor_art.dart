import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'card_media.dart';
import 'christmas_decor.dart';
import 'house_day_cycle.dart';
import 'house_decor.dart';

// The rooms and the option thumbnails share these drawings, so what you pick is
// exactly what appears in the scene.

const _warm = Color(0xffc9a58a);

Paint _ink(Color color, [double? width]) => Paint()
  ..color = color
  ..style = width == null ? PaintingStyle.fill : PaintingStyle.stroke
  ..strokeWidth = width ?? 1
  ..strokeCap = StrokeCap.round;

void paintPaw(Canvas c, Offset at, double size, Color color) {
  final p = _ink(color);
  c.drawOval(
    Rect.fromCenter(
      center: at + Offset(0, size * .18),
      width: size * .62,
      height: size * .5,
    ),
    p,
  );
  for (final (x, y) in const [
    (-.38, -.08),
    (-.14, -.34),
    (.14, -.34),
    (.38, -.08),
  ]) {
    c.drawOval(
      Rect.fromCenter(
        center: at + Offset(size * x, size * y),
        width: size * .2,
        height: size * .27,
      ),
      p,
    );
  }
}

void paintRug(Canvas c, Rect at, String kind, Color? accent) {
  if (kind == 'none') return;
  final base = accent ?? _warm;
  c.drawOval(at, _ink(Color.lerp(base, Colors.white, .42)!));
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
      Rect.fromLTWH(
        at.left + at.width * .05,
        at.top,
        at.width * .9,
        h * .56,
      ),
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

/// Plant, books or toys drawn in a 100 × 130 box that rests on its bottom edge.
class CornerPainter extends CustomPainter {
  final String kind;
  final Color? accent;
  const CornerPainter(this.kind, this.accent);

  @override
  void paint(Canvas c, Size size) {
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
            _ink(
              i.isEven ? const Color(0xff6f9f80) : const Color(0xff87b594),
            ),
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
