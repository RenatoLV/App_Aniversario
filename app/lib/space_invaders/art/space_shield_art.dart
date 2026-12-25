import 'package:flutter/material.dart';
import '../space_invaders_game.dart';
import 'space_ink.dart';

/// The shelters: energy panels in a metal frame. Cyan is whole, violet has
/// taken a hit and the red one, cracked and thin, is about to go.
class SpaceShieldArt {
  static const _frame = Color(0xff31406f);
  static const _dark = Color(0xff16204a);

  static void block(Canvas canvas, SpaceBunkerBlock b, double t) {
    if (b.hp <= 0) return;
    final hit = b.flash / .18;
    final rect = Rect.fromCenter(
      center: Offset(b.x, b.y + hit * 1.5),
      width: b.width + 1,
      height: b.height + 1,
    );
    final (color, power) = switch (b.hp) {
      3 => (const Color(0xff5fe3ff), .85),
      2 => (const Color(0xffa98bff), .6),
      _ => (const Color(0xffff6f91), .4),
    };
    final shell = RRect.fromRectAndRadius(rect, const Radius.circular(3));
    canvas
      ..drawRRect(shell.inflate(1.2), Paint()..color = SpaceInk.plum)
      ..drawRRect(shell, Paint()..color = _frame)
      ..drawRRect(shell.deflate(1.6), Paint()..color = _dark)
      ..drawRRect(
        shell.deflate(2.4),
        Paint()
          ..color = Color.lerp(
            color,
            Colors.white,
            hit * .7,
          )!.withValues(alpha: power),
      )
      // Glass shine on top.
      ..drawRect(
        Rect.fromLTWH(rect.left + 3.4, rect.top + 3, rect.width - 6.8, 1.6),
        Paint()..color = Colors.white.withValues(alpha: .5 * power),
      );
    if (b.hp == 3) return;
    final crack = Path()
      ..moveTo(rect.left + 3, rect.top + 2)
      ..lineTo(b.x - 1, b.y)
      ..lineTo(b.x - 3, rect.bottom - 1);
    if (b.hp == 1) {
      crack
        ..moveTo(b.x - 1, b.y)
        ..lineTo(rect.right - 4, b.y - 2)
        ..lineTo(rect.right - 1, rect.bottom - 3);
    }
    SpaceInk(canvas)
      ..line(crack, _dark, 2.4)
      ..line(crack, const Color(0xfffff2d0), .9);
  }

  /// The generator under each arch, lit while any of its panels stands.
  static void core(Canvas canvas, double x, double y, double t, bool alive) {
    final glow = alive ? const Color(0xff5fe3ff) : const Color(0xff4a5278);
    if (alive) {
      canvas.drawCircle(
        Offset(x, y),
        6,
        Paint()..color = glow.withValues(alpha: .22),
      );
    }
    SpaceInk(canvas, weight: 1)
      ..box(
        Rect.fromCenter(center: Offset(x, y), width: 9, height: 5),
        2.4,
        _frame,
      )
      ..dot(Offset(x, y), 1.7, glow, outline: false);
  }
}
