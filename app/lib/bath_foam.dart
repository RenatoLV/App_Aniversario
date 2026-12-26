import 'dart:math' as math;
import 'package:flutter/material.dart';

class FoamPatch {
  final Offset position;
  final double strength;
  const FoamPatch(this.position, this.strength);
}

/// Normalized soap marks; only water below the nozzle can dissolve them.
class BathFoam {
  final List<FoamPatch> _patches = [];
  double deposited = 0, removed = 0;
  List<FoamPatch> get patches => List.unmodifiable(_patches);
  double get progress => deposited == 0 ? 0 : (removed / deposited).clamp(0, 1);
  bool get finished => deposited > 0 && _patches.isEmpty;
  void clear() {
    _patches.clear();
    deposited = removed = 0;
  }

  void soap(Offset point, double amount) {
    if (amount <= 0) return;
    final p = Offset(point.dx.clamp(.05, .95), point.dy.clamp(.05, .95));
    final near = _patches.indexWhere((e) => (e.position - p).distance < .045);
    if (near >= 0) {
      final old = _patches[near];
      _patches[near] = FoamPatch(old.position, old.strength + amount);
    } else {
      _patches.add(FoamPatch(p, amount));
    }
    deposited += amount;
  }

  void water(Offset nozzle, double amount) {
    for (var i = _patches.length - 1; i >= 0; i--) {
      final patch = _patches[i];
      if ((patch.position.dx - nozzle.dx).abs() > .12 ||
          patch.position.dy < nozzle.dy) {
        continue;
      }
      final lost = amount.clamp(0.0, patch.strength);
      removed += lost;
      final remaining = patch.strength - lost;
      if (remaining < .0001) {
        _patches.removeAt(i);
      } else {
        _patches[i] = FoamPatch(patch.position, remaining);
      }
    }
  }

  /// Dissolves foam patches around a rubbing towel contact point.
  void dryBrush(Offset point, double amount) {
    if (amount <= 0) return;
    for (var i = _patches.length - 1; i >= 0; i--) {
      final patch = _patches[i];
      if ((patch.position - point).distance > .22) continue;
      final lost = amount.clamp(0.0, patch.strength);
      removed += lost;
      final remaining = patch.strength - lost;
      if (remaining < .0001) {
        _patches.removeAt(i);
      } else {
        _patches[i] = FoamPatch(patch.position, remaining);
      }
    }
  }
}

/// Soap bubbles that float away once the bath is over.
class BathBubblesPainter extends CustomPainter {
  const BathBubblesPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    for (var i = 0; i < 14; i++) {
      final k = (t * 1.35 - i % 5 * .07).clamp(0.0, 1.0);
      if (k == 0 || k == 1) continue;
      final at = Offset(
        size.width * (.14 + i * .618 % .72) + math.sin(k * 6 + i) * 9,
        size.height * (.85 - k * .85 - i % 3 * .06),
      );
      final r = size.width * (.018 + i % 4 * .009) * (k < .1 ? k * 10 : 1);
      final fade = ((1 - k) * 2.5).clamp(0.0, 1.0);
      canvas
        ..drawCircle(
          at,
          r,
          Paint()..color = const Color(0xffbfeaff).withValues(alpha: .4 * fade),
        )
        ..drawCircle(
          at,
          r,
          Paint()
            ..color = Colors.white.withValues(alpha: .9 * fade)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        )
        ..drawCircle(
          at - Offset(r * .35, r * .35),
          r * .2,
          Paint()..color = Colors.white.withValues(alpha: fade),
        );
    }
  }

  @override
  bool shouldRepaint(BathBubblesPainter old) => old.t != t;
}
