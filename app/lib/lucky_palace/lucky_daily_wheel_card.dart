import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../game_audio.dart';
import 'art/lucky_reward_burst.dart';
import 'art/lucky_wheel_art.dart';
import 'data/lucky_daily_wheel.dart';
import 'lucky_palace_theme.dart';

/// Daily free spin. The chips are already saved when the wheel starts moving,
/// so leaving halfway through the animation never loses the gift.
class LuckyDailyWheelCard extends StatefulWidget {
  const LuckyDailyWheelCard({
    super.key,
    required this.wheel,
    required this.onSettled,
    this.enabled = true,
  });
  final LuckyDailyWheel wheel;
  final bool enabled;

  /// Called once the wheel stops, so the balance never spoils the result.
  final VoidCallback onSettled;
  @override
  State<LuckyDailyWheelCard> createState() => _LuckyDailyWheelCardState();
}

class _LuckyDailyWheelCardState extends State<LuckyDailyWheelCard>
    with SingleTickerProviderStateMixin {
  static const _seconds = 5.6, _stop = 4.2;
  late final AnimationController clock;
  bool? available;
  bool saving = false;
  LuckyWheelSpin? result;
  String? error;
  int _tick = 0;

  @override
  void initState() {
    super.initState();
    clock =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 5600),
        )..addListener(() {
          final tick = (_angle / (math.pi / 4)).floor();
          if (tick != _tick && clock.isAnimating && !_stopped) {
            _tick = tick;
            GameAudio.instance.play(GameSfx.casinoStop);
          }
        });
    _check();
  }

  bool get _stopped => clock.value * _seconds >= _stop;
  bool get _turning => clock.isAnimating && !_stopped;
  double get _angle {
    final spin = result;
    if (spin == null) return 0;
    final t = (clock.value * _seconds / _stop).clamp(0.0, 1.0);
    final eased = 1 - math.pow(1 - t, 4).toDouble();
    return eased *
        LuckyWheelPainter.restAngle(
          spin.segment,
          LuckyDailyWheel.chips.length,
          turns: 6,
        );
  }

  Future<void> _check() async {
    try {
      final next = await widget.wheel.available();
      if (mounted) {
        setState(() {
          available = next;
          error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'No pudimos revisar tu regalo de hoy.');
      }
    }
  }

  Future<void> _spin() async {
    if (saving || clock.isAnimating || !widget.enabled) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final spin = await widget.wheel.spin();
      if (!mounted) return;
      setState(() {
        saving = false;
        available = false;
        result = spin;
      });
      if (spin == null) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        clock.value = 1;
      } else {
        await clock.animateTo(_stop / _seconds);
        if (!mounted) return;
      }
      GameAudio.instance.play(GameSfx.casinoPayout);
      unawaited(HapticFeedback.mediumImpact());
      widget.onSettled();
      setState(() {});
      if (clock.value < 1) await clock.forward();
    } on TickerCanceled {
      // The screen closed; the chips were saved before the animation.
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          error = 'No pudimos guardar tu regalo. No perdiste el giro de hoy.';
        });
      }
    }
  }

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spin = result;
    final done = available == false && spin == null;
    final settled = spin != null && !_turning;
    return Container(
      key: const ValueKey('lucky-daily-wheel'),
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff5a2450), Color(0xff2a1936)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: LuckyPalette.gold, width: 1.5),
      ),
      child: Column(
        children: [
          Text(
            'Ruleta del día',
            textAlign: TextAlign.center,
            style: LuckyPalette.text(20, title: true),
          ),
          const SizedBox(height: 4),
          Semantics(
            liveRegion: true,
            child: Text(
              settled
                  ? '¡Ganaste ${spin.chips} fichas!'
                  : spin != null
                  ? 'Girando…'
                  : done
                  ? 'Ya giraste hoy. Mañana te espera otro regalo.'
                  : 'Un giro gratis al día. Las ocho casillas tienen la misma probabilidad.',
              textAlign: TextAlign.center,
              style: LuckyPalette.text(
                settled ? 18 : 14,
                title: settled,
                color: settled ? LuckyPalette.goldLight : LuckyPalette.cream,
              ),
            ),
          ),
          if (!done) ...[
            const SizedBox(height: 12),
            SizedBox.square(
              dimension: 236,
              child: Semantics(
                image: true,
                label:
                    'Ruleta con premios de ${LuckyDailyWheel.chips.join(', ')} fichas',
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: clock,
                    builder: (context, _) {
                      final after = clock.value * _seconds - _stop;
                      final reveal = (after / (_seconds - _stop)).clamp(
                        0.0,
                        1.0,
                      );
                      return CustomPaint(
                        painter: LuckyWheelPainter(
                          values: LuckyDailyWheel.chips,
                          angle: _angle,
                          lights: (clock.value * _seconds * 6).floor(),
                          winner: spin != null && _stopped
                              ? spin.segment
                              : null,
                          glow: math.sin(reveal * math.pi * 5).abs(),
                        ),
                        foregroundPainter: spin == null || !clock.isAnimating
                            ? null
                            : _WheelBurst(reveal, spin.chips),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                error!,
                textAlign: TextAlign.center,
                style: LuckyPalette.text(14, color: LuckyPalette.goldLight),
              ),
            ),
          if (available == true || error != null) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const ValueKey('lucky-wheel-spin'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(180, 52),
                backgroundColor: LuckyPalette.gold,
                foregroundColor: LuckyPalette.ink,
                textStyle: LuckyPalette.text(16),
              ),
              onPressed: saving || !widget.enabled
                  ? null
                  : available == null
                  ? _check
                  : _spin,
              icon: const Icon(Icons.casino_rounded),
              label: Text(error == null ? 'Girar gratis' : 'Reintentar'),
            ),
          ],
        ],
      ),
    );
  }
}

class _WheelBurst extends CustomPainter {
  const _WheelBurst(this.progress, this.chips);
  final double progress;
  final int chips;
  @override
  void paint(Canvas canvas, Size size) => LuckyRewardBurst.paint(
    canvas,
    Offset.zero & size,
    progress: progress,
    accent: LuckyPalette.goldLight,
    amount: chips,
    heading: chips >= 250 ? '¡PREMIO MAYOR!' : '¡REGALO DEL DÍA!',
    grand: chips >= 100,
  );
  @override
  bool shouldRepaint(_WheelBurst old) => old.progress != progress;
}
