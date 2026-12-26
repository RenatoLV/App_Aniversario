import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'paw_art.dart';
import 'game_audio.dart';
import 'pack_opening.dart';
import 'pack_styles.dart';
import 'store.dart';

/// The ten cards face down, lit by their rarity, before turning them over.
/// A celestial among them silences the table and rises on its own.
class TenPackTable extends StatefulWidget {
  final List<CardRarity> rarities;
  final int volume;
  final Color Function(CardRarity) colorOf;
  const TenPackTable({
    super.key,
    required this.rarities,
    required this.volume,
    required this.colorOf,
  });

  @override
  State<TenPackTable> createState() => _TenPackTableState();
}

class _TenPackTableState extends State<TenPackTable>
    with SingleTickerProviderStateMixin {
  late final int _celestials = widget.rarities
      .where((r) => r == CardRarity.celestial)
      .length;
  late final Duration _length = Duration(
    milliseconds: _celestials > 0 ? 4400 : 2200,
  );
  late final AnimationController _deal = AnimationController(
    vsync: this,
    duration: _length,
  )..addListener(_tick);
  int _played = 0;
  bool _closed = false;

  double get _seconds => _deal.value * _length.inMilliseconds / 1000;

  void _tick() {
    final cues = <(double, VoidCallback)>[
      (0, () => GameAudio.instance.play(GameSfx.packRiffle)),
      if (_celestials > 0) ...[
        (1.5, () => GameAudio.instance.play(GameSfx.packOmen)),
        (1.52, HapticFeedback.mediumImpact),
        (2.35, HapticFeedback.mediumImpact),
        (3.0, HapticFeedback.heavyImpact),
      ],
    ];
    for (final (i, cue) in cues.indexed) {
      if (_seconds >= cue.$1 && _played & (1 << i) == 0) {
        _played |= 1 << i;
        cue.$2();
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _deal.forward().whenComplete(_close);
  }

  void _close() {
    if (_closed || !mounted) return;
    _closed = true;
    GameAudio.instance.stopEffect(GameSfx.packOmen);
    Navigator.pop(context);
  }

  @override
  void dispose() {
    if (!_closed || _deal.value < 1) {
      GameAudio.instance.stopEffect(GameSfx.packOmen);
    }
    _deal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    onPopInvokedWithResult: (popped, _) => _closed = _closed || popped,
    child: Dialog.fullscreen(
      backgroundColor: const Color(0xff141030),
      child: AnimatedBuilder(
        animation: _deal,
        builder: (context, _) {
          final omen = _celestials > 0 && _seconds >= 1.5;
          return Stack(
            children: [
              Positioned.fill(
                child: Semantics(
                  label: 'Diez cartas boca abajo',
                  child: CustomPaint(
                    key: const ValueKey('ten-pack-table'),
                    painter: _TablePainter(
                      _seconds,
                      widget.rarities,
                      packColors(widget.volume),
                      widget.colorOf,
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          !omen
                              ? '¡Tus 10 cartas!'
                              : _celestials == 1
                              ? '¡Hay una celestial entre ellas!'
                              : '¡Hay $_celestials celestiales entre ellas!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: omen
                                ? const Color(0xffb4fff3)
                                : const Color(0xffffe9b8),
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            shadows: const [
                              Shadow(color: Color(0xe6000000), blurRadius: 10),
                            ],
                          ),
                        ),
                      ),
                      Center(
                        child: FilledButton.tonal(
                          key: const ValueKey('ten-table-continue'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          onPressed: _close,
                          child: const Text('Verlas ahora'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _TablePainter extends CustomPainter {
  final double time;
  final List<CardRarity> rarities;
  final List<Color> colors;
  final Color Function(CardRarity) colorOf;
  const _TablePainter(this.time, this.rarities, this.colors, this.colorOf);

  static const _mint = Color(0xffb4fff3), _gold = Color(0xffffdc92);

  void _glow(Canvas canvas, Offset at, double r, Color color, double alpha) {
    if (alpha <= 0) return;
    canvas.drawCircle(
      at,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: alpha.clamp(0, 1)),
            color.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: at, radius: r)),
    );
  }

  void _card(
    Canvas canvas,
    Offset at,
    double width,
    double angle,
    Color light,
    double lit,
  ) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(angle);
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: width,
      height: width * 1.38,
    );
    final shape = RRect.fromRectAndRadius(rect, Radius.circular(width * .12));
    if (lit > 0) {
      canvas.drawRRect(
        shape.inflate(3),
        Paint()
          ..color = light.withValues(alpha: .8 * lit)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
    }
    canvas.drawRRect(
      shape,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors[1], colors[2]],
        ).createShader(rect),
    );
    canvas.drawRRect(
      shape.deflate(1.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Color.lerp(const Color(0xffead19a), light, lit)!,
    );
    paintPawMark(canvas, Offset.zero, width * .5, const Color(0xffffedc6));
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.center(Offset.zero);
    final omen = part(time, 1.5, 2.2);
    _glow(
      canvas,
      middle,
      size.longestSide * .6,
      colors[1],
      .4 * (1 - omen * .7),
    );
    // Three, four and three on a phone; two rows of five on a wide screen.
    final rows = size.width > size.height ? const [5, 5] : const [3, 4, 3];
    final cell = math
        .min(
          (size.width - 24) / rows.reduce(math.max),
          (size.height - 170) / rows.length / 1.42,
        )
        .clamp(40.0, 130.0);
    final width = cell * .86;
    Offset home(int i) {
      var row = 0, column = i;
      while (row < rows.length - 1 && column >= rows[row]) {
        column -= rows[row++];
      }
      return middle +
          Offset(
            (column - (rows[row] - 1) / 2) * cell,
            (row - (rows.length - 1) / 2) * cell * 1.5,
          );
    }

    final special = [
      for (var i = 0; i < rarities.length; i++)
        if (rarities[i] == CardRarity.celestial) i,
    ];
    void draw(int i) {
      final dealt = backOut(part(time, i * .07, i * .07 + .42));
      if (dealt <= 0) {
        _card(
          canvas,
          middle + Offset((i - 4.5) * .8, (i - 4.5) * 1.4),
          width * 1.15,
          (i % 3 - 1) * .05,
          _gold,
          0,
        );
        return;
      }
      // The light runs through the table once every card is down.
      final lit = smooth(part(time, 1.0 + i * .05, 1.25 + i * .05));
      final rank = rarities[i].rank;
      final celestial = rank == 6;
      final shake = rank >= 4 && !(celestial && omen > 0)
          ? math.sin(time * 46 + i) * .035 * lit
          : 0.0;
      var at = Offset.lerp(middle, home(i), dealt)!;
      var scale = mix(1.15, 1, math.min(dealt, 1));
      if (celestial) {
        final rise = smooth(part(time, 2.0, 3.0));
        final spread =
            (special.indexOf(i) - (special.length - 1) / 2) *
            math.min(
              width * 1.25,
              (size.width - width) / math.max(1, special.length),
            );
        at =
            Offset.lerp(at, middle + Offset(spread, -14), rise)! +
            Offset(0, math.sin(time * 4 + i) * 6 * rise);
        scale = mix(
          1,
          special.length == 1
              ? 1.75
              : special.length < 4
              ? 1.2
              : .9,
          rise,
        );
        final glare = rise + part(time, 3.6, 4.4) * .7;
        // A column of light falls on it and rays turn behind.
        final beam = Rect.fromLTRB(
          at.dx - width * scale * .75,
          0,
          at.dx + width * scale * .75,
          size.height,
        );
        canvas.drawRect(
          beam,
          Paint()
            ..shader = LinearGradient(
              colors: [
                _mint.withValues(alpha: 0),
                _mint.withValues(alpha: (.42 * glare).clamp(0, 1)),
                _mint.withValues(alpha: 0),
              ],
            ).createShader(beam),
        );
        _glow(canvas, at, width * (1.4 + 1.5 * glare), _gold, .7 * rise);
        for (var r = 0; r < 12; r++) {
          final a = r * math.pi / 6 + time * .7;
          final from = Offset(math.cos(a), math.sin(a));
          canvas.drawLine(
            at + from * width * scale * .9,
            at +
                from *
                    width *
                    scale *
                    (1.1 + .5 * rise + .12 * math.sin(time * 9 + r)),
            Paint()
              ..color = (r.isEven ? _gold : _mint).withValues(alpha: .85 * rise)
              ..strokeWidth = 3
              ..strokeCap = StrokeCap.round,
          );
        }
      }
      _card(
        canvas,
        at,
        width * scale,
        math.sin(math.min(dealt, 1) * math.pi) * (i.isEven ? .5 : -.5) +
            (i % 3 - 1) * .035 * (celestial ? 1 - omen : 1) +
            shake,
        celestial ? _mint : colorOf(rarities[i]),
        lit * (rank == 0 ? .35 : 1),
      );
    }

    // The deck still waiting goes under the cards already dealt.
    final ordinary = [
      for (var i = rarities.length - 1; i >= 0; i--)
        if (rarities[i] != CardRarity.celestial) i,
    ];
    ordinary.forEach(draw);
    if (special.isNotEmpty && omen > 0) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = const Color(0xff050312).withValues(alpha: .78 * omen),
      );
    }
    special.forEach(draw);
    // Ends in light, which the celestial scene takes from there.
    if (special.isNotEmpty) {
      _glow(
        canvas,
        middle,
        size.longestSide * .7,
        _mint,
        .55 * part(time, 3.8, 4.4),
      );
    }
  }

  @override
  bool shouldRepaint(_TablePainter old) => old.time != time;
}
