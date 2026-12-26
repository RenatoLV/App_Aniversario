import 'package:flutter/material.dart';

import '../coin_badge.dart';
import '../juice.dart';
import 'lucky_palace_theme.dart';

/// The golden frame of the free spins, with what they have paid so far. The
/// machine keeps its place in the tree when the frame comes and goes.
class LuckyFreeFrame extends StatelessWidget {
  const LuckyFreeFrame({
    super.key,
    required this.on,
    required this.won,
    required this.child,
  });
  final bool on;
  final int won;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      child,
      IgnorePointer(
        child: AnimatedOpacity(
          opacity: on ? 1 : 0,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 350),
          child: DecoratedBox(
            key: const ValueKey('lucky-free-frame'),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: LuckyPalette.goldLight, width: 3),
            ),
            child: Align(
              alignment: Alignment.topCenter,
              child: !on || won <= 0
                  ? null
                  : PopOnRise(
                      value: won,
                      child: Container(
                        margin: const EdgeInsets.only(top: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: LuckyPalette.goldLight,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          'Gratis: +${chileanNumber(won)} fichas',
                          key: const ValueKey('lucky-free-won'),
                          style: LuckyPalette.text(13, color: LuckyPalette.ink),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    ],
  );
}
