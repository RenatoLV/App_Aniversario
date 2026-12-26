import 'package:flutter/painting.dart';

/// The paw print of the whole app: four toes and the pad. [size] is its full
/// width and [center] the middle of the print. Every game draws this one, so
/// the prints match wherever the cats go.
void paintPawMark(
  Canvas canvas,
  Offset center,
  double size,
  Color color, {
  double angle = 0,
}) {
  canvas.save();
  canvas.translate(center.dx, center.dy);
  if (angle != 0) canvas.rotate(angle);
  canvas.scale(size / 64);
  canvas.translate(-32, -32);
  final paint = Paint()..color = color;
  for (final toe in const [
    Rect.fromLTWH(3, 18, 13, 19),
    Rect.fromLTWH(17, 5, 13, 21),
    Rect.fromLTWH(34, 5, 13, 21),
    Rect.fromLTWH(48, 18, 13, 19),
  ]) {
    canvas.drawOval(toe, paint);
  }
  canvas.drawPath(_pad, paint);
  canvas.restore();
}

final _pad = Path()
  ..moveTo(32, 29)
  ..cubicTo(24, 29, 19, 39, 13, 46)
  ..cubicTo(3, 61, 20, 62, 32, 55)
  ..cubicTo(44, 62, 61, 61, 51, 46)
  ..cubicTo(45, 39, 40, 29, 32, 29)
  ..close();
