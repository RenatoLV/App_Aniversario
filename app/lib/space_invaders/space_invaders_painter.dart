import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../cat_care.dart';
import 'space_invaders_game.dart';

class SpaceInvadersPainter extends CustomPainter {
  SpaceInvadersPainter({
    required this.game,
    required this.maruOutfit,
    required this.ladyOutfit,
    required this.reduceMotion,
  });

  final SpaceInvadersGame game;
  final CatOutfit maruOutfit;
  final CatOutfit ladyOutfit;
  final bool reduceMotion;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / SpaceInvadersGame.arenaWidth;
    final sy = size.height / SpaceInvadersGame.arenaHeight;
    final scale = math.min(sx, sy);
    final ox = (size.width - SpaceInvadersGame.arenaWidth * scale) / 2;
    final oy = (size.height - SpaceInvadersGame.arenaHeight * scale) / 2;
    final def = game.levelDef;

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(def.skyTop), Color(def.skyMid), Color(def.skyBottom)],
        ).createShader(Offset.zero & size),
    );

    canvas.save();
    canvas.translate(ox, oy);
    canvas.scale(scale);
    canvas.clipRect(
      const Rect.fromLTWH(
        0,
        0,
        SpaceInvadersGame.arenaWidth,
        SpaceInvadersGame.arenaHeight,
      ),
    );

    _paintStars(canvas);
    _paintBunkers(canvas);
    _paintEnemies(canvas);
    _paintCoinDrops(canvas);
    _paintDrops(canvas);
    _paintBullets(canvas);
    _paintShips(canvas);
    _paintParticles(canvas);
    _paintPopups(canvas);
    if (game.waveBannerTimer > 0) _paintWaveBanner(canvas);

    canvas.restore();
  }

  void _paintStars(Canvas canvas) {
    final t = reduceMotion ? 0.0 : game.time;
    final paint = Paint();
    final polar = (game.level - 1) % 5 == 3;
    for (var i = 0; i < 44; i++) {
      final px = ((i * 73 + 19) % 352) + 4.0;
      final py = ((i * 113 + 31 + t * (12 + (i % 3) * 8)) %
              SpaceInvadersGame.arenaHeight)
          .toDouble();
      final twinkle = reduceMotion
          ? .6
          : (.45 + .45 * math.sin(t * 2.4 + i)).clamp(.2, .95);
      paint.color = (polar
              ? (i % 3 == 0 ? const Color(0xffb5f0ff) : Colors.white)
              : i % 7 == 0
              ? const Color(0xffffe596)
              : i % 5 == 0
              ? const Color(0xff9ce9ff)
              : Colors.white)
          .withValues(alpha: twinkle);
      canvas.drawCircle(
        Offset(px, py),
        polar && i % 4 == 0 ? 2.1 : (i % 6 == 0 ? 1.8 : 1.1),
        paint,
      );
    }
  }

  void _paintBunkers(Canvas canvas) {
    for (final b in game.bunkers) {
      if (b.hp <= 0) continue;
      final base = switch (b.hp) {
        3 => const Color(0xffe9c284),
        2 => const Color(0xffcda063),
        _ => const Color(0xff9f7343),
      };
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(b.x, b.y),
          width: b.width,
          height: b.height,
        ),
        const Radius.circular(3.5),
      );
      canvas.drawRRect(rect, Paint()..color = base);
      canvas.drawRRect(
        rect,
        Paint()
          ..color = Colors.white.withValues(alpha: b.hp == 3 ? .45 : .2)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1,
      );
      if (b.hp < 3) {
        final crack = Paint()
          ..color = const Color(0xff422a16)
          ..strokeWidth = 1.2
          ..style = PaintingStyle.stroke;
        canvas.drawLine(
          Offset(b.x - 4, b.y - 3),
          Offset(b.x + 2, b.y + 3),
          crack,
        );
        if (b.hp == 1) {
          canvas.drawLine(
            Offset(b.x + 4, b.y - 2),
            Offset(b.x - 2, b.y + 4),
            crack,
          );
        }
      }
    }
  }

  void _paintEnemies(Canvas canvas) {
    final bob = reduceMotion ? 0.0 : math.sin(game.time * 4.5) * 1.6;
    for (final e in game.enemies) {
      final flash = e.flash > 0;
      canvas.save();
      canvas.translate(
        e.x,
        e.y + (e.kind == SpaceEnemyKind.ufo || e.isBoss ? 0 : bob),
      );
      if (e.isBoss) {
        _paintBoss(canvas, e, flash);
      } else {
        _paintRegularEnemy(canvas, e, flash);
      }
      if (!e.isBoss && e.maxHp > 1 && e.hp < e.maxHp) {
        canvas.drawRect(
          const Rect.fromLTWH(-11, 13, 22, 3),
          Paint()..color = Colors.black.withValues(alpha: .5),
        );
        canvas.drawRect(
          Rect.fromLTWH(-11, 13, 22 * (e.hp / e.maxHp), 3),
          Paint()..color = const Color(0xffffdf75),
        );
      }
      canvas.restore();
    }
  }

  void _paintRegularEnemy(Canvas canvas, SpaceEnemy e, bool flash) {
    switch (e.kind) {
      case SpaceEnemyKind.miniYarn:
        canvas.drawCircle(
          Offset.zero,
          7.5,
          Paint()..color = flash ? Colors.white : const Color(0xffd796ff),
        );
      case SpaceEnemyKind.yarn:
        final fill = flash ? Colors.white : const Color(0xffb57bff);
        canvas.drawOval(
          const Rect.fromLTWH(-14, -3, 28, 12),
          Paint()..color = const Color(0xff74d9ff).withValues(alpha: .35),
        );
        canvas.drawCircle(Offset.zero, 10, Paint()..color = fill);
        canvas.drawArc(
          const Rect.fromLTWH(-8, -8, 16, 16),
          .2,
          2.4,
          false,
          Paint()
            ..color = const Color(0xfff1dcff)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      case SpaceEnemyKind.splitter:
        final fill = flash ? Colors.white : const Color(0xff4ed9d2);
        canvas.drawCircle(const Offset(-5, 0), 7.5, Paint()..color = fill);
        canvas.drawCircle(const Offset(5, 0), 7.5, Paint()..color = fill);
        canvas.drawLine(
          const Offset(0, -7),
          const Offset(0, 7),
          Paint()
            ..color = const Color(0xffffe27a)
            ..strokeWidth = 1.6,
        );
      case SpaceEnemyKind.fish:
        final fill = flash ? Colors.white : const Color(0xffff9454);
        canvas.drawOval(
          const Rect.fromLTWH(-13, -8, 24, 16),
          Paint()..color = fill,
        );
        canvas.drawPath(
          Path()
            ..moveTo(9, 0)
            ..lineTo(17, -7)
            ..lineTo(17, 7)
            ..close(),
          Paint()..color = fill,
        );
        canvas.drawCircle(
          const Offset(-6, -2),
          2.2,
          Paint()..color = const Color(0xff1b213b),
        );
      case SpaceEnemyKind.diver:
        final fill = flash ? Colors.white : const Color(0xffff5874);
        canvas.drawPath(
          Path()
            ..moveTo(0, 12)
            ..lineTo(14, -6)
            ..lineTo(5, -3)
            ..lineTo(0, -11)
            ..lineTo(-5, -3)
            ..lineTo(-14, -6)
            ..close(),
          Paint()..color = fill,
        );
        canvas.drawCircle(
          const Offset(0, 1),
          3.2,
          Paint()..color = const Color(0xffffec88),
        );
      case SpaceEnemyKind.shielded:
        final fill = flash ? Colors.white : const Color(0xff52b5ff);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-12, -10, 24, 18),
            const Radius.circular(6),
          ),
          Paint()..color = fill,
        );
        canvas.drawArc(
          const Rect.fromLTWH(-15, -4, 30, 16),
          0.15,
          math.pi - 0.3,
          false,
          Paint()
            ..color = const Color(0xff9effec)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6,
        );
        for (final ex in [-4.0, 4.0]) {
          canvas.drawCircle(
            Offset(ex, -2),
            2,
            Paint()..color = const Color(0xff111d38),
          );
        }
      case SpaceEnemyKind.bomber:
        final fill = flash ? Colors.white : const Color(0xffc96cff);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-15, -8, 30, 16),
            const Radius.circular(8),
          ),
          Paint()..color = fill,
        );
        canvas.drawCircle(
          const Offset(0, 0),
          5,
          Paint()..color = const Color(0xff9ee8ff),
        );
        for (final x in [-10.0, 10.0]) {
          canvas.drawCircle(
            Offset(x, 6),
            2.6,
            Paint()..color = const Color(0xffffdf75),
          );
        }
      case SpaceEnemyKind.meteor:
        canvas.rotate(reduceMotion ? 0 : e.age * 2.1);
        canvas.drawPath(
          Path()
            ..moveTo(-11, -5)
            ..lineTo(-3, -12)
            ..lineTo(9, -8)
            ..lineTo(12, 3)
            ..lineTo(4, 11)
            ..lineTo(-9, 8)
            ..close(),
          Paint()..color = flash ? Colors.white : const Color(0xffc98e54),
        );
        canvas.drawCircle(
          const Offset(-3, -2),
          2.6,
          Paint()..color = const Color(0xff8c5a30),
        );
      case SpaceEnemyKind.alienCat:
        final fill = flash ? Colors.white : const Color(0xff67d964);
        final saucer = Paint()
          ..color = flash ? Colors.white : const Color(0xff43a987);
        canvas.drawOval(const Rect.fromLTWH(-16, 2, 32, 9), saucer);
        final head = Path()
          ..moveTo(-10, 3)
          ..lineTo(-11, -11)
          ..lineTo(-4, -5)
          ..lineTo(4, -5)
          ..lineTo(11, -11)
          ..lineTo(10, 3)
          ..close();
        canvas.drawPath(head, Paint()..color = fill);
        for (final ex in [-4.5, 4.5]) {
          canvas.drawOval(
            Rect.fromCenter(center: Offset(ex, -1.5), width: 4.5, height: 3),
            Paint()..color = const Color(0xff132919),
          );
        }
      case SpaceEnemyKind.ufo:
        final fill = flash ? Colors.white : const Color(0xfff25268);
        canvas.drawOval(
          const Rect.fromLTWH(-18, -3, 36, 13),
          Paint()..color = fill,
        );
        canvas.drawArc(
          const Rect.fromLTWH(-10, -11, 20, 14),
          math.pi,
          math.pi,
          true,
          Paint()..color = const Color(0xff9cf6ff).withValues(alpha: .85),
        );
        for (var i = -1; i <= 1; i++) {
          canvas.drawCircle(
            Offset(i * 9.0, 3.5),
            2.2,
            Paint()..color = const Color(0xffffec8b),
          );
        }
      default:
        break;
    }
  }

  void _paintBoss(Canvas canvas, SpaceEnemy boss, bool flash) {
    final enraged = boss.hp <= boss.maxHp * 0.5;
    if (enraged && !reduceMotion) {
      canvas.drawCircle(
        Offset.zero,
        42,
        Paint()
          ..color = const Color(0xffff5874).withValues(alpha: .16)
          ..style = PaintingStyle.fill,
      );
    }
    switch (boss.kind) {
      case SpaceEnemyKind.megaYarn:
        canvas.drawCircle(
          Offset.zero,
          25,
          Paint()..color = flash ? Colors.white : const Color(0xffb57bff),
        );
        for (var a = 0; a < 3; a++) {
          final ang = (reduceMotion ? 0.0 : game.time * 2.5) + a * 2.1;
          canvas.drawCircle(
            Offset(math.cos(ang) * 32, math.sin(ang) * 14),
            7,
            Paint()..color = const Color(0xffff9de2),
          );
        }
        canvas.drawCircle(
          const Offset(0, 2),
          8,
          Paint()..color = const Color(0xff1a1638),
        );
        canvas.drawCircle(
          const Offset(0, 2),
          4,
          Paint()..color = const Color(0xffffea7a),
        );
      case SpaceEnemyKind.cyberFish:
        final hull = flash ? Colors.white : const Color(0xffff8a47);
        canvas.drawOval(
          const Rect.fromLTWH(-36, -18, 66, 36),
          Paint()..color = hull,
        );
        canvas.drawPath(
          Path()
            ..moveTo(26, 0)
            ..lineTo(42, -16)
            ..lineTo(42, 16)
            ..close(),
          Paint()..color = hull,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-26, -7, 22, 9),
            const Radius.circular(4),
          ),
          Paint()..color = const Color(0xff8df7ff),
        );
      case SpaceEnemyKind.alienMothership:
        final hull = flash ? Colors.white : const Color(0xff4fc96d);
        canvas.drawOval(
          const Rect.fromLTWH(-38, 2, 76, 20),
          Paint()..color = const Color(0xff2c856b),
        );
        final head = Path()
          ..moveTo(-22, 6)
          ..lineTo(-24, -22)
          ..lineTo(-8, -10)
          ..lineTo(8, -10)
          ..lineTo(24, -22)
          ..lineTo(22, 6)
          ..close();
        canvas.drawPath(head, Paint()..color = hull);
        for (final ex in [-9.0, 9.0]) {
          canvas.drawOval(
            Rect.fromCenter(center: Offset(ex, -2), width: 9, height: 5),
            Paint()..color = const Color(0xff102617),
          );
        }
      case SpaceEnemyKind.churuMech:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-36, -12, 72, 26),
            const Radius.circular(12),
          ),
          Paint()..color = flash ? Colors.white : const Color(0xffd63a42),
        );
        canvas.drawRect(
          const Rect.fromLTWH(-36, -2, 72, 6),
          Paint()..color = const Color(0xfff7cf63),
        );
        canvas.drawCircle(
          const Offset(0, -14),
          11,
          Paint()..color = const Color(0xff9cf6ff),
        );
      case SpaceEnemyKind.emperorWhiskers:
      default:
        final hull = flash ? Colors.white : const Color(0xff8e42d6);
        canvas.drawOval(
          const Rect.fromLTWH(-38, -10, 76, 28),
          Paint()..color = hull,
        );
        final crown = Path()
          ..moveTo(-18, -10)
          ..lineTo(-20, -24)
          ..lineTo(-7, -15)
          ..lineTo(0, -26)
          ..lineTo(7, -15)
          ..lineTo(20, -24)
          ..lineTo(18, -10)
          ..close();
        canvas.drawPath(crown, Paint()..color = const Color(0xffffd85c));
        for (final ex in [-10.0, 10.0]) {
          canvas.drawCircle(
            Offset(ex, 1),
            4,
            Paint()..color = const Color(0xffff527b),
          );
        }
    }
  }

  void _paintCoinDrops(Canvas canvas) {
    for (var i = 0; i < game.coinDrops.length; i++) {
      final c = game.coinDrops[i];
      final spin = reduceMotion
          ? 1.0
          : math.max(0.28, math.cos(game.time * 7.5 + i).abs());
      canvas.save();
      canvas.translate(c.x, c.y);
      canvas.scale(spin, 1.0);
      canvas.drawCircle(
        Offset.zero,
        9.5,
        Paint()..color = const Color(0xffffd347),
      );
      canvas.drawCircle(
        Offset.zero,
        9.5,
        Paint()
          ..color = const Color(0xfffff6ba)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
      canvas.drawCircle(
        Offset.zero,
        4.2,
        Paint()
          ..color = const Color(0xffd68e13)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
      canvas.restore();
    }
  }

  void _paintDrops(Canvas canvas) {
    for (final d in game.drops) {
      final (bg, fg, tag) = switch (d.type) {
        SpacePowerType.duo => (
          const Color(0xffff84c6),
          const Color(0xfffff2fa),
          '2×',
        ),
        SpacePowerType.spread => (
          const Color(0xffffb948),
          const Color(0xfffffae6),
          '3V',
        ),
        SpacePowerType.laser => (
          const Color(0xff3ce8b5),
          const Color(0xffe7fff7),
          'LZ',
        ),
        SpacePowerType.rapid => (
          const Color(0xff54d2ff),
          const Color(0xffeaf9ff),
          '++',
        ),
        SpacePowerType.shield => (
          const Color(0xff8e99ff),
          const Color(0xfff0f2ff),
          'ES',
        ),
      };
      canvas.save();
      canvas.translate(d.x, d.y);
      canvas.drawCircle(
        Offset.zero,
        13.5,
        Paint()..color = bg.withValues(alpha: .28),
      );
      canvas.drawCircle(Offset.zero, 10.5, Paint()..color = bg);
      canvas.drawCircle(
        Offset.zero,
        10.5,
        Paint()
          ..color = fg
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: tag,
          style: const TextStyle(
            color: Color(0xff141c38),
            fontSize: 9.5,
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
  }

  void _paintBullets(Canvas canvas) {
    for (final b in game.bullets) {
      final color = Color(b.colorHex);
      if (b.piercing) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(b.x, b.y), width: 5, height: 20),
            const Radius.circular(3),
          ),
          Paint()..color = color,
        );
      } else if (!b.fromPlayer && b.radius >= 5.2) {
        canvas.drawCircle(
          Offset(b.x, b.y),
          b.radius,
          Paint()..color = color,
        );
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(b.x, b.y),
              width: b.fromPlayer ? 4.4 : 5.2,
              height: b.fromPlayer ? 11 : 10,
            ),
            const Radius.circular(3),
          ),
          Paint()..color = color,
        );
      }
    }
  }

  void _paintShips(Canvas canvas) {
    if (game.duoActive) {
      _paintCatShip(
        canvas,
        x: game.partnerX,
        y: SpaceInvadersGame.playerY + 2,
        cat: game.partnerCat,
        outfit: game.partnerCat == SpaceCat.maru ? maruOutfit : ladyOutfit,
        scale: 0.88,
        hasShield: false,
      );
    }
    _paintCatShip(
      canvas,
      x: game.playerX,
      y: SpaceInvadersGame.playerY,
      cat: game.leadCat,
      outfit: game.leadCat == SpaceCat.maru ? maruOutfit : ladyOutfit,
      scale: 1.0,
      hasShield: game.shield,
    );
  }

  void _paintCatShip(
    Canvas canvas, {
    required double x,
    required double y,
    required SpaceCat cat,
    required CatOutfit outfit,
    required double scale,
    required bool hasShield,
  }) {
    final maru = cat == SpaceCat.maru;
    final hull = maru ? const Color(0xff67c9ff) : const Color(0xfff584ca);
    final fur = maru ? const Color(0xfff6cf94) : const Color(0xffefe6f5);
    final earInner = maru ? const Color(0xfff0948e) : const Color(0xfff29bbd);
    final santaHat = outfit.head == 'santa_hat';
    final otherHat = outfit.head != null && !santaHat;
    final santaBeard = outfit.eyes == 'santa_beard';

    canvas.save();
    canvas.translate(x, y);
    canvas.scale(scale);

    if (hasShield) {
      canvas.drawCircle(
        Offset.zero,
        24,
        Paint()
          ..color = const Color(0xff89e8ff).withValues(alpha: .2)
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        Offset.zero,
        24,
        Paint()
          ..color = const Color(0xff9cf2ff)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    final flameLen = reduceMotion ? 7.0 : 6.0 + math.sin(game.time * 28) * 3.0;
    canvas.drawPath(
      Path()
        ..moveTo(-5, 13)
        ..lineTo(0, 14 + flameLen)
        ..lineTo(5, 13)
        ..close(),
      Paint()..color = const Color(0xffffc857),
    );

    canvas.drawPath(
      Path()
        ..moveTo(0, -18)
        ..lineTo(18, 8)
        ..lineTo(13, 14)
        ..lineTo(-13, 14)
        ..lineTo(-18, 8)
        ..close(),
      Paint()..color = hull,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-10, -5, 20, 16),
        const Radius.circular(8),
      ),
      Paint()..color = const Color(0xff1e2d5c),
    );

    canvas.drawPath(
      Path()
        ..moveTo(-7, 2)
        ..lineTo(-8, -7)
        ..lineTo(-2, -3)
        ..lineTo(2, -3)
        ..lineTo(8, -7)
        ..lineTo(7, 2)
        ..close(),
      Paint()..color = fur,
    );
    canvas.drawCircle(const Offset(0, 2), 6.5, Paint()..color = fur);
    canvas.drawCircle(const Offset(-4, -3), 1.6, Paint()..color = earInner);
    canvas.drawCircle(const Offset(4, -3), 1.6, Paint()..color = earInner);

    if (santaHat) {
      canvas.drawPath(
        Path()
          ..moveTo(-5.5, -4)
          ..lineTo(0, -12.5)
          ..lineTo(5.5, -4)
          ..close(),
        Paint()..color = const Color(0xffd63a42),
      );
      canvas.drawRect(
        const Rect.fromLTWH(-6, -5, 12, 2.2),
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(const Offset(0, -13), 1.8, Paint()..color = Colors.white);
    } else if (otherHat) {
      canvas.drawCircle(
        const Offset(0, 1),
        8.6,
        Paint()
          ..color = const Color(0xff9ce9ff).withValues(alpha: .7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }

    if (santaBeard) {
      canvas.drawOval(
        const Rect.fromLTWH(-4.5, 3.8, 9, 5),
        Paint()..color = Colors.white,
      );
    }

    final eyePaint = Paint()..color = const Color(0xff1c2138);
    canvas.drawCircle(const Offset(-2.3, 1.8), 1.2, eyePaint);
    canvas.drawCircle(const Offset(2.3, 1.8), 1.2, eyePaint);

    canvas.restore();
  }

  void _paintParticles(Canvas canvas) {
    for (final p in game.particles) {
      final alpha = (p.life / p.maxLife).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(p.x, p.y),
        p.size * alpha,
        Paint()..color = Color(p.colorHex).withValues(alpha: alpha),
      );
    }
  }

  void _paintPopups(Canvas canvas) {
    for (final pop in game.popups) {
      final alpha = pop.life.clamp(0.0, 1.0);
      final tp = TextPainter(
        text: TextSpan(
          text: pop.text,
          style: TextStyle(
            color: Color(pop.colorHex).withValues(alpha: alpha),
            fontSize: 12,
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(pop.x - tp.width / 2, pop.y));
    }
  }

  void _paintWaveBanner(Canvas canvas) {
    final alpha = math.min(1.0, game.waveBannerTimer / 0.5);
    final tp = TextPainter(
      text: TextSpan(
        text: game.waveBannerText,
        style: TextStyle(
          color: const Color(0xffffe999).withValues(alpha: alpha),
          fontSize: 16,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.4,
        ),
      ),
      textAlign: TextAlign.center,
      maxLines: 2,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: SpaceInvadersGame.arenaWidth - 32);
    tp.paint(
      canvas,
      Offset(
        (SpaceInvadersGame.arenaWidth - tp.width) / 2,
        SpaceInvadersGame.arenaHeight * .45,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant SpaceInvadersPainter oldDelegate) => true;
}
