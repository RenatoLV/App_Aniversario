import 'package:flutter/material.dart';
import 'juice.dart';
import 'app_theme.dart';

/// 1234567 as 1.234.567, the way numbers are written in Chile.
String chileanNumber(int value) =>
    value.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '.');

/// "1 moneda", "1.250 monedas".
String coinsText(int coins) =>
    coins == 1 ? '1 moneda' : '${chileanNumber(coins)} monedas';

/// The coin of the whole app. No screen should draw its own.
class CoinIcon extends StatelessWidget {
  final double size;
  const CoinIcon({super.key, this.size = 20});

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/moneda.webp',
    width: size,
    height: size,
    fit: BoxFit.contain,
    filterQuality: FilterQuality.high,
    excludeFromSemantics: true,
    cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).ceil(),
  );
}

/// An amount of coins next to the shared coin.
///
/// [dark] is for dark surfaces and [framed] draws the pill around it.
class CoinBadge extends StatelessWidget {
  const CoinBadge(
    this.coins, {
    super.key,
    this.dark = false,
    this.framed = true,
    this.size = 14,
    this.label,
    this.prefix = '',
    this.textKey,
  });

  final int coins;
  final bool dark, framed;

  /// Size of the number; the coin follows it.
  final double size;

  /// What a screen reader says instead of "1.250 monedas".
  final String? label;
  final String prefix;
  final Key? textKey;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PopOnRise(
          value: coins,
          child: CoinIcon(size: size + 5),
        ),
        const SizedBox(width: 4),
        Text(
          '$prefix${chileanNumber(coins)}',
          key: textKey,
          style: TextStyle(
            fontSize: size,
            fontWeight: FontWeight.w800,
            color: dark ? const Color(0xffffdf7c) : AppColors.ink,
          ),
        ),
      ],
    );
    return Semantics(
      label: label ?? '$prefix${coinsText(coins)}',
      excludeSemantics: true,
      child: framed
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: dark ? const Color(0x40101430) : AppColors.surfaceWarm,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(
                  color: dark ? Colors.white24 : AppColors.border,
                ),
              ),
              child: row,
            )
          : row,
    );
  }
}

/// A sentence that ends in an amount, such as the price on a button. It wraps
/// with the text around it, unlike a [CoinBadge].
class CoinLabel extends StatelessWidget {
  const CoinLabel(this.before, this.coins, {super.key, this.style, this.align});
  final String before;
  final int coins;
  final TextStyle? style;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      text: '$before${chileanNumber(coins)} ',
      children: const [
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: CoinIcon(size: 17),
        ),
      ],
    ),
    semanticsLabel: '$before${coinsText(coins)}',
    textAlign: align,
    style: style,
  );
}
