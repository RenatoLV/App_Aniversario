// Ground shadows remain fixed while the cutout character bobs above them.
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import '../house_day_cycle.dart';
import '../patio_weather.dart';
import '../text_cache.dart';
import 'mz_catalog.dart';
import 'mz_simulation.dart';
import 'mz_scenery.dart';
import 'mz_models.dart';
import 'mz_character_art.dart';
import 'mz_visual_feedback.dart';
import 'mz_art_style.dart';
import 'mz_combat_art.dart';
import 'mz_threat_feedback.dart';
import 'mz_threat_art.dart';

const mzInk = MzArt.ink;
const mzPalette = MzArt.accents;

/// Tactile target is at least 48 logical pixels across; closest pickup wins.
MzPickup? mzPickupAt(MzSimulation sim, Size size, Offset pointer) {
  final g = MzBoardGeometry(size), radius = math.max(24, g.cw * .25);
  MzPickup? nearest;
  var distance = double.infinity;
  for (final p in sim.pickups.reversed) {
    final d =
        (g.point(p.row, p.x).translate(0, -g.ch * .14) - pointer).distance;
    if (d <= radius && d < distance) {
      nearest = p;
      distance = d;
    }
  }
  return nearest;
}

class MzBoardGeometry {
  MzBoardGeometry(Size size) : board = _place(size);

  /// Upright there is less house and the tiles stay close to square: stretched
  /// ones left tiny cats in the middle of a lot of grass.
  static Rect _place(Size size) {
    final tall = size.height > size.width;
    final width = size.width * (tall ? .865 : .83),
        room = size.height * .775,
        height = math.min(room, width / 9 * 5 * 1.7);
    return Rect.fromLTWH(
      size.width * (tall ? .115 : .125),
      size.height * .145 + (room - height) * .5,
      width,
      height,
    );
  }

  final Rect board;
  double get cw => board.width / 9;
  double get ch => board.height / 5;
  Offset point(int row, double x) =>
      Offset(board.left + x * cw, board.top + (row + .5) * ch);
  (int, int)? cell(Offset p) {
    if (!board.contains(p)) return null;
    return (
      ((p.dy - board.top) / ch).floor().clamp(0, 4),
      ((p.dx - board.left) / cw).floor().clamp(0, 8),
    );
  }
}

void mzText(
  Canvas c,
  String text,
  Offset p,
  double size,
  Color color, {
  FontWeight weight = FontWeight.w800,
}) {
  final painter = textCache.get(
    ('mz', text, size, weight, color),
    () => TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: 'Nunito',
        fontSize: size,
        fontWeight: weight,
        color: color,
      ),
    ),
  );
  painter.paint(c, p - Offset(painter.width / 2, painter.height / 2));
}

Paint mzLitPaint(Color color, Rect bounds) {
  if (bounds.shortestSide < 16 || color.a < .99) return Paint()..color = color;
  return Paint()
    ..shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color.lerp(color, Colors.white, .16)!,
        color,
        Color.lerp(color, const Color(0xff273325), .17)!,
      ],
      stops: const [0, .55, 1],
    ).createShader(bounds);
}

void mzShape(Canvas c, Path p, Color color, [double stroke = 3.5]) {
  c.drawPath(p, mzLitPaint(color, p.getBounds()));
  c.drawPath(
    p,
    Paint()
      ..color = mzInk
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round,
  );
}

void mzOval(Canvas c, Rect r, Color color, [double stroke = 3.5]) {
  c.drawOval(r, stroke > 0 ? mzLitPaint(color, r) : (Paint()..color = color));
  if (stroke > 0) {
    c.drawOval(
      r,
      Paint()
        ..color = mzInk
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
  }
}

void mzBox(Canvas c, Rect r, Color color, [double radius = 8]) {
  c.drawRRect(
    RRect.fromRectAndRadius(r, Radius.circular(radius)),
    mzLitPaint(color, r),
  );
  c.drawRRect(
    RRect.fromRectAndRadius(r, Radius.circular(radius)),
    Paint()
      ..color = mzInk
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5,
  );
}

/// Shared artwork facade used by battlefield, cards, previews and almanac.
void mzDrawCat(
  Canvas canvas,
  Offset center,
  double size, {
  MzCat? cat,
  MzEnemy? enemy,
  double phase = 0,
  bool armor = false,
  bool armed = false,
  double attack = 0,
  double hurt = 0,
  double prepare = 0,
  double performance = 0,
  double power = 0,
  double wear = 0,
  bool walking = true,
}) => mzPaintCharacter(
  canvas,
  center,
  size,
  cat: cat,
  enemy: enemy,
  phase: phase,
  armor: armor,
  armed: armed,
  attack: attack,
  hurt: hurt,
  prepare: prepare,
  performance: performance,
  power: power,
  wear: wear,
  walking: walking,
);

class MzCatPortrait extends StatelessWidget {
  const MzCatPortrait(this.cat, {super.key, this.size = 64});
  final MzCat cat;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(painter: _Portrait(cat)),
  );
}

class _Portrait extends CustomPainter {
  _Portrait(this.cat);
  final MzCat cat;
  @override
  void paint(Canvas c, Size s) => mzDrawCat(
    c,
    Offset(s.width / 2, s.height * .67),
    s.width * .78,
    cat: cat,
    armed: true,
  );
  @override
  bool shouldRepaint(_Portrait oldDelegate) => cat != oldDelegate.cat;
}

/// The first garden is the patio of the house: a hint of its hour and sky.
/// Faint on purpose, so that tiles and cats read the same all day.
Color? mzPatioLight(MzWorld world, HouseLight light, PatioSky? sky) {
  if (world != MzWorld.patio) return null;
  final hour = light.night > .02
      ? Color.lerp(
          const Color(0x00ff9d5c),
          const Color(0x2e1b2a66),
          light.night,
        )!
      : const Color(0x001b2a66);
  final warm = const Color(0xffff9d5c).withValues(alpha: .13 * light.warmth);
  final weather = switch (sky) {
    PatioSky.cloudy || PatioSky.fog => const Color(0x12607a88),
    PatioSky.rain || PatioSky.storm => const Color(0x1e3f5a78),
    PatioSky.snow => const Color(0x1affffff),
    _ => const Color(0x00000000),
  };
  final mixed = Color.alphaBlend(weather, Color.alphaBlend(warm, hour));
  return mixed.a < .01 ? null : mixed;
}

class MzBoardPainter extends CustomPainter {
  MzBoardPainter(
    this.sim, {
    this.selected,
    this.focusCell,
    this.reducedMotion = false,
    this.scenery,
    this.visuals,
    this.threats,
    this.enhancedPowers = true,
    this.secondStagePowers = true,
    this.finalDefenderPowers = true,
    this.refinedBoss = true,
    this.light,
    super.repaint,
  });
  final MzSimulation sim;
  final MzCat? selected;
  final (int, int)? focusCell;
  final bool reducedMotion;

  /// Render comparison switch; gameplay always uses the improved presentation.
  final bool enhancedPowers;
  final bool secondStagePowers;
  final bool finalDefenderPowers;
  final bool refinedBoss;

  /// The hour and the weather outside, over the ground and under everyone.
  final Color? light;
  final MzSceneryCache? scenery;
  final MzVisualFeedback? visuals;
  final MzThreatFeedback? threats;
  @override
  SemanticsBuilderCallback? get semanticsBuilder => threats == null
      ? null
      : (size) {
          final alert = threats!.announcement(sim.time);
          final label =
              alert ??
              (threats!.hasBoss
                  ? '${threats!.bossName}: ${threats!.bossHp.ceil()} de ${threats!.bossMaximum.ceil()} de vida'
                  : null);
          if (label == null || sim.ended) return [];
          final board = MzBoardGeometry(size).board;
          return [
            CustomPainterSemantics(
              rect: Rect.fromLTWH(board.left, 0, board.width, board.top),
              properties: SemanticsProperties(
                label: label,
                textDirection: TextDirection.ltr,
                liveRegion: alert != null,
              ),
            ),
          ];
        };
  @override
  bool shouldRebuildSemantics(MzBoardPainter oldDelegate) {
    // What is announced: warnings and the health of the boss.
    final said = threats == null
        ? null
        : (threats!.announcement(sim.time), threats!.bossHp.ceil(), sim.ended);
    if (said == _said[sim]) return false;
    _said[sim] = said;
    return true;
  }

  static final _said = Expando<Object>();
  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.clipRect(Offset.zero & size);
    final g = MzBoardGeometry(size), b = g.board;
    scenery?.actors.begin(c);
    if (scenery != null) {
      scenery!.background(c, size, b, sim.level.world.index);
    } else {
      mzPaintGarden(c, size, b, sim.level.world.index);
      if (sim.level.world == MzWorld.patio) {
        mzDrawGrass(c, b);
      } else {
        mzPaintWorldGround(c, b, sim.level.world.index);
      }
      mzPaintTiles(c, b, sim.level.world.index);
      mzPaintAmbientLight(c, size, b, sim.level.world.index);
    }
    // Hedges frame the garden behind incoming units, including the large boss.
    if (scenery != null) {
      scenery!.foreground(c, size, b, sim.level.world.index);
    } else if (sim.level.world == MzWorld.patio) {
      mzPaintHedges(c, size, b);
    }
    for (var r = 0; r < 5; r++) {
      for (var col = 0; col < 9; col++) {
        final rect = Rect.fromLTWH(
          b.left + col * g.cw,
          b.top + r * g.ch,
          g.cw,
          g.ch,
        );
        final terrain = sim.level.world;
        var ground = terrain == MzWorld.egypt || terrain == MzWorld.west
            ? const Color(0xffdcc28b)
            : terrain == MzWorld.pirates
            ? const Color(0xffbd9567)
            : terrain == MzWorld.future
            ? const Color(0xff566a7b)
            : const Color(0xff429939);
        if ((r + col).isOdd) ground = Color.lerp(ground, Colors.white, .065)!;
        if (!sim.level.rows.contains(r)) ground = const Color(0xff9aaf7f);
        if (!sim.level.rows.contains(r)) {
          c.drawRect(rect, Paint()..color = ground);
        }
        if (sim.water(r, col)) {
          c.drawRect(rect, Paint()..color = const Color(0xff5b9faf));
          for (var i = 0; i < 3; i++) {
            final y = rect.top + (i + .5) * rect.height / 3;
            c.drawPath(
              Path()
                ..moveTo(rect.left + 5, y)
                ..quadraticBezierTo(rect.center.dx, y + 5, rect.right - 5, y),
              Paint()
                ..color = const Color(0xffb4e2df)
                ..strokeWidth = 2
                ..style = PaintingStyle.stroke,
            );
          }
        } else if (sim.bridges.contains(r * 9 + col)) {
          for (var i = 0; i < 5; i++) {
            final y = rect.top + i * rect.height / 5;
            c.drawRect(
              Rect.fromLTWH(
                rect.left + 3,
                y + 1,
                rect.width - 6,
                rect.height / 5 - 2,
              ),
              Paint()..color = const Color(0xffe5c397),
            );
          }
        }
        if (col == sim.rail) {
          for (final x in [rect.left + g.cw * .2, rect.right - g.cw * .2]) {
            c.drawLine(
              Offset(x, rect.top),
              Offset(x, rect.bottom),
              Paint()
                ..color = const Color(0xff7b7063)
                ..strokeWidth = 3,
            );
          }
          if (sim.carts.contains(r * 9 + col)) {
            _mineCart(c, rect);
          }
        }
        final node = sim.node(r, col);
        if (node >= 0) {
          final color = const [
            Color(0xff8de2d5),
            Color(0xffffd675),
            Color(0xffd7a8f4),
          ][node];
          c.drawRRect(
            RRect.fromRectAndRadius(rect.deflate(5), const Radius.circular(5)),
            Paint()..color = color.withValues(alpha: .22),
          );
          final center = rect.center, radius = g.cw * .13;
          final stroke = Paint()
            ..color = color
            ..strokeWidth = 2
            ..style = PaintingStyle.stroke;
          if (node == 0) {
            c.drawCircle(center, radius, stroke);
          } else {
            final mark = Path()..moveTo(center.dx, center.dy - radius);
            if (node == 1) {
              mark
                ..lineTo(center.dx + radius, center.dy + radius)
                ..lineTo(center.dx - radius, center.dy + radius);
            } else {
              mark
                ..lineTo(center.dx + radius, center.dy)
                ..lineTo(center.dx, center.dy + radius)
                ..lineTo(center.dx - radius, center.dy);
            }
            mark.close();
            c.drawPath(mark, stroke);
          }
        }
        if (sim.tombs.containsKey(r * 9 + col)) {
          final side = math.min(g.cw, g.ch) * .84;
          final stone = Rect.fromCenter(
            center: rect.center,
            width: side,
            height: side,
          );
          final life = sim.tombs[r * 9 + col]! / MzSimulation.tombHealth;
          mzPaintTomb(c, stone, cracks: ((1 - life) * 4).ceil().clamp(0, 3));
          if (life < 1) {
            _health(
              c,
              stone.bottomCenter.translate(0, 1),
              side * .7,
              life,
              true,
            );
          }
        }
      }
      final moving = sim.roombaX[r] >= -.8 && sim.roombaX[r] < 11;
      if (sim.roombas[r] || (sim.roombaX[r] >= -.8 && sim.roombaX[r] < 11)) {
        final aisle = MzServiceAisle(b);
        _roomba(
          c,
          aisle.robotPosition(r, moving ? sim.roombaX[r] : null),
          aisle.robotSize,
        );
      }
    }
    if (light != null) c.drawRect(Offset.zero & size, Paint()..color = light!);
    if (focusCell != null) {
      final (r, col) = focusCell!;
      final rect = Rect.fromLTWH(
        b.left + col * g.cw,
        b.top + r * g.ch,
        g.cw,
        g.ch,
      );
      final valid =
          sim.validCell(r, col) &&
          (selected == null || sim.placementProblem(selected!, r, col) == null);
      c.drawRRect(
        RRect.fromRectAndRadius(rect.deflate(2), const Radius.circular(6)),
        Paint()
          ..color = valid ? const Color(0x557eebaa) : const Color(0x66d56657),
      );
      c.drawRRect(
        RRect.fromRectAndRadius(rect.deflate(3), const Radius.circular(6)),
        Paint()
          ..color = valid ? const Color(0xffe5f8bf) : const Color(0xffffd2aa)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      if (!valid) {
        final p = rect.bottomRight - Offset(g.cw * .17, g.ch * .17),
            d = math.min(g.cw, g.ch) * .07;
        c.drawPath(
          Path()
            ..moveTo(p.dx - d, p.dy - d)
            ..lineTo(p.dx + d, p.dy + d)
            ..moveTo(p.dx + d, p.dy - d)
            ..lineTo(p.dx - d, p.dy + d),
          Paint()
            ..color = MzArt.paper
            ..strokeWidth = 3
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round,
        );
      }
      if (selected != null && valid) {
        c.saveLayer(rect, Paint()..color = const Color(0x66ffffff));
        mzDrawCat(
          c,
          g.point(r, col + .5),
          math.min(g.cw * .9, g.ch * .9),
          cat: selected,
        );
        c.restore();
      }
    }
    final phase = reducedMotion ? 0.0 : sim.time;
    if (threats != null) {
      mzPaintThreatGround(
        c,
        b,
        threats!,
        sim.time,
        reducedMotion,
        refinedBoss: refinedBoss,
      );
    }
    final entities =
        <(int, double, MzDefender?, MzInvader?, MzVisualEvent?)>[
          for (final d in sim.defenders) (d.row, d.col + .5, d, null, null),
          for (final e in sim.invaders) (e.row, e.x, null, e, null),
          if (!reducedMotion && visuals != null)
            for (final e in visuals!.events.where((e) => e.type == 'defeat'))
              (e.row, e.x, null, null, e),
        ]..sort((a, b) {
          final row = a.$1.compareTo(b.$1);
          return row == 0 ? a.$2.compareTo(b.$2) : row;
        });
    for (final entity in entities) {
      if (entity.$5 != null) {
        mzPaintDefeatedCutout(
          c,
          entity.$5!,
          sim.time,
          g.cw,
          g.ch,
          g.point(entity.$1, entity.$2),
          refinedBoss: refinedBoss,
        );
        continue;
      }
      final d = entity.$3;
      if (d != null) {
        final pos = g.point(d.row, d.col + .5);
        var energy = enhancedPowers ? visuals?.power(d.id, sim.time) ?? 0 : 0.0;
        final copy = secondStagePowers
            ? visuals?.copyPulse(d.id, sim.time) ?? 0
            : 0.0;
        if (secondStagePowers && d.kind == MzCat.launcher && d.burstLeft > 0) {
          energy = math.max(energy, .8);
        }
        energy = math.max(energy, copy);
        if (energy > 0) {
          mzPaintTunaAura(
            c,
            pos,
            d.kind,
            energy,
            g.cw,
            g.ch,
            reducedMotion: reducedMotion,
            secondStage: secondStagePowers,
            protected: d.armor > 0,
          );
        }
        _actor(
          c,
          pos,
          // It sprouts from the ground.
          _size(g) *
              (reducedMotion || d.age >= .34
                  ? 1
                  : Curves.easeOutBack.transform(
                      (.25 + d.age / .34 * .75).clamp(0.0, 1.0),
                    )),
          cat: d.kind,
          phase: reducedMotion ? 0 : phase + d.id * .31,
          attack: reducedMotion ? 0 : visuals?.attack(d.id, sim.time) ?? 0,
          hurt: reducedMotion ? 0 : visuals?.hurt(d.id, sim.time) ?? 0,
          prepare: reducedMotion ? 0 : visuals?.prepare(d, sim) ?? 0,
          power: reducedMotion ? 0 : energy,
          armor: d.armor > 0,
          armed: d.armed,
          wear: d.kind == MzCat.barrier ? 1 - d.hp / mzCats[d.kind]!.hp : 0,
        );
        if (d.hp < mzCats[d.kind]!.hp || d.armor > 0) {
          _health(
            c,
            pos.translate(0, -g.ch * .47),
            g.cw * .6,
            d.hp / mzCats[d.kind]!.hp,
            d.armor > 0,
          );
        }
      } else {
        final e = entity.$4!;
        final pos = g.point(e.row, reducedMotion ? e.x : e.shownX(sim.time));
        if (e.kind == MzEnemy.boss) {
          _actor(
            c,
            pos,
            _size(g, MzEnemy.boss),
            enemy: MzEnemy.boss,
            phase: reducedMotion ? 0 : phase,
            performance: reducedMotion
                ? 0
                : visuals?.performance(e.id, sim.time) ?? 0,
            hurt: reducedMotion ? 0 : visuals?.hurt(e.id, sim.time) ?? 0,
          );
          // Its bar is the one on top of the garden: one is enough.
          if (threats == null) {
            _health(
              c,
              pos.translate(0, -g.ch * .8),
              g.cw * 1.5,
              e.hp / e.kind.health,
              false,
            );
          }
        } else {
          _actor(
            c,
            pos,
            _size(g, e.kind) *
                (e.kind == MzEnemy.giant && sim.level.chief ? 1.14 : 1),
            enemy: e.kind,
            performance: reducedMotion || e.still(sim.time)
                ? 0
                : visuals?.performance(e.id, sim.time) ?? 0,
            phase: reducedMotion || e.still(sim.time) ? 0 : phase + e.id * .31,
            attack: reducedMotion
                ? 0
                : e.kind == MzEnemy.giant
                ? _club(e)
                : visuals?.attack(e.id, sim.time) ?? 0,
            hurt: reducedMotion ? 0 : visuals?.hurt(e.id, sim.time) ?? 0,
            armed: !e.thrown,
            walking: !e.still(sim.time) && (visuals?.walking(e.id) ?? true),
            armor: e.armor > 0,
          );
          if (e.kind == MzEnemy.giant && e.hp < e.kind.health) {
            _health(
              c,
              pos.translate(0, -_size(g, e.kind) * .82),
              g.cw * .9,
              e.hp / e.kind.health,
              false,
            );
          }
        }
        if (e.shiny) {
          final glow = pos.translate(g.cw * .3, -_size(g, e.kind) * .62);
          c.drawCircle(
            glow,
            g.cw * .17,
            Paint()..color = const Color(0x55d3ff98),
          );
          mzPaintTunaCan(c, glow, g.cw * .24);
        }
        if (enhancedPowers && e.frozenUntil > sim.time) {
          mzPaintFrozenCrown(c, pos, g.cw, g.ch);
        } else if (e.slowUntil > sim.time || e.frozenUntil > sim.time) {
          // Frost around the feet, so the zombie stays recognizable.
          c.drawOval(
            Rect.fromCenter(
              center: pos.translate(0, _size(g, e.kind) * .17),
              width: g.cw * .8,
              height: g.cw * .26,
            ),
            Paint()..color = const Color(0x8a9cecff),
          );
        }
        if (e.captive != null) {
          mzText(
            c,
            '¡Miau!',
            pos.translate(0, -g.ch * .45),
            g.cw * .15,
            Colors.white,
          );
        }
      }
    }
    for (final p in sim.projectiles) {
      final pos = g
          .point(p.row, p.x)
          .translate(0, p.arc ? -g.ch * .25 : -g.ch * .07);
      if (!reducedMotion && visuals != null) {
        mzPaintProjectileTrail(
          c,
          p,
          visuals!,
          sim.time,
          g.cw,
          g.ch,
          g.point,
          enhancedPowers: enhancedPowers,
          secondStage: secondStagePowers,
          finalDefenders: finalDefenderPowers,
        );
      }
      _projectile(c, pos, math.min(g.cw * .135, g.ch * .17), p);
    }
    for (final w in sim.warnings) {
      final pos = g.point(w.row, w.col + .5);
      if (w.type == 'sand') {
        mzPaintSandstorm(
          c,
          b,
          pos,
          g.cw,
          g.ch,
          1 - ((w.at - sim.time) / 4).clamp(0.0, 1.0),
          reducedMotion ? 0 : sim.time,
        );
        continue;
      }
      if (w.type == 'moon') {
        _moonGlow(c, pos, g, 1 - ((w.at - sim.time) / 4).clamp(0.0, 1.0));
        continue;
      }
      // A sight that closes in on the tile about to be hit.
      final pulse = reducedMotion ? .5 : (sim.time * 2) % 1;
      final spot = Rect.fromCenter(
        center: pos,
        width: g.cw * .92,
        height: g.ch * .8,
      );
      c.drawOval(spot, Paint()..color = const Color(0x66d8322a));
      for (final (rect, width) in [
        (spot, 3.0),
        (spot.inflate(g.cw * .22 * (1 - pulse)), 2.0),
      ]) {
        c.drawOval(
          rect,
          Paint()
            ..color = const Color(0xffff5a4a)
            ..style = PaintingStyle.stroke
            ..strokeWidth = width,
        );
      }
      mzText(c, '!', pos, math.min(g.cw, g.ch) * .7, Colors.white);
    }
    // Continuous lasers emit several short-lived effects; paint one per lane.
    final beams = <int, MzEffect>{};
    for (final f in sim.effects) {
      if (f.type == 'laser' &&
          (beams[f.row] == null || f.x < beams[f.row]!.x)) {
        beams[f.row] = f;
      }
    }
    for (final f in beams.values) {
      double? powerX;
      if (enhancedPowers) {
        for (final d in sim.defenders) {
          if (d.kind != MzCat.laser ||
              d.row != f.row ||
              d.powerUntil <= sim.time) {
            continue;
          }
          final x = d.col + .8;
          if (sim.effects.any(
            (e) => e.type == 'laser' && e.row == d.row && (e.x - x).abs() < .01,
          )) {
            powerX = powerX == null ? x : math.min(powerX, x);
          }
        }
      }
      mzPaintCombatEffect(
        c,
        f,
        sim.time,
        g.cw,
        g.ch,
        g.point,
        reducedMotion: reducedMotion,
        powered: powerX != null,
        powerX: powerX,
      );
    }
    for (final f in sim.effects) {
      if (f.type == 'laser' ||
          (enhancedPowers && f.type == 'tuna' && visuals != null)) {
        continue;
      }
      mzPaintCombatEffect(
        c,
        f,
        sim.time,
        g.cw,
        g.ch,
        g.point,
        reducedMotion: reducedMotion,
        bombBurst: secondStagePowers && (visuals?.bombExplosion(f) ?? false),
        finalDefenders:
            finalDefenderPowers && (visuals?.lightningEffect(f) ?? false),
      );
    }
    if (!reducedMotion && visuals != null) {
      mzPaintVisualEvents(
        c,
        visuals!,
        sim.time,
        g.cw,
        g.ch,
        g.point,
        enhancedPowers: enhancedPowers,
      );
    }
    for (final p in sim.pickups) {
      final pos = g.point(p.row, p.x).translate(0, -g.ch * .14);
      final birth = enhancedPowers ? visuals?.resourceBirth(p.id) : null;
      c.save();
      if (birth != null && !p.tuna) {
        mzPaintTunaResource(
          c,
          pos,
          g.cw,
          sim.time - birth,
          p.id,
          reducedMotion: reducedMotion,
        );
      }
      c.drawCircle(pos, g.cw * .23, Paint()..color = const Color(0x66fff7a6));
      if (p.power != null) {
        final icon = switch (p.power!) {
          MzPower.pinch => Icons.back_hand_outlined,
          MzPower.pointer => Icons.ads_click,
          MzPower.spray => Icons.water_drop_outlined,
          MzPower.toss => Icons.swipe_right_alt,
          MzPower.mower => Icons.cleaning_services_outlined,
        };
        c.drawCircle(pos, g.cw * .23, Paint()..color = const Color(0xffa5e7ed));
        final glyph = textCache.get(
          ('mz-icon', icon, g.cw),
          () => TextSpan(
            text: String.fromCharCode(icon.codePoint),
            style: TextStyle(
              fontFamily: icon.fontFamily,
              fontSize: g.cw * .3,
              color: mzInk,
            ),
          ),
        );
        glyph.paint(c, pos - Offset(glyph.width / 2, glyph.height / 2));
      } else if (p.tuna) {
        mzPaintTunaCan(c, pos, g.cw * .42);
      } else {
        mzPaintCatnip(c, pos, g.cw * .36);
      }
      c.restore();
    }
    final drift = reducedMotion ? 0.0 : math.sin(sim.time * .5) * 2;
    for (final side in sim.level.world == MzWorld.patio ? [0, 1] : <int>[]) {
      c.save();
      c.translate(side == 0 ? 0 : size.width, size.height);
      if (side == 1) c.scale(-1, 1);
      final leaves = Paint()..color = const Color(0xcc3d7947);
      c.drawOval(Rect.fromLTWH(-10 + drift, -32, 48, 18), leaves);
      c.drawOval(Rect.fromLTWH(-6, -56 + drift, 23, 42), leaves);
      c.restore();
    }
    if (!reducedMotion) _ambient(c, b);
    if (threats != null && !sim.ended) {
      mzPaintThreatHeader(c, b, threats!, sim.time, reducedMotion);
    }
    c.restore();
  }

  /// A few specks in the air that tell each world apart.
  void _ambient(Canvas c, Rect b) {
    final (color, rise, drift, size) = switch (sim.level.world) {
      MzWorld.patio => (const Color(0xfffff6b8), 6.0, 9.0, 2.0),
      MzWorld.egypt => (const Color(0xffffe3a0), 2.0, 34.0, 1.6),
      MzWorld.pirates => (const Color(0xffe8fbff), 14.0, 12.0, 2.4),
      MzWorld.west => (const Color(0xffe0b987), 3.0, 26.0, 2.0),
      MzWorld.future => (const Color(0xff8ff4ff), 18.0, 0.0, 1.8),
      MzWorld.cemetery => (const Color(0xffb9a7ff), 9.0, 5.0, 2.6),
    };
    final paint = Paint();
    for (var i = 0; i < 12; i++) {
      final t = sim.time + i * 7.3;
      final x = (i * .618 * b.width + t * drift) % b.width;
      final y = b.height - (i * .37 * b.height + t * rise) % b.height;
      paint.color = color.withValues(
        alpha: .16 + .22 * math.sin(t * 1.4 + i).abs(),
      );
      c.drawCircle(
        b.topLeft + Offset(x, y + math.sin(t + i) * 4),
        size + i % 3 * .5,
        paint,
      );
    }
  }

  /// The stone about to open, under a small moon that fills up.
  void _moonGlow(Canvas c, Offset p, MzBoardGeometry g, double t) {
    final size = math.min(g.cw, g.ch);
    final beat = reducedMotion ? .5 : .5 + .5 * math.sin(sim.time * 5);
    c.drawOval(
      Rect.fromCenter(center: p, width: g.cw * .98, height: g.ch * .9),
      Paint()
        ..color = const Color(0xff9ec8ff).withValues(alpha: .2 + .2 * beat),
    );
    c.drawOval(
      Rect.fromCenter(center: p, width: g.cw * .98, height: g.ch * .9),
      Paint()
        ..color = const Color(0xffe6f1ff)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    final moon = p.translate(0, -size * .5);
    c.drawCircle(moon, size * .2, Paint()..color = const Color(0xff2f3d63));
    c.drawArc(
      Rect.fromCircle(center: moon, radius: size * .17),
      -math.pi / 2,
      math.pi * 2 * t,
      true,
      Paint()..color = const Color(0xfffff3c4),
    );
  }

  void _health(Canvas c, Offset p, double w, double value, bool armor) {
    final rect = Rect.fromCenter(center: p, width: w, height: 5);
    c.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(3)),
      Paint()..color = mzInk,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(rect.left, rect.top, w * value.clamp(0, 1), 5),
        const Radius.circular(3),
      ),
      Paint()
        ..color = armor ? const Color(0xff8fdce2) : const Color(0xffd4ee82),
    );
  }

  void _roomba(Canvas c, Offset p, double s) {
    c.drawOval(
      Rect.fromCenter(
        center: p.translate(s * .035, s * .23),
        width: s * 1.08,
        height: s * .32,
      ),
      Paint()..color = const Color(0x35465335),
    );
    mzOval(
      c,
      Rect.fromCenter(
        center: p.translate(0, s * .1),
        width: s,
        height: s * .45,
      ),
      MzArt.ladyMask,
      2,
    );
    mzOval(
      c,
      Rect.fromCenter(center: p, width: s, height: s * .43),
      MzArt.ladyFur,
      2,
    );
    c.drawCircle(p, s * .09, Paint()..color = const Color(0xff80c888));
    mzShape(
      c,
      Path()
        ..moveTo(p.dx - s * .35, p.dy)
        ..lineTo(p.dx - s * .36, p.dy - s * .35)
        ..lineTo(p.dx - s * .12, p.dy - s * .13)
        ..close(),
      MzArt.maruFur,
      1.5,
    );
    mzShape(
      c,
      Path()
        ..moveTo(p.dx + s * .12, p.dy - s * .13)
        ..lineTo(p.dx + s * .36, p.dy - s * .35)
        ..lineTo(p.dx + s * .35, p.dy)
        ..close(),
      MzArt.maruFur,
      1.5,
    );
  }

  double _size(MzBoardGeometry g, [MzEnemy? enemy]) =>
      mzActorSize(g.cw, g.ch, enemy);

  /// The post goes back before the blow and stays down a moment after it.
  double _club(MzInvader e) => e.attack > 2.25
      ? 1
      : e.attack < .5
      ? -.7 * (1 - e.attack / .5)
      : 0;

  /// A character from the cache: a dozen frames per loop and a few steps for
  /// every passing pose. The shadow and the frost are drawn apart.
  void _actor(
    Canvas c,
    Offset pos,
    double size, {
    MzCat? cat,
    MzEnemy? enemy,
    double phase = 0,
    bool armor = false,
    bool armed = false,
    double attack = 0,
    double hurt = 0,
    double prepare = 0,
    double performance = 0,
    double power = 0,
    double wear = 0,
    bool walking = true,
  }) {
    int step(double v, [int steps = 4]) => (v * steps).round();
    final cache = scenery?.actors;
    final attackAt = step(attack),
        hurtAt = step(hurt, 2),
        prepareAt = step(prepare, 3),
        performanceAt = step(performance, 3),
        powerAt = step(power, 5),
        wearAt = wear > .66
            ? 2
            : wear > .33
            ? 1
            : 0;
    final posing =
        attackAt != 0 ||
        hurtAt != 0 ||
        prepareAt != 0 ||
        performanceAt != 0 ||
        powerAt != 0;
    final loop = enemy == null || enemy == MzEnemy.boss
        ? mzIdleLoop
        : mzWalkLoop;
    final frame = posing || !walking ? 0 : (phase / loop * 12).floor() % 12;
    void draw(Canvas t) => mzPaintCharacter(
      t,
      Offset.zero,
      size,
      cat: cat,
      enemy: enemy,
      phase: frame * loop / 12,
      armor: armor,
      armed: armed,
      attack: attackAt / 4,
      hurt: hurtAt / 2,
      prepare: prepareAt / 3,
      performance: performanceAt / 3,
      power: powerAt / 5,
      wear: wearAt * .4,
      walking: walking,
      shadow: false,
    );
    c.save();
    c.translate(pos.dx, pos.dy);
    c.save();
    c.translate(-size / 2, -size * .79);
    c.scale(size / 100);
    mzPaintContactShadow(c, cat: cat, enemy: enemy);
    c.restore();
    if (cache == null) {
      draw(c);
    } else {
      cache.paint(
        c,
        (
          cat ?? enemy,
          size,
          armor,
          armed,
          (frame, attackAt, hurtAt, prepareAt),
          (performanceAt, powerAt, wearAt, walking),
        ),
        Rect.fromLTRB(-.85 * size, -1.3 * size, .85 * size, .37 * size),
        draw,
        maxScale: 2.5,
      );
    }
    c.restore();
  }

  void _mineCart(Canvas c, Rect cell) {
    final s = math.min(cell.width, cell.height) * .9;
    final r = Rect.fromCenter(
      center: cell.center.translate(0, s * .12),
      width: cell.width * .84,
      height: s * .56,
    );
    for (final x in [r.left + r.width * .22, r.right - r.width * .22]) {
      mzOval(
        c,
        Rect.fromCircle(center: Offset(x, r.bottom), radius: s * .13),
        const Color(0xff4d4a48),
        2,
      );
    }
    mzShape(
      c,
      Path()
        ..moveTo(r.left, r.top)
        ..lineTo(r.right, r.top)
        ..lineTo(r.right - r.width * .1, r.bottom)
        ..lineTo(r.left + r.width * .1, r.bottom)
        ..close(),
      const Color(0xff8b7864),
      2,
    );
    mzBox(
      c,
      Rect.fromLTWH(r.left - 2, r.top - s * .05, r.width + 4, s * .13),
      const Color(0xffb9a68c),
      3,
    );
  }

  void _projectile(Canvas c, Offset p, double radius, MzProjectile shot) {
    c.drawOval(
      Rect.fromCenter(
        center: p.translate(0, radius * (shot.arc ? 4.4 : 2.6)),
        width: radius * 1.7,
        height: radius * .6,
      ),
      Paint()..color = const Color(0x33142418),
    );
    c.save();
    c.translate(p.dx, p.dy);
    if (!reducedMotion) c.rotate(sim.time * (shot.fish ? 12 : 7));
    void draw(Canvas t) => mzPaintShot(
      t,
      Offset.zero,
      radius,
      fish: shot.fish,
      ice: shot.ice,
      arc: shot.arc,
    );
    final cache = scenery?.actors;
    if (cache == null) {
      draw(c);
    } else {
      cache.paint(
        c,
        ('shot', shot.fish, shot.ice, shot.arc, radius),
        Rect.fromCircle(center: Offset.zero, radius: radius * 2),
        draw,
        maxScale: 4,
      );
    }
    c.restore();
  }

  @override
  // The simulation is mutable. Comparing delegate identity would skip real
  // placements, removals and damage at the same game time; scenery is cached.
  bool shouldRepaint(MzBoardPainter oldDelegate) => true;
}

void mzDrawGroundShadow(Canvas canvas, Rect footprint) {
  canvas.drawOval(footprint, Paint()..color = const Color(0x55000000));
}

/// Borderless alternating terrain; reusable for any 5 by 9 lawn.
void mzDrawGrass(Canvas canvas, Rect board, {int rows = 5, int columns = 9}) =>
    mzPaintLawn(canvas, board, rows: rows, columns: columns);
