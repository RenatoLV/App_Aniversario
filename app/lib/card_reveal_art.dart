import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'paw_art.dart';
import 'card_foil.dart';
import 'card_media.dart';
import 'card_palette.dart';
import 'store.dart';

const _ink = Color(0xff1b1033);

/// Dark version of a card's colours: white print stays readable on any art.
List<Color> cardPrintColors(CardPalette palette) => [
  Color.lerp(palette.primary, _ink, .58)!,
  Color.lerp(palette.secondary, _ink, .5)!,
];

double _part(double t, double from, double to) =>
    ((t - from) / (to - from)).clamp(0.0, 1.0);

/// Light behind a card that was just drawn. Each rarity adds something: halo
/// and paws, then rays, then a second set of rays, then falling confetti.
class CardRevealScenePainter extends CustomPainter {
  const CardRevealScenePainter({
    required this.time,
    required this.entrance,
    required this.rank,
    required this.glow,
    required this.accent,
    required this.still,
  });

  /// Both 0 to 1: [time] loops, [entrance] runs once.
  final double time, entrance;
  final int rank;
  final Color glow, accent;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * .44);
    final reach = math.min(size.width * .95, size.height * .62);
    final shown = Curves.easeOut.transform(_part(entrance, .25, .7));

    canvas.drawCircle(
      center,
      reach,
      Paint()
        ..shader = RadialGradient(
          colors: [
            glow.withValues(alpha: (.34 + rank * .04) * shown),
            accent.withValues(alpha: .14 * shown),
            accent.withValues(alpha: 0),
          ],
          stops: const [0, .5, 1],
        ).createShader(Rect.fromCircle(center: center, radius: reach)),
    );
    if (rank >= 1) {
      _rays(canvas, center, reach, 8 + rank * 2, time, .12 + rank * .03, shown);
    }
    if (rank >= 3) {
      _rays(canvas, center, reach * .8, 9 + rank, -time, .16, shown);
    }

    // Paws drift up around the card, never across its middle.
    final paws = 8 + rank * 2;
    for (var i = 0; i < paws; i++) {
      final seed = (i * .618034) % 1;
      final life = (seed + time * (1 + i % 2)) % 1;
      final side = i.isEven ? .02 + seed * .15 : .83 + seed * .15;
      final fade = math.sin(life * math.pi) * shown;
      paintPawMark(
        canvas,
        Offset(
          size.width * side + math.sin(life * 6 + i) * 6,
          size.height * (.92 - life * .84),
        ),
        10 + (i % 3) * 5,
        Color.lerp(glow, Colors.white, .4)!.withValues(alpha: fade * .32),
      );
    }

    if (rank >= 4) _confetti(canvas, size, shown);
    if (!still) _burst(canvas, center, reach);
  }

  void _rays(
    Canvas canvas,
    Offset center,
    double reach,
    int count,
    double turn,
    double alpha,
    double shown,
  ) {
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          Color.lerp(glow, Colors.white, .35)!.withValues(alpha: alpha * shown),
          glow.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: reach));
    final path = Path();
    final half = math.pi / count * .46;
    for (var i = 0; i < count; i++) {
      // One full step per loop, so the seam never shows.
      final angle = (i + turn * 4) * math.pi * 2 / count;
      path
        ..moveTo(center.dx, center.dy)
        ..lineTo(
          center.dx + math.cos(angle - half) * reach,
          center.dy + math.sin(angle - half) * reach,
        )
        ..lineTo(
          center.dx + math.cos(angle + half) * reach,
          center.dy + math.sin(angle + half) * reach,
        )
        ..close();
    }
    canvas.drawPath(path, paint);
  }

  void _confetti(Canvas canvas, Size size, double shown) {
    final colors = [glow, accent, Colors.white, const Color(0xffffdc70)];
    for (var i = 0; i < 22 + (rank - 4) * 10; i++) {
      final seed = (i * .381966) % 1;
      final fall = (seed + time * (1 + i % 2)) % 1;
      canvas.save();
      canvas.translate(
        size.width * ((i * .618034) % 1) + math.sin(fall * 9 + i) * 10,
        size.height * (fall * 1.1 - .05),
      );
      canvas.rotate(fall * 12 + i);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: 4, height: 8),
        Paint()
          ..color = colors[i % colors.length].withValues(alpha: .6 * shown),
      );
      canvas.restore();
    }
  }

  /// The instant the card turns to face the player.
  void _burst(Canvas canvas, Offset center, double reach) {
    final t = _part(entrance, .3, .8);
    if (t <= 0 || t >= 1) return;
    final out = Curves.easeOutCubic.transform(t);
    canvas.drawCircle(
      center,
      reach * (.35 + out * .6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (3 + rank * 1.5) * (1 - t)
        ..color = Color.lerp(
          glow,
          Colors.white,
          .4,
        )!.withValues(alpha: (1 - t) * .8),
    );
    final sparks = 10 + rank * 4;
    for (var i = 0; i < sparks; i++) {
      final angle = i * math.pi * 2 / sparks + (i % 3) * .1;
      final far = reach * (.4 + out * (.4 + (i % 3) * .12));
      _spark(
        canvas,
        center + Offset(math.cos(angle), math.sin(angle)) * far,
        (3.0 + i % 4) * (1 - t * .6),
        Paint()
          ..color = (i.isEven ? glow : Colors.white).withValues(alpha: 1 - t),
      );
    }
  }

  @override
  bool shouldRepaint(CardRevealScenePainter old) =>
      old.time != time ||
      old.entrance != entrance ||
      old.rank != rank ||
      old.glow != glow ||
      old.accent != accent ||
      old.still != still;
}

void _spark(Canvas canvas, Offset at, double r, Paint paint) {
  final path = Path()..moveTo(at.dx, at.dy - r);
  for (var i = 1; i < 8; i++) {
    final angle = i * math.pi / 4 - math.pi / 2;
    final length = i.isEven ? r : r * .34;
    path.lineTo(
      at.dx + math.cos(angle) * length,
      at.dy + math.sin(angle) * length,
    );
  }
  canvas.drawPath(path..close(), paint);
}

/// The rarity on a folded ribbon.
class RarityRibbon extends StatelessWidget {
  const RarityRibbon({super.key, required this.rarity, required this.glow});
  final CardRarity rarity;
  final Color glow;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _RibbonPainter(glow),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(40, 7, 40, 9),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          '¡${rarity.label.toUpperCase()}!',
          style: const TextStyle(
            color: _ink,
            fontWeight: FontWeight.w900,
            fontSize: 20,
            height: 1.15,
            letterSpacing: 2,
          ),
        ),
      ),
    ),
  );
}

class _RibbonPainter extends CustomPainter {
  const _RibbonPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final dark = Color.lerp(color, _ink, .45)!;
    for (final flip in [false, true]) {
      canvas.save();
      if (flip) {
        canvas.translate(w, 0);
        canvas.scale(-1, 1);
      }
      canvas.drawPath(
        Path()
          ..moveTo(0, 7)
          ..lineTo(32, 7)
          ..lineTo(32, h + 5)
          ..lineTo(0, h + 5)
          ..lineTo(9, h / 2 + 6)
          ..close(),
        Paint()..color = dark,
      );
      canvas.drawPath(
        Path()
          ..moveTo(20, h - 1)
          ..lineTo(32, h - 1)
          ..lineTo(32, h + 5)
          ..close(),
        Paint()..color = Color.lerp(color, _ink, .72)!,
      );
      canvas.restore();
    }
    final front = RRect.fromRectAndRadius(
      Rect.fromLTRB(20, 0, w - 20, h),
      const Radius.circular(5),
    );
    canvas.drawRRect(
      front,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(color, Colors.white, .55)!, color],
        ).createShader(front.outerRect),
    );
    canvas.drawRRect(
      front.deflate(3),
      Paint()
        ..style = PaintingStyle.stroke
        ..color = Colors.white.withValues(alpha: .6),
    );
  }

  @override
  bool shouldRepaint(_RibbonPainter old) => old.color != color;
}

/// A drawn card as a printed collectible: metal frame, name plate, picture and
/// a footer with its rarity in paws.
class RewardCard extends StatelessWidget {
  const RewardCard({
    super.key,
    required this.cardId,
    required this.copies,
    this.fresh,
    required this.rarity,
    required this.finish,
    required this.volume,
    required this.palette,
    required this.glow,
    required this.shine,
    required this.width,
  });

  final int cardId, copies;
  final bool? fresh;
  final CardRarity rarity;
  final CardFinish finish;
  final String volume;
  final CardPalette palette;
  final Color glow;
  final Animation<double> shine;
  final double width;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final foil = foilColor(finish);
    final [body, bottom] = cardPrintColors(palette);
    // The print grows with the text setting, but the picture must still fit.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.5,
      child: SizedBox(
        width: width,
        height: width * 1.42,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _MetalFramePainter(
                  glow: glow,
                  foil: foil,
                  rank: rarity.rank,
                  body: body,
                  bottom: bottom,
                ),
              ),
            ),
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(15, 14, 15, 13),
                child: Column(
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 30),
                      child: Center(
                        heightFactor: 1,
                        child: Padding(
                          // Keeps clear of the seal on the corner.
                          padding: const EdgeInsets.only(left: 6, right: 31),
                          child: Text(
                            cardName(cardId),
                            textAlign: TextAlign.center,
                            maxLines: 5,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              height: 1.12,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Expanded(
                      child: _Picture(
                        cardId: cardId,
                        edge: glow,
                        palette: palette,
                        finish: finish,
                        shine: shine,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Semantics(
                      label: 'Rareza ${rarity.rank + 1} de 6',
                      child: CustomPaint(
                        size: const Size(118, 15),
                        painter: _RankPainter(rarity.rank + 1, glow),
                      ),
                    ),
                    const SizedBox(height: 5),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Container(
                        padding: foil == null
                            ? EdgeInsets.zero
                            : const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 2,
                              ),
                        decoration: BoxDecoration(
                          color: foil,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          foil == null
                              ? '${finish.label} · $volume'
                              : '${finish.label.toUpperCase()} · $volume',
                          style: TextStyle(
                            color: foil == null
                                ? const Color(0xffe9e2f7)
                                : _ink,
                            fontSize: 11,
                            letterSpacing: .6,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (!still)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _SheenPainter(
                      shine,
                      foil ?? glow,
                      foil != null
                          ? .55
                          : rarity.rank >= 2
                          ? .32
                          : .16,
                      rarity.rank,
                    ),
                  ),
                ),
              ),
            Positioned(
              right: -13,
              top: -13,
              child: CopySeal(copies, fresh: fresh),
            ),
          ],
        ),
      ),
    );
  }
}

/// The whole picture, over a soft enlarged copy of itself instead of bars.
class _Picture extends StatelessWidget {
  const _Picture({
    required this.cardId,
    required this.edge,
    required this.palette,
    required this.finish,
    required this.shine,
  });
  final int cardId;
  final CardPalette palette;
  final CardFinish finish;
  final Animation<double> shine;
  final Color edge;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: RadialGradient(
        radius: .9,
        colors: [
          palette.accent,
          palette.primary,
          Color.lerp(palette.secondary, _ink, .3)!,
        ],
      ),
      borderRadius: BorderRadius.circular(11),
      boxShadow: const [
        BoxShadow(
          color: Color(0x66000000),
          blurRadius: 7,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(11),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CardMediaBackdrop(cardId: cardId),
          CardMedia(cardId: cardId),
          IgnorePointer(
            child: finish != CardFinish.normal
                ? CustomPaint(painter: FoilPainter(finish, shine, radius: 11))
                : DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: Color.lerp(edge, Colors.white, .35)!,
                        width: 2,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    ),
  );
}

class _MetalFramePainter extends CustomPainter {
  const _MetalFramePainter({
    required this.glow,
    required this.foil,
    required this.rank,
    required this.body,
    required this.bottom,
  });
  final Color glow, body, bottom;
  final Color? foil;
  final int rank;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final outer = RRect.fromRectAndRadius(rect, const Radius.circular(20));
    canvas.drawRRect(
      outer.shift(const Offset(0, 9)).inflate(2),
      Paint()
        ..color = const Color(0x8a000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 11),
    );
    final metal = foil ?? glow;
    final light = Color.lerp(metal, Colors.white, .72)!;
    final dark = Color.lerp(metal, _ink, .42)!;
    canvas.drawRRect(
      outer,
      Paint()
        ..shader = SweepGradient(
          transform: const GradientRotation(-math.pi / 4),
          colors: rank == 5 && foil == null
              // Mythic cards are the only ones with a rainbow frame.
              ? const [
                  Color(0xffffb3dc),
                  Color(0xffffe08a),
                  Color(0xff9ff5cf),
                  Color(0xff8fd0ff),
                  Color(0xffd3a4ff),
                  Color(0xffffb3dc),
                ]
              : [light, metal, dark, light, metal, dark, light],
        ).createShader(rect),
    );
    final inner = RRect.fromRectAndRadius(
      rect.deflate(7),
      const Radius.circular(14),
    );
    canvas.drawRRect(
      inner,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [body, bottom],
        ).createShader(rect),
    );
    // Paw watermark, so the plain part of the card is not empty.
    canvas.save();
    canvas.clipRRect(inner);
    final mark = Colors.white.withValues(alpha: .05);
    for (var y = 0; y * 34.0 < size.height + 34; y++) {
      for (var x = 0; x * 38.0 < size.width + 38; x++) {
        paintPawMark(
          canvas,
          Offset(x * 38.0 + (y.isOdd ? 19 : 0), y * 34.0),
          15,
          mark,
        );
      }
    }
    canvas.restore();
    canvas.drawRRect(
      inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = dark,
    );
    // Studs on the lower corners; the upper right one holds the seal.
    for (final at in [
      const Offset(10, 10),
      Offset(10, size.height - 10),
      Offset(size.width - 10, size.height - 10),
    ]) {
      canvas.drawCircle(at, 5, Paint()..color = dark);
      canvas.drawCircle(at, 3.4, Paint()..color = light);
    }
  }

  @override
  bool shouldRepaint(_MetalFramePainter old) =>
      old.glow != glow ||
      old.foil != foil ||
      old.rank != rank ||
      old.body != body ||
      old.bottom != bottom;
}

class _RankPainter extends CustomPainter {
  const _RankPainter(this.filled, this.color);
  final int filled;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 6; i++) {
      paintPawMark(
        canvas,
        Offset(size.width * (i + .5) / 6, size.height / 2),
        14,
        i < filled ? color : Colors.white.withValues(alpha: .16),
      );
    }
  }

  @override
  bool shouldRepaint(_RankPainter old) =>
      old.filled != filled || old.color != color;
}

class _SheenPainter extends CustomPainter {
  _SheenPainter(this.shine, this.color, this.strength, this.rank)
    : super(repaint: shine);
  final Animation<double> shine;
  final Color color;
  final double strength;
  final int rank;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.clipRRect(RRect.fromRectAndRadius(rect, const Radius.circular(20)));
    // Crosses twice per loop and rests in between.
    final sweep = (shine.value * 2 % 1) / .45;
    if (sweep < 1) {
      final x = -1.8 + sweep * 3.6;
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment(x - .5, -.6),
            end: Alignment(x + .5, .6),
            colors: [
              color.withValues(alpha: 0),
              color.withValues(alpha: strength * .7),
              Colors.white.withValues(alpha: strength),
              color.withValues(alpha: strength * .7),
              color.withValues(alpha: 0),
            ],
          ).createShader(rect),
      );
    }
    if (rank < 2) return;
    // Glints sit on the frame, not on the picture.
    const spots = [
      Offset(.06, .22),
      Offset(.95, .4),
      Offset(.3, .985),
      Offset(.05, .7),
      Offset(.55, .015),
      Offset(.96, .83),
    ];
    for (var i = 0; i <= rank && i < spots.length; i++) {
      final phase = (shine.value * 3 + i * .29) % 1;
      if (phase > .4) continue;
      final up = math.sin(phase / .4 * math.pi);
      _spark(
        canvas,
        Offset(size.width * spots[i].dx, size.height * spots[i].dy),
        9 * up,
        Paint()..color = Colors.white.withValues(alpha: up),
      );
    }
  }

  @override
  bool shouldRepaint(_SheenPainter old) =>
      old.color != color || old.strength != strength || old.rank != rank;
}

/// "NUEVA" the first time, the number of copies afterwards.
/// Says whether a card is new or how many copies there are.
class CopySeal extends StatelessWidget {
  const CopySeal(this.copies, {super.key, bool? fresh})
    : fresh = fresh ?? copies == 1;
  final int copies;
  final bool fresh;
  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: .2,
    child: CustomPaint(
      painter: _SealPainter(fresh),
      child: SizedBox.square(
        dimension: 56,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              fresh ? 'NUEVA' : '×$copies',
              style: TextStyle(
                color: fresh ? const Color(0xff5b1d4c) : Colors.white,
                fontSize: fresh ? 12 : 18,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _SealPainter extends CustomPainter {
  const _SealPainter(this.fresh);
  final bool fresh;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.width / 2;
    final path = Path();
    for (var i = 0; i <= 72; i++) {
      final angle = i * math.pi * 2 / 72;
      final length = r * (.93 + .07 * math.cos(angle * 12));
      final at = center + Offset(math.cos(angle), math.sin(angle)) * length;
      i == 0 ? path.moveTo(at.dx, at.dy) : path.lineTo(at.dx, at.dy);
    }
    canvas.drawPath(
      path.shift(const Offset(0, 3)),
      Paint()..color = const Color(0x66000000),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = fresh ? const Color(0xffffdc70) : const Color(0xff6a3fb5),
    );
    canvas.drawCircle(
      center,
      r * .8,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white.withValues(alpha: .75),
    );
  }

  @override
  bool shouldRepaint(_SealPainter old) => old.fresh != fresh;
}

/// Where the player is in a pack of ten.
class RevealQueue extends StatelessWidget {
  const RevealQueue({
    super.key,
    required this.position,
    required this.count,
    required this.color,
  });
  final int position, count;
  final Color color;
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Carta $position de $count',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= count; i++)
          Container(
            width: i == position ? 20 : 8,
            height: 8,
            margin: const EdgeInsets.symmetric(horizontal: 2.5),
            decoration: BoxDecoration(
              color: i > position
                  ? Colors.white.withValues(alpha: .22)
                  : i == position
                  ? color
                  : color.withValues(alpha: .6),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    ),
  );
}
