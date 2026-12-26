import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../cat_care.dart';
import '../sprite_cache.dart';
import 'art/space_foes_art.dart';
import 'art/space_ink.dart';
import 'art/space_shield_art.dart';
import 'art/space_ship_art.dart';
import 'art/space_shots_art.dart';
import 'art/space_world_art.dart';
import 'space_invaders_game.dart';

/// Puts the whole scene together. The drawings live in `art/`.
class SpaceInvadersPainter extends CustomPainter {
  SpaceInvadersPainter({
    required this.game,
    required this.maruOutfit,
    required this.ladyOutfit,
    required this.reduceMotion,
    super.repaint,
  });

  final SpaceInvadersGame game;
  final CatOutfit maruOutfit;
  final CatOutfit ladyOutfit;
  final bool reduceMotion;

  static const _w = SpaceInvadersGame.arenaWidth;
  static const _h = SpaceInvadersGame.arenaHeight;

  /// Boss drawings are about 105 wide: this leaves them near the 78 of their
  /// hit box, between a fifth and a quarter of the arena.
  static const bossScale = SpaceEnemy.bossScale;

  /// The partner flies a little smaller, so both ships fit side by side.
  static const partnerScale = .78;

  static final _sprites = SpriteCache(maxBytes: 40 << 20);

  /// Frees images and labels when the game closes.
  static void release() {
    _sprites.clear();
    SpaceWorldArt.forget();
    SpaceInk.forget();
  }

  /// Part of the arena's coordinates that [size] shows. The arena keeps its
  /// proportions and rests at the bottom; whatever is left over is sky.
  static Rect viewOf(Size size) {
    if (size.isEmpty) return const Rect.fromLTWH(0, 0, _w, _h);
    final scale = math.min(size.width / _w, size.height / _h);
    final width = size.width / scale, height = size.height / scale;
    return Rect.fromLTWH((_w - width) / 2, _h - height, width, height);
  }

  /// Stays at 0 with reduced motion, so decorations hold still.
  double get _t => reduceMotion ? 0 : game.time;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final view = viewOf(size);
    game.fadeOutY = math.min(-60, view.top - 30);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..scale(size.width / view.width)
      ..translate(-view.left, -view.top);
    _sprites.begin(canvas);
    if (!reduceMotion && game.shake > 0) {
      final force = game.shake * game.shake * 6;
      canvas.translate(
        math.sin(game.time * 71) * force,
        math.cos(game.time * 83) * force,
      );
    }
    final drift = reduceMotion ? 0.0 : (game.playerX / _w - .5) * 2;
    SpaceWorldArt.paint(canvas, game.level, _t, view, drift);

    if (game.bossIntro > 0) _bossShadow(canvas);
    _bunkers(canvas);
    _beam(canvas);
    _enemies(canvas);
    _bossFall(canvas);
    for (final (i, coin) in game.coinDrops.indexed) {
      SpaceShotsArt.coin(canvas, coin, _t, i);
    }
    for (final drop in game.drops) {
      SpaceShotsArt.power(canvas, drop, _t);
    }
    for (final bullet in game.bullets) {
      SpaceShotsArt.bullet(canvas, bullet, _t, fadeOutY: game.fadeOutY);
    }
    _ships(canvas);
    _rings(canvas);
    for (final particle in game.particles) {
      SpaceShotsArt.particle(canvas, particle);
    }
    if (game.pawTimer > 0) _cosmicPaw(canvas);
    _popups(canvas);
    if (game.hurtFlash > 0) _hurt(canvas, view);
    if (game.bossIntro > 0) _bossCard(canvas, view);
    if (game.bossRage > 0) _rageCard(canvas, view);
    if (game.waveBannerTimer > 0 && game.waveBannerText.isNotEmpty) {
      _waveBanner(canvas);
    }
    canvas.restore();
  }

  void _bunkers(Canvas canvas) {
    // Every three columns make an arch, which shares one generator.
    final arches = <int, List<SpaceBunkerBlock>>{};
    for (final b in game.bunkers) {
      (arches[(b.x - 76 + 52) ~/ 104] ??= []).add(b);
      SpaceShieldArt.block(canvas, b, _t);
    }
    for (final MapEntry(key: i, value: blocks) in arches.entries) {
      SpaceShieldArt.core(
        canvas,
        76 + i * 104,
        405,
        _t,
        blocks.any((b) => b.hp > 0),
      );
    }
  }

  /// A red edge, only where the fight is not happening.
  void _hurt(Canvas canvas, Rect view) {
    final k = game.hurtFlash / SpaceInvadersGame.hurtSeconds;
    canvas.drawRect(
      view.inflate(12),
      Paint()
        ..shader = RadialGradient(
          radius: .8,
          colors: [
            const Color(0x00ff2f55),
            const Color(0xffff2f55).withValues(alpha: .45 * k),
          ],
          stops: const [.6, 1],
        ).createShader(view.inflate(12)),
    );
  }

  void _enemies(Canvas canvas) {
    final entering = reduceMotion
        ? 0.0
        : game.enterTimer / SpaceInvadersGame.enterSeconds;
    for (final e in game.enemies) {
      if (e.isBoss) {
        _boss(canvas, e);
        continue;
      }
      var x = e.x, y = e.y;
      if (entering > 0) {
        // Each row swoops in from its own side, one after another.
        final delay = (e.x / _w) * .35;
        final k = ((1 - entering - delay) / .65).clamp(0.0, 1.0);
        final left = 1 - (1 - math.pow(1 - k, 3));
        final side = (e.y ~/ 36).isEven ? 1 : -1;
        x += side * 260 * left;
        y -= 150 * left + math.sin(k * math.pi) * 26;
      } else if (e.isFormation && !reduceMotion) {
        y += math.sin(game.time * 4.5 + e.baseX * .05) * 2;
      }
      canvas
        ..save()
        ..translate(x, y);
      if (e.flash > 0 && !reduceMotion) canvas.scale(1.14, .88);
      SpaceFoesArt.sprite(canvas, e, _t, _sprites);
      // Tough ones show what they have left.
      if (e.maxHp > 1 && e.hp < e.maxHp) _health(canvas, e);
      canvas.restore();
    }
  }

  void _health(Canvas canvas, SpaceEnemy e) {
    final left = -(e.maxHp - 1) * 3.0;
    for (var i = 0; i < e.maxHp; i++) {
      SpaceInk(canvas, weight: 1).box(
        Rect.fromCenter(center: Offset(left + i * 6, -19), width: 5, height: 3),
        1,
        i < e.hp ? const Color(0xff8df7a8) : const Color(0xff5a4a72),
      );
    }
  }

  void _boss(Canvas canvas, SpaceEnemy boss) {
    final arrival = game.bossArrival;
    if (game.bossIntro > 0 && arrival == 0) return;
    var at = Offset(boss.x, boss.y);
    var size = bossScale;
    if (game.bossIntro > 0) {
      if (reduceMotion) {
        at = const Offset(_w / 2, 82);
      } else if (boss.kind == SpaceEnemyKind.alienMothership) {
        size *= .15 + .85 * arrival;
      }
    }
    final angry = boss.hp <= boss.maxHp * .5;
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(size);
    if (!reduceMotion &&
        game.bossIntro > 0 &&
        boss.kind == SpaceEnemyKind.megaYarn) {
      canvas.rotate((1 - arrival) * -9);
    }
    if (boss.flash > 0 && !reduceMotion) canvas.scale(1.04, .96);
    final special = game.bossSpecialCharge;
    if (special > 0) {
      // Closes in on the boss: when it touches, the special attack comes out.
      canvas.drawCircle(
        Offset.zero,
        46 + 34 * (1 - special),
        Paint()
          ..color = const Color(0xffff5f7e).withValues(alpha: .75 * special)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
    final toPlayer = Offset(game.playerX - at.dx, 360);
    SpaceFoesArt.boss(
      canvas,
      boss.kind,
      t: _t,
      angry: angry,
      // Solid white on every hit would hide the boss under constant fire.
      flash: boss.flash > .09,
      rage: game.bossRage / SpaceInvadersGame.bossRageSeconds,
      charge: game.bossIntro > 0 || game.bossRage > 0
          ? 0
          : (1 - boss.bossFireTimer / .4).clamp(0.0, 1.0),
      look: toPlayer / toPlayer.distance * 2.4,
    );
    canvas.restore();
  }

  void _bossFall(Canvas canvas) {
    final fall = game.bossFall;
    if (fall == null) return;
    final k = 1 - fall.timer / SpaceBossFall.seconds;
    canvas
      ..save()
      ..translate(fall.x, fall.y)
      ..rotate(reduceMotion ? 0 : math.sin(game.time * 18) * .12 + k * .5)
      ..scale(bossScale * (1 - k * .35));
    SpaceFoesArt.boss(
      canvas,
      fall.kind,
      t: _t,
      angry: true,
      flash: !reduceMotion && (game.time * 9).floor().isEven,
    );
    canvas.restore();
  }

  void _beam(Canvas canvas) {
    final boss = game.activeBoss;
    if (boss == null || (game.beamWarn <= 0 && game.beamOn <= 0)) return;
    final on = game.beamOn > 0;
    final half = on ? 24.0 : 24 * (1 - game.beamWarn / 1.1) + 2;
    final path = Path()
      ..moveTo(boss.x - 8, boss.y + 18)
      ..lineTo(boss.x + 8, boss.y + 18)
      ..lineTo(game.beamX + half, _h)
      ..lineTo(game.beamX - half, _h)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = (on ? const Color(0xffc8ff8a) : const Color(0xffff6f91))
            .withValues(alpha: on ? .75 : .32),
    );
    if (on) {
      canvas.drawPath(
        Path()
          ..moveTo(boss.x - 3, boss.y + 18)
          ..lineTo(boss.x + 3, boss.y + 18)
          ..lineTo(game.beamX + 9, _h)
          ..lineTo(game.beamX - 9, _h)
          ..close(),
        Paint()..color = Colors.white70,
      );
    } else {
      SpaceInk(canvas).text(
        '¡Muévete!',
        Offset(game.beamX.clamp(50.0, _w - 50), 372),
        15,
        const Color(0xffffc0cf),
      );
    }
  }

  void _ships(Canvas canvas) {
    final joy = game.joy.clamp(0.0, 1.0);
    final alarmed = game.bossIntro > 0 && game.bossArrival < 1;
    void ship(SpaceCat cat, double x, double y, double size, bool lead) {
      // Blinks after a hit; with reduced motion it just closes its eyes.
      if (game.blinking && !reduceMotion && (game.time * 11).floor().isEven) {
        return;
      }
      canvas
        ..save()
        ..translate(
          x,
          y + (reduceMotion ? 0 : math.sin(game.time * 3 + x * .01)),
        )
        ..scale(size);
      SpaceShipArt.paint(
        canvas,
        cat,
        cat == SpaceCat.maru ? maruOutfit : ladyOutfit,
        t: _t,
        lean: reduceMotion ? 0 : game.lean,
        joy: joy,
        muzzle: game.muzzle,
        worried: game.blinking,
        damaged: lead && game.lives == 1,
        shield: lead && game.shield,
        sprites: _sprites,
      );
      canvas.restore();
      if (game.muzzle > 0 && !reduceMotion) {
        SpaceShotsArt.muzzle(
          canvas,
          Offset(x, y - 30),
          game.muzzle / .09,
          cat == SpaceCat.maru
              ? const Color(0xff7deaff)
              : const Color(0xffff8fd2),
        );
      }
      if (alarmed) {
        SpaceInk(canvas).text(
          '!',
          Offset(x + (x > _w / 2 ? -38 : 38), y - 26),
          24,
          const Color(0xffffe28a),
        );
      }
    }

    if (game.duoActive) {
      ship(
        game.partnerCat,
        game.partnerX,
        SpaceInvadersGame.playerY + 2,
        partnerScale,
        false,
      );
    }
    ship(game.leadCat, game.playerX, SpaceInvadersGame.playerY, 1, true);
  }

  void _rings(Canvas canvas) {
    for (final ring in game.rings) {
      final k = 1 - ring.life / ring.maxLife;
      final grow = reduceMotion ? .6 : 1 - (1 - k) * (1 - k);
      canvas.drawCircle(
        Offset(ring.x, ring.y),
        ring.reach * grow,
        Paint()
          ..color = Color(ring.colorHex).withValues(alpha: .8 * (1 - k))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1 + 6 * (1 - k),
      );
    }
  }

  void _cosmicPaw(Canvas canvas) {
    final k = 1 - game.pawTimer / SpaceInvadersGame.pawSeconds;
    final maru = game.leadCat == SpaceCat.maru;
    final fur = maru ? const Color(0xff6f6656) : const Color(0xfffff8f0);
    final pads = maru ? const Color(0xff2e2723) : const Color(0xffff9dbd);
    final ink = SpaceInk(canvas, weight: 3);
    // Up and across in the first half, then it fades with its scratches.
    final reach = reduceMotion
        ? .6
        : Curves.easeOutCubic.transform((k / .5).clamp(0, 1));
    final fade = ((1 - k) / .45).clamp(0.0, 1.0);
    for (var i = 0; i < 4; i++) {
      final x = 66.0 + i * 62;
      final end = Offset(x + 70 * reach, 380 - 340 * reach);
      canvas.drawPath(
        Path()
          ..moveTo(x - 12, 392)
          ..quadraticBezierTo(x + 4, 220, end.dx, end.dy)
          ..quadraticBezierTo(x + 26, 230, x - 12, 392)
          ..close(),
        Paint()..color = const Color(0xfffff2b8).withValues(alpha: .9 * fade),
      );
    }
    if (k > .62) return;
    canvas
      ..save()
      ..translate(96 + 130 * reach, 470 - 330 * reach)
      ..rotate(.3 * reach);
    ink.box(const Rect.fromLTWH(-34, 10, 68, 520), 30, fur);
    if (maru) {
      for (var i = 0; i < 6; i++) {
        ink.box(
          Rect.fromLTWH(-34, 66 + i * 44, 68, 15),
          6,
          const Color(0xff3a322b),
          outline: false,
        );
      }
    }
    for (final (x, y) in const [
      (-40.0, -16.0),
      (-15.0, -36.0),
      (15.0, -36.0),
      (40.0, -16.0),
    ]) {
      ink
        ..poly([
          Offset(x - 5, y - 14),
          Offset(x + 5, y - 14),
          Offset(x, y - 34),
        ], Colors.white)
        ..dot(Offset(x, y), 19, fur);
    }
    ink
      ..oval(const Rect.fromLTWH(-48, -30, 96, 78), fur)
      ..paw(const Offset(0, 0), 32, pads);
    canvas.restore();
  }

  void _popups(Canvas canvas) {
    final ink = SpaceInk(canvas);
    for (final pop in game.popups) {
      ink.text(
        pop.text,
        Offset(pop.x.clamp(40.0, _w - 40), pop.y),
        pop.size,
        Color(pop.colorHex),
        alpha: pop.life.clamp(0.0, 1.0),
      );
    }
  }

  /// While the alarm sounds, something big crosses the back of the arena.
  void _bossShadow(Canvas canvas) {
    final boss = game.activeBoss;
    final p = game.bossIntroProgress;
    if (boss == null || game.bossArrival > 0) return;
    final k = p / .32;
    final x = reduceMotion ? _w / 2 : _w * (1.25 - 1.5 * k);
    canvas
      ..save()
      ..translate(x, 140)
      ..scale(2);
    const bounds = Rect.fromLTRB(-90, -90, 90, 90);
    _sprites.paint(canvas, ('shadow', boss.kind), bounds, (c) {
      c.saveLayer(
        bounds,
        Paint()
          ..colorFilter = ColorFilter.mode(
            const Color(0xff120a22).withValues(alpha: .62),
            BlendMode.srcIn,
          ),
      );
      SpaceFoesArt.boss(c, boss.kind, t: 0, angry: false);
      c.restore();
    }, maxScale: 3);
    canvas.restore();
  }

  static String _nickname(SpaceEnemyKind kind) => switch (kind) {
    SpaceEnemyKind.megaYarn => 'Nadie lo ha desenredado',
    SpaceEnemyKind.cyberFish => 'El que se comió al gato',
    SpaceEnemyKind.alienMothership => 'Vino por tus croquetas',
    SpaceEnemyKind.churuMech => 'Reparte churu a cañonazos',
    _ => 'Dueño de todos los sillones',
  };

  void _bossCard(Canvas canvas, Rect view) {
    final boss = game.activeBoss;
    if (boss == null) return;
    final p = game.bossIntroProgress;
    final ink = SpaceInk(canvas);
    final pulse = reduceMotion ? .5 : .5 + .5 * math.sin(game.time * 11);
    if (game.bossArrival < 1) {
      canvas.drawRect(
        view.inflate(12),
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0x00ff2f55),
              const Color(0xffff2f55).withValues(alpha: .18 + .3 * pulse),
            ],
            stops: const [.55, 1],
          ).createShader(view.inflate(12)),
      );
    }
    if (game.bossArrival == 0) {
      final open = reduceMotion ? 1.0 : (p / .06).clamp(0.0, 1.0);
      for (final y in [238.0, 312.0]) {
        _hazard(canvas, view, y, 14 * open, y < 260 ? 1 : -1);
      }
      canvas.drawRect(
        Rect.fromLTRB(
          view.left - 12,
          275 - 30 * open,
          view.right + 12,
          275 + 30 * open,
        ),
        Paint()..color = const Color(0xdd2b1d3f),
      );
      if (open == 1) {
        ink.text(
          '¡Jefe a la vista!',
          const Offset(_w / 2, 275),
          28 + pulse * 2,
          const Color(0xffff8ba0),
        );
      }
      return;
    }
    if (game.bossArrival < 1) return;
    // Name card, once the boss is in place.
    final k = ((p - .68) / .32).clamp(0.0, 1.0);
    final slide = reduceMotion
        ? 0.0
        : k < .25
        ? 1 - Curves.easeOutBack.transform(k / .25)
        : k > .88
        ? -(k - .88) / .12
        : 0.0;
    canvas
      ..save()
      ..translate(slide * 840, 0);
    ink.poly(const [
      Offset(-230, 221.5),
      Offset(590, 184.5),
      Offset(590, 278.5),
      Offset(-230, 315.5),
    ], const Color(0xffc22d63));
    ink.poly(
      const [
        Offset(-230, 229.5),
        Offset(590, 192.5),
        Offset(590, 198.5),
        Offset(-230, 235.5),
      ],
      const Color(0xffffd34d),
      outline: false,
    );
    canvas
      ..translate(_w / 2, 250)
      ..rotate(-.043);
    ink
      ..text(game.levelDef.bossName, const Offset(0, -8), 27, Colors.white)
      ..text(
        _nickname(boss.kind),
        const Offset(0, 24),
        15,
        const Color(0xffffe28a),
      );
    canvas.restore();
  }

  void _hazard(
    Canvas canvas,
    Rect view,
    double y,
    double height,
    int direction,
  ) {
    if (height <= 0) return;
    final rect = Rect.fromCenter(
      center: Offset(_w / 2, y),
      width: view.width + 24,
      height: height,
    );
    canvas
      ..save()
      ..clipRect(rect)
      ..drawRect(rect, Paint()..color = const Color(0xffffd34d));
    final shift = reduceMotion ? 0.0 : (game.time * 60 * direction) % 36;
    for (var x = view.left - 72; x < view.right + 72; x += 36) {
      canvas.drawPath(
        Path()..addPolygon([
          Offset(x + shift, rect.bottom),
          Offset(x + shift + 18, rect.bottom),
          Offset(x + shift + 32, rect.top),
          Offset(x + shift + 14, rect.top),
        ], true),
        Paint()..color = SpaceInk.plum,
      );
    }
    canvas.restore();
  }

  void _rageCard(Canvas canvas, Rect view) {
    final k = 1 - game.bossRage / SpaceInvadersGame.bossRageSeconds;
    canvas.drawRect(
      view.inflate(12),
      Paint()..color = const Color(0xffff2f55).withValues(alpha: .24 * (1 - k)),
    );
    final pop = reduceMotion
        ? 1.0
        : Curves.easeOutBack.transform((k / .3).clamp(0, 1));
    SpaceInk(canvas).text(
      '¡Se enojó!',
      const Offset(_w / 2, 200),
      34 * pop + 1,
      const Color(0xffff8ba0),
      alpha: ((1 - k) / .25).clamp(0, 1),
    );
  }

  void _waveBanner(Canvas canvas) {
    final left = game.waveBannerTimer;
    final pop = reduceMotion
        ? 1.0
        : .8 + .2 * Curves.easeOutBack.transform(((2 - left) / .3).clamp(0, 1));
    SpaceInk(canvas).text(
      game.waveBannerText,
      const Offset(_w / 2, _h * .52),
      24 * pop,
      const Color(0xffffe28a),
      alpha: (left / .5).clamp(0, 1),
    );
  }

  /// The game itself changes without a new painter: [repaint] says when.
  @override
  bool shouldRepaint(covariant SpaceInvadersPainter old) =>
      old.game != game ||
      old.maruOutfit != maruOutfit ||
      old.ladyOutfit != ladyOutfit ||
      old.reduceMotion != reduceMotion;
}

/// Portrait of a boss for the level menu.
class SpaceBossPortrait extends CustomPainter {
  const SpaceBossPortrait(this.kind);
  final SpaceEnemyKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..translate(size.width / 2, size.height * .56)
      ..scale(size.height / 112);
    SpaceFoesArt.boss(canvas, kind, t: 0, angry: false);
  }

  @override
  bool shouldRepaint(SpaceBossPortrait old) => old.kind != kind;
}
