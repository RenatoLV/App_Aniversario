import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../bloc_stickers.dart';
import '../cat_character.dart';
import '../coin_badge.dart';

/// Ending of the five-level campaign. It only shows what was already paid.
class SpaceVictoryOverlay extends StatefulWidget {
  const SpaceVictoryOverlay({
    super.key,
    required this.score,
    required this.coins,
    required this.best,
    required this.reward,
    required this.firstTime,
    required this.maruOutfit,
    required this.ladyOutfit,
    required this.onContinue,
    required this.onChangeLevel,
    required this.onHome,
    this.onKeep,
  });

  /// Sticks the victory on Nuestro bloc.
  final Future<void> Function()? onKeep;

  final int score, coins, best, reward;
  final bool firstTime;
  final CatOutfit maruOutfit, ladyOutfit;
  final VoidCallback onContinue, onChangeLevel, onHome;

  @override
  State<SpaceVictoryOverlay> createState() => _SpaceVictoryOverlayState();
}

class _SpaceVictoryOverlayState extends State<SpaceVictoryOverlay>
    with SingleTickerProviderStateMixin {
  // Long enough to celebrate, then still: nothing keeps repainting.
  late final AnimationController _show = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _show.value = 1;
    } else if (!_started) {
      _show.forward();
    }
    _started = true;
  }

  @override
  void dispose() {
    _show.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const ColoredBox(color: Color(0xd90d1533)),
      Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Card(
              color: const Color(0xff1c2859),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: Color(0xffffe566), width: 2),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(
                      child: SizedBox(
                        height: 116,
                        width: double.infinity,
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: _HeroesPainter(
                              _show,
                              widget.maruOutfit,
                              widget.ladyOutfit,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Semantics(
                      liveRegion: true,
                      child: const Text(
                        '¡Galaxia a salvo!',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Maru y Lady vencieron al Gran Emperador Bigotes.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xffd7e6ff)),
                    ),
                    const SizedBox(height: 12),
                    _reward(),
                    const SizedBox(height: 10),
                    Text(
                      '${chileanNumber(widget.score)} puntos · Récord: ${chileanNumber(widget.best)}\n'
                      '${coinsText(widget.coins)} en total',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xffd7e6ff)),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          backgroundColor: const Color(0xffffe566),
                          foregroundColor: const Color(0xff141c38),
                        ),
                        onPressed: widget.onContinue,
                        child: const Text(
                          'Seguir sin fin',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: widget.onChangeLevel,
                        child: const Text('Elegir nivel'),
                      ),
                    ),
                    if (widget.onKeep case final keep?) ...[
                      const SizedBox(height: 8),
                      KeepMemoryButton(onKeep: keep, dark: true),
                    ],
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          foregroundColor: const Color(0xffd7e6ff),
                        ),
                        onPressed: widget.onHome,
                        child: const Text('Volver'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(painter: _FireworksPainter(_show)),
        ),
      ),
    ],
  );

  Widget _reward() => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: const Color(0xffffe566),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      children: [
        Text(
          '+${widget.reward} monedas',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xff141c38),
            fontSize: 20,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          widget.firstTime
              ? 'Logro conseguido: salvar la galaxia'
              : 'Premio por repetir la hazaña',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xff3a3410),
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

/// Both cats hop on top of a small planet and settle at the end.
class _HeroesPainter extends CustomPainter {
  _HeroesPainter(this.show, this.maru, this.lady) : super(repaint: show);
  final Animation<double> show;
  final CatOutfit maru, lady;

  @override
  void paint(Canvas c, Size size) {
    final t = show.value;
    final calm = 1 - Curves.easeIn.transform(t);
    final mid = size.width / 2;
    c.save();
    c.clipRect(Offset.zero & size);
    final planet = Rect.fromCenter(
      center: Offset(mid, size.height + 34),
      width: 250,
      height: 112,
    );
    c.drawOval(
      planet,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff70d6c0), Color(0xff2b6f8f)],
        ).createShader(planet),
    );
    for (var i = 0; i < 2; i++) {
      final hop =
          math.sin(t * math.pi * 12 + i * math.pi / 2).abs() * 14 * calm;
      c.save();
      c.translate(mid + (i == 0 ? -88 : -4), 8 - hop + 8);
      final CatPainter cat = i == 0
          ? MaruPainter(phase: t * 3 % 1, joy: 1, outfit: maru)
          : LadyPainter(phase: t * 3 % 1, joy: 1, outfit: lady);
      cat.paint(c, const Size(92, 92));
      c.restore();
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_HeroesPainter old) =>
      old.maru != maru || old.lady != lady || old.show != show;
}

class _FireworksPainter extends CustomPainter {
  _FireworksPainter(this.show) : super(repaint: show);
  final Animation<double> show;
  static const _colors = [
    Color(0xffffe566),
    Color(0xffff84c6),
    Color(0xff70ffcf),
    Color(0xff8df7ff),
  ];

  @override
  void paint(Canvas c, Size size) {
    if (show.value >= 1) return;
    final seconds = show.value * 6;
    final paint = Paint();
    for (var burst = 0; burst < 12; burst++) {
      final life = (seconds - burst * .4) / 1.2;
      if (life <= 0 || life >= 1) continue;
      // Bursts stay near the edges so the prize and buttons remain readable.
      final center = Offset(
        size.width * (burst.isEven ? .13 : .87),
        size.height * (.12 + (burst * 5 % 7) * .11),
      );
      final spread = (1 - math.pow(1 - life, 3)) * size.shortestSide * .2;
      for (var i = 0; i < 18; i++) {
        final angle = i * math.pi * 2 / 18 + burst;
        final reach = spread * (.65 + (i * 7 % 5) * .1);
        paint.color = _colors[(i + burst) % _colors.length].withValues(
          alpha: 1 - life,
        );
        c.drawCircle(
          center +
              Offset(math.cos(angle), math.sin(angle)) * reach +
              Offset(0, life * life * 26),
          3.4 * (1 - life * .5),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_FireworksPainter old) => old.show != show;
}
