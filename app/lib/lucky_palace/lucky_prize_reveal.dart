import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../bloc_stickers.dart';
import '../cat_character.dart';
import '../game_audio.dart';
import 'art/lucky_reward_burst.dart';
import 'art/lucky_symbol_art.dart';
import '../house_items_art.dart';
import 'lucky_palace_theme.dart';
import 'lucky_prizes.dart';

/// Ceremony for a prize that was already debited and delivered.
/// Returns true when the player wants to dress both cats right away.
Future<bool> showLuckyPrizeReveal(
  BuildContext context,
  LuckyPrize prize, {
  Future<void> Function()? onKeep,
}) async {
  GameAudio.instance.play(GameSfx.casinoPayout);
  unawaited(HapticFeedback.heavyImpact());
  return await showDialog<bool>(
        context: context,
        barrierColor: const Color(0xcc0b0716),
        builder: (_) => _PrizeReveal(prize, onKeep),
      ) ??
      false;
}

class _PrizeReveal extends StatefulWidget {
  const _PrizeReveal(this.prize, this.onKeep);
  final Future<void> Function()? onKeep;
  final LuckyPrize prize;
  @override
  State<_PrizeReveal> createState() => _PrizeRevealState();
}

class _PrizeRevealState extends State<_PrizeReveal>
    with SingleTickerProviderStateMixin {
  late final clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      clock.value = 1;
    } else if (clock.value == 0 && !clock.isAnimating) {
      clock.forward();
    }
  }

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prize = widget.prize;
    final garment = clothingById(prize.clothingId);
    final outfit = garment == null
        ? const CatOutfit()
        : const CatOutfit().withItem(garment.slot, garment.id);
    return Dialog(
      key: const ValueKey('lucky-prize-reveal'),
      backgroundColor: const Color(0xff2f1a3c),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: const BorderSide(color: LuckyPalette.gold, width: 2),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '¡Es tuyo!',
              textAlign: TextAlign.center,
              style: LuckyPalette.text(16, color: LuckyPalette.goldLight),
            ),
            const SizedBox(height: 4),
            Text(
              prize.name,
              textAlign: TextAlign.center,
              style: LuckyPalette.text(25, title: true),
            ),
            SizedBox(
              height: 190,
              width: double.infinity,
              child: AnimatedBuilder(
                animation: clock,
                builder: (context, child) => CustomPaint(
                  painter: _RevealRays(clock.value),
                  child: Transform.scale(
                    scale: Curves.elasticOut.transform(
                      (clock.value * 2).clamp(0.0, 1.0),
                    ),
                    child: child,
                  ),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: prize.decorId != null
                      ? SizedBox(
                          width: 220,
                          height: 150,
                          child: CustomPaint(
                            painter: HouseItemThumb(prize.decorId!, null),
                          ),
                        )
                      : garment == null
                      ? Icon(
                          prize.icon,
                          size: 110,
                          color: LuckyPalette.goldLight,
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final cat in CatKind.values)
                              CatActor(
                                cat: cat,
                                size: 128,
                                outfit: outfit,
                                showLabel: false,
                                sleeping: false,
                              ),
                          ],
                        ),
                ),
              ),
            ),
            Semantics(
              liveRegion: true,
              child: Text(
                prize.decorId != null
                    ? 'Búscalo en la casita: Decorar › Objetos.'
                    : garment == null
                    ? '+${prize.coins} monedas en tu monedero'
                    : 'Ya está en el probador de la casita.',
                textAlign: TextAlign.center,
                style: LuckyPalette.text(17, title: true),
              ),
            ),
            const SizedBox(height: 16),
            if (garment != null)
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                  backgroundColor: LuckyPalette.gold,
                  foregroundColor: LuckyPalette.ink,
                  textStyle: LuckyPalette.text(16),
                ),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Vestir ahora', textAlign: TextAlign.center),
              ),
            if (widget.onKeep case final keep?)
              KeepMemoryButton(onKeep: keep, dark: true),
            TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
                foregroundColor: LuckyPalette.goldLight,
              ),
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Seguir', textAlign: TextAlign.center),
            ),
          ],
        ),
      ),
    );
  }
}

class _RevealRays extends CustomPainter {
  const _RevealRays(this.progress);
  final double progress;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    canvas.drawCircle(
      center,
      size.height * .48,
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                LuckyPalette.gold.withValues(alpha: .35),
                LuckyPalette.gold.withValues(alpha: 0),
              ],
            ).createShader(
              Rect.fromCircle(center: center, radius: size.height * .48),
            ),
    );
    LuckyRewardBurst.confetti(
      canvas,
      Offset.zero & size,
      progress: progress,
      accent: LuckyPalette.pink,
      count: 44,
    );
    for (var i = 0; i < 6; i++) {
      LuckyDrawing.star(
        canvas,
        Offset(size.width * (.08 + i * .168), i.isEven ? 22 : size.height - 24),
        5,
        LuckyPalette.goldLight,
      );
    }
  }

  @override
  bool shouldRepaint(_RevealRays old) => old.progress != progress;
}
