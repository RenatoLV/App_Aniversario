import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BrandTitle extends StatefulWidget {
  final SharedPreferences prefs;
  const BrandTitle({super.key, required this.prefs});
  @override
  State<BrandTitle> createState() => _BrandTitleState();
}

class _BrandTitleState extends State<BrandTitle> {
  static const fonts = <String?>[null, 'Fredoka', 'Nunito', 'Monocraft'];
  late int index =
      (widget.prefs.getInt('appearance.logoFont') ?? 0) % fonts.length;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Toca para cambiar la letra · ${fonts[index] ?? 'Clásica'}',
    child: InkWell(
      key: const ValueKey('brand-font-switch'),
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        setState(() => index = (index + 1) % fonts.length);
        widget.prefs.setInt('appearance.logoFont', index);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CustomPaint(size: Size(16, 22), painter: _BalloonPainter()),
            const SizedBox(width: 5),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  child: Text(
                    'Anivermaru',
                    key: ValueKey(index),
                    style: TextStyle(
                      fontFamily: fonts[index],
                      fontWeight: FontWeight.w900,
                      fontSize: index == 3 ? 17 : 20,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 5),
            const CustomPaint(size: Size(16, 22), painter: _BalloonPainter()),
          ],
        ),
      ),
    ),
  );
}

class _BalloonPainter extends CustomPainter {
  const _BalloonPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final thread = Path()
      ..moveTo(8, 14)
      ..cubicTo(5, 17, 12, 18, 8, 21);
    canvas.drawPath(
      thread,
      Paint()
        ..color = const Color(0xff9e6679)
        ..strokeWidth = 1.3
        ..style = PaintingStyle.stroke,
    );
    canvas.drawOval(
      const Rect.fromLTWH(2, 1, 12, 14),
      Paint()..color = const Color(0xffd66883),
    );
    canvas.drawOval(
      const Rect.fromLTWH(4.3, 3.4, 2.5, 4),
      Paint()..color = const Color(0xffffd5dc),
    );
  }

  @override
  bool shouldRepaint(_BalloonPainter oldDelegate) => false;
}
