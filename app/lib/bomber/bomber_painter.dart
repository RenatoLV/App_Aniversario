import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../juice.dart';
import '../sprite_cache.dart';
import '../text_cache.dart';
import '../cat_care.dart';
import 'bomber_art.dart';
import 'bomber_cats.dart';
import 'bomber_config.dart';
import 'bomber_simulation.dart';

const bomberRivalColor = Color(0xffff8a75);

/// The arena only changes when a crate breaks, so it is recorded once: the
/// floor in one picture and each row of blocks in another, to put cats between.
/// Floor and rows of blocks as pixels. When a box breaks, only its row is
/// drawn again.
class _ArenaCache {
  final _sprites = SpriteCache(maxBytes: 32 << 20);
  Object? board, _crates;
  double cell = 0;
  int map = 0;
  List<String> rows = const [];

  void prepare(Canvas c, BomberSimulation sim, int map, double size) {
    _sprites.begin(c);
    if (size != cell || map != this.map) _sprites.clear();
    cell = size;
    this.map = map;
    final ref = sim.walls;
    if (identical(ref, board) && identical(sim.crates, _crates)) return;
    board = ref;
    _crates = sim.crates;
    rows = [
      for (var y = 0; y < sim.rows; y++)
        [
          for (var x = 0; x < sim.columns; x++)
            sim.walls.contains(cellKey(x, y))
                ? 'w'
                : sim.crates.contains(cellKey(x, y))
                ? 'c'
                : ' ',
        ].join(),
    ];
  }

  void floor(Canvas c, BomberSimulation sim) => _sprites.paint(
    c,
    ('floor', sim.rows, sim.columns),
    Rect.fromLTWH(0, 0, sim.columns * cell, sim.rows * cell),
    (c) {
      for (var y = 0; y < sim.rows; y++) {
        for (var x = 0; x < sim.columns; x++) {
          _tile(c, x, y, cell, () {
            paintFloor(c, map, x, y, bomberHash(7, x, y) % 1000);
          });
        }
      }
    },
  );

  void row(Canvas c, int y, int total) {
    final blocks = rows[y];
    if (blocks.trim().isEmpty) return;
    _sprites.paint(
      c,
      (y, blocks),
      // Blocks are taller than their square and cast some shadow.
      Rect.fromLTWH(
        -cell,
        (y - 1) * cell,
        (blocks.length + 2) * cell,
        cell * 3,
      ),
      (c) {
        for (var x = 0; x < blocks.length; x++) {
          final seed = bomberHash(7, x, y) % 1000;
          if (blocks[x] == 'w') {
            final border =
                x == 0 || y == 0 || x == blocks.length - 1 || y == total - 1;
            _tile(c, x, y, cell, () => paintWall(c, map, seed, border: border));
          } else if (blocks[x] == 'c') {
            _tile(c, x, y, cell, () => paintCrate(c, map, seed));
          }
        }
      },
    );
  }

  void dispose() {
    _sprites.clear();
    board = null;
  }
}

void _tile(Canvas c, num x, num y, double cell, void Function() draw) {
  c.save();
  c.translate(x * cell, y * cell);
  c.scale(cell / 100);
  draw();
  c.restore();
}

class BomberBoardPainter extends CustomPainter {
  BomberBoardPainter(this.sim, {this.reducedMotion = false})
    : super(repaint: sim);
  final BomberSimulation sim;
  final bool reducedMotion;

  static final _caches = Expando<_ArenaCache>();

  /// Frees the pictures now: they live outside the Dart heap, so the garbage
  /// collector is in no hurry. Call it when [sim] leaves the screen.
  static void release(BomberSimulation sim) {
    _caches[sim]?.dispose();
    _caches[sim] = null;
  }

  static final _outfits = Expando<CatOutfit>();
  CatOutfit _outfit(String uid) {
    final raw = objectMap(sim.members[uid])['outfit'];
    if (raw is! Map) return CatOutfit.fromJson(raw);
    return _outfits[raw] ??= CatOutfit.fromJson(raw);
  }

  static const _flames = [
    Color(0xffff7a2f),
    Color(0xff8a6bff),
    Color(0xffff5c8f),
    Color(0xffff9a1f),
  ];

  Offset _at(dynamic v) =>
      Offset(valueNum(objectMap(v)['x']), valueNum(objectMap(v)['y']));

  @override
  void paint(Canvas c, Size size) {
    if (sim.state.isEmpty) return;
    final cell = size.width / sim.columns,
        map = valueNum(sim.board['mapId']).toInt().clamp(0, 3),
        arena = bomberArenas[map],
        cache = _caches[sim] ??= _ArenaCache();
    c.save();
    c.clipRect(Offset.zero & size);
    cache.prepare(c, sim, map, cell);
    final fires = [
      for (final v in sim.events.values)
        if (valueNum(objectMap(v)['until']) > sim.now) objectMap(v),
    ];
    if (!reducedMotion) {
      for (final e in fires) {
        final age = sim.now - valueNum(e['at']);
        if (age >= 0 && age < 170) {
          final force = cell * .07 * (1 - age / 170);
          c.translate(math.sin(age * .11) * force, math.cos(age * .15) * force);
          break;
        }
      }
    }
    cache.floor(c, sim);
    _danger(c, cell);
    _closing(c, cell, map);
    _coins(c, cell);
    _powers(c, cell, arena);
    _debris(c, cell, arena);

    final cats = sim.positions.entries.toList()
      ..sort((a, b) => a.value.dy.compareTo(b.value.dy));
    final bombs = sim.bombs.values.toList();
    for (var y = 0; y < sim.rows; y++) {
      cache.row(c, y, sim.rows);
      for (final b in bombs) {
        if (_at(b).dy.toInt() == y) _bomb(c, cell, objectMap(b), arena);
      }
      for (final cat in cats) {
        if (cat.value.dy.floor() == y && sim.alive(cat.key)) {
          _cat(c, cell, cat.key, cat.value, arena);
        }
      }
    }
    for (final e in fires) {
      _fire(c, cell, e, _flames[map]);
    }
    for (final fall in sim.deaths.entries) {
      _fallen(c, cell, fall.key, fall.value);
    }
    _closing(c, cell, map, falling: true);
    _pickup(c, cell);
    c.restore();
  }

  /// Tiles a lit bomb will reach: tint plus corner marks, not colour alone.
  void _danger(Canvas c, double cell) {
    final soonest = <String, double>{};
    for (final v in sim.bombs.values) {
      final b = objectMap(v), left = valueNum(b['explodeAt']) - sim.now;
      for (final k in sim.blast(
        valueNum(b['x']).toInt(),
        valueNum(b['y']).toInt(),
        valueNum(b['range']).toInt(),
      )) {
        soonest[k] = math.min(soonest[k] ?? double.infinity, left);
      }
    }
    for (final MapEntry(key: k, value: left) in soonest.entries) {
      if (sim.crates.contains(k)) continue;
      final near = 1 - (left / BomberConfig.fuse).clamp(0.0, 1.0),
          alpha = .16 + near * .34;
      final xy = cellAt(k),
          r = Rect.fromLTWH(
            xy[0] * cell,
            xy[1] * cell,
            cell,
            cell,
          ).deflate(cell * .07),
          corner = cell * (.16 + near * .12);
      c.drawRect(
        r,
        Paint()..color = const Color(0xffff4b3e).withValues(alpha: alpha),
      );
      final marks = Path();
      for (final (p, dx, dy) in [
        (r.topLeft, 1.0, 1.0),
        (r.topRight, -1.0, 1.0),
        (r.bottomLeft, 1.0, -1.0),
        (r.bottomRight, -1.0, -1.0),
      ]) {
        marks
          ..moveTo(p.dx + dx * corner, p.dy)
          ..lineTo(p.dx, p.dy)
          ..lineTo(p.dx, p.dy + dy * corner);
      }
      c.drawPath(
        marks,
        Paint()
          ..color = const Color(0xfffff1d6).withValues(alpha: .45 + near * .5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * .05,
      );
    }
  }

  /// Sudden death: hazard stripes on the floor and, over everything, the block
  /// that drops.
  void _closing(Canvas c, double cell, int map, {bool falling = false}) {
    if (!sim.sudden) return;
    for (final MapEntry(key: k, value: at) in sim.closing.entries) {
      final left = at - sim.now;
      if (left <= 0 || left > BomberConfig.closeWarning) continue;
      final xy = cellAt(k), t = 1 - left / BomberConfig.closeWarning;
      _tile(c, xy[0], xy[1], cell, () {
        if (falling) {
          if (reducedMotion || t <= .75) return;
          final fall = (t - .75) * 4;
          c.translate(0, -170 * (1 - fall * fall));
          paintWall(c, map, bomberHash(7, xy[0], xy[1]) % 1000, border: false);
          return;
        }
        const square = Rect.fromLTWH(6, 6, 88, 88);
        c.save();
        c.clipRect(square);
        c.drawRect(
          square,
          Paint()..color = const Color(0xff2a2430).withValues(alpha: .35),
        );
        final stripe = Paint()
          ..color = const Color(0xffffc93d).withValues(alpha: .45 + t * .5)
          ..strokeWidth = 13;
        for (var i = -1; i < 5; i++) {
          c.drawLine(Offset(i * 32, 106), Offset(i * 32 + 60, -6), stripe);
        }
        c.restore();
      });
    }
  }

  void _coins(Canvas c, double cell) {
    for (final k in sim.coinCells) {
      final xy = cellAt(k),
          spin = reducedMotion
              ? 1.0
              : math.cos(sim.now / 420 + xy[0] + xy[1] * .7).abs() * .75 + .25;
      _tile(c, xy[0], xy[1], cell, () {
        c.drawOval(
          const Rect.fromLTWH(28, 76, 44, 12),
          Paint()..color = Colors.black.withValues(alpha: .22),
        );
        c.translate(50, 50);
        c.scale(spin, 1);
        c.drawCircle(Offset.zero, 27, Paint()..color = const Color(0xffa9681a));
        c.drawCircle(
          const Offset(0, -2),
          24,
          Paint()..color = const Color(0xffffcf4a),
        );
        paintPaw(c, const Offset(0, -2), 13, const Color(0xffb97716));
      });
    }
  }

  void _powers(Canvas c, double cell, BomberArena arena) {
    for (final item in sim.powers.values) {
      final v = objectMap(item), at = _at(item);
      final power = KittenPower.values
          .where((p) => p.name == v['type'])
          .firstOrNull;
      if (power == null) continue;
      final since = sim.now - valueNum(v['availableAt']),
          pop = reducedMotion
              ? 1.0
              : Curves.easeOutBack.transform(
                  ((since + 200) / 420).clamp(0.0, 1.0),
                ),
          float = reducedMotion ? 0.0 : math.sin(sim.now / 300 + at.dx) * 4;
      _tile(c, at.dx, at.dy, cell, () {
        final glow = Paint()
          ..shader = RadialGradient(
            colors: [
              power.color.withValues(alpha: .75),
              power.color.withValues(alpha: 0),
            ],
          ).createShader(const Rect.fromLTWH(0, 0, 100, 100));
        c.drawCircle(const Offset(50, 50), 50, glow);
        c.drawOval(
          const Rect.fromLTWH(14, 66, 72, 26),
          Paint()..color = const Color(0xff2a2430),
        );
        c.drawOval(
          const Rect.fromLTWH(18, 64, 64, 22),
          Paint()..color = power.color,
        );
        if (!reducedMotion) {
          for (var i = 0; i < 3; i++) {
            final beat = (sim.now / 1100 + i / 3 + at.dx * .17) % 1;
            paintSpark(
              c,
              Offset(50, 46) +
                  Offset.fromDirection(i * math.pi * 2 / 3 - .9, 38),
              11 * math.sin(beat * math.pi),
              Paint()..color = const Color(0xfffffbe0),
            );
          }
        }
        c.translate(50, 44 + float);
        c.scale(.72 * pop);
        c.translate(-50, -50);
        paintPowerIcon(c, power);
      });
    }
  }

  void _debris(Canvas c, double cell, BomberArena arena) {
    if (reducedMotion) return;
    for (final MapEntry(key: k, value: at) in sim.brokenCrates.entries) {
      final t = (sim.now - at) / 520;
      if (t < 0 || t >= 1) continue;
      final xy = cellAt(k);
      _tile(c, xy[0], xy[1], cell, () {
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4 + xy[0], reach = 20 + t * 62;
          c.save();
          c.translate(
            50 + math.cos(a) * reach,
            50 + math.sin(a) * reach * .8 - math.sin(t * math.pi) * 34,
          );
          c.rotate(t * 7 + i);
          c.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: 22 * (1 - t * .6),
                height: 14 * (1 - t * .6),
              ),
              const Radius.circular(3),
            ),
            Paint()
              ..color = (i.isEven ? arena.crate : arena.accent).withValues(
                alpha: 1 - t * t,
              ),
          );
          c.restore();
        }
      });
    }
  }

  void _bomb(Canvas c, double cell, Map<String, dynamic> b, BomberArena arena) {
    final born = (sim.now - valueNum(b['createdAt'])) / 180,
        drop = reducedMotion
            ? 1.0
            : Curves.easeOutBack.transform(born.clamp(0.0, 1.0));
    _tile(c, valueNum(b['x']), valueNum(b['y']), cell, () {
      c.drawOval(
        const Rect.fromLTWH(16, 78, 68, 20),
        Paint()..color = Colors.black.withValues(alpha: .3),
      );
      c.translate(50, 56);
      c.scale(.92 * drop);
      c.translate(-50, -56);
      paintBomb(
        c,
        collar: b['owner'] == sim.localId ? arena.accent : bomberRivalColor,
        left: ((valueNum(b['explodeAt']) - sim.now) / BomberConfig.fuse).clamp(
          0.0,
          1.0,
        ),
        time: reducedMotion ? 0 : sim.now / 1000 % 1000,
      );
    });
  }

  void _fire(Canvas c, double cell, Map<String, dynamic> e, Color flame) {
    final cells = (e['cells'] as List? ?? []).cast<String>(),
        all = cells.toSet();
    if (cells.isEmpty) return;
    final t = ((sim.now - valueNum(e['at'])) / BomberConfig.fire).clamp(
      0.0,
      1.0,
    );
    // Full width while it hurts; it only thins out in the last instants.
    final grow = reducedMotion ? 1.0 : math.min(1.0, t * 7),
        thick = grow * (t < .75 ? 1 : 1 - (t - .75) * 1.6),
        origin = cellAt(cells.first);
    for (final (width, color) in [
      (.92, flame),
      (.64, const Color(0xffffc93d)),
      (.32, const Color(0xfffffbe6)),
    ]) {
      final paint = Paint()
        ..color = color
        ..strokeWidth = cell * width * thick
        ..strokeCap = StrokeCap.round;
      for (final k in cells) {
        final xy = cellAt(k),
            at = Offset((xy[0] + .5) * cell, (xy[1] + .5) * cell),
            dx = (origin[0] - xy[0]).sign,
            dy = (origin[1] - xy[1]).sign;
        final wave = reducedMotion
            ? 0.0
            : math.sin(sim.now / 38 + xy[0] * 2 + xy[1]) * cell * .05;
        c.drawCircle(at, cell * width * thick * .5 + wave, paint);
        if (all.contains(cellKey(xy[0] + dx, xy[1] + dy))) {
          c.drawLine(at, at + Offset(dx * cell, dy * cell), paint);
        }
      }
    }
    if (reducedMotion) return;
    final centre = Offset((origin[0] + .5) * cell, (origin[1] + .5) * cell);
    c.drawCircle(
      centre,
      cell * (.4 + t * 1.6),
      Paint()
        ..color = Colors.white.withValues(alpha: (1 - t) * .7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell * .14 * (1 - t),
    );
    for (var i = 0; i < 7; i++) {
      final a = i * math.pi * 2 / 7 + origin[0],
          at =
              centre +
              Offset(math.cos(a), math.sin(a) - t * .4) * cell * (.5 + t * 1.5);
      paintPaw(
        c,
        at,
        cell * .15 * (1 - t * .5),
        Colors.white.withValues(alpha: 1 - t),
      );
    }
  }

  BomberCat _kind(String uid) =>
      BomberCat.values
          .where((v) => v.name == objectMap(sim.members[uid])['cat'])
          .firstOrNull ??
      BomberCat.maru;

  bool _inDanger(Offset at) {
    final k = cellKey(at.dx.floor(), at.dy.floor());
    return sim.bombs.values.any((v) {
      final b = objectMap(v);
      return sim
          .blast(
            valueNum(b['x']).toInt(),
            valueNum(b['y']).toInt(),
            valueNum(b['range']).toInt(),
          )
          .contains(k);
    });
  }

  void _cat(Canvas c, double cell, String uid, Offset at, BomberArena arena) {
    final p = sim.stats(uid),
        mine = uid == sim.localId,
        ring = mine ? arena.accent : bomberRivalColor,
        time = reducedMotion ? 1.0 : sim.now / 1000 % 1000,
        walking = (sim.velocities[uid]?.distance ?? 0) > .15,
        won = objectMap(sim.state['result'])['winner'] == uid;
    void timed(String key, void Function(double left) draw) {
      final left = valueNum(p[key]) - sim.now;
      if (left > 0 && (left > 900 || sim.now % 220 < 140)) draw(left);
    }

    c.save();
    c.translate(at.dx * cell, at.dy * cell);
    c.scale(cell / 100);
    final feet = Rect.fromCenter(
      center: const Offset(0, 22),
      width: 86,
      height: 34,
    );
    c.drawOval(feet, Paint()..color = Colors.black.withValues(alpha: .3));
    c.drawOval(
      feet,
      Paint()
        ..color = ring
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7,
    );
    if (valueNum(p['speed'], 1) > 1.1 && walking && !reducedMotion) {
      final d = sim.facing[uid] ?? Offset.zero;
      for (var i = 1; i < 4; i++) {
        c.drawCircle(
          Offset(0, 24) - d * (26.0 + i * 15),
          13.0 - i * 3,
          Paint()..color = Colors.white.withValues(alpha: .5 - i * .12),
        );
      }
    }
    final ghost = valueNum(p['boxUntil']) > sim.now;
    if (ghost) {
      c.saveLayer(
        const Rect.fromLTWH(-110, -160, 220, 220),
        Paint()..color = Colors.white.withValues(alpha: .62),
      );
    }
    c.save();
    c.translate(-64, -91);
    c.scale(1.28);
    if (won && !reducedMotion) c.translate(0, -math.sin(time * 9).abs() * 14);
    paintBomberCat(
      c,
      _kind(uid),
      outfit: _outfit(uid),
      facing: won ? const Offset(0, 1) : sim.facing[uid] ?? const Offset(0, 1),
      stride: sim.strides[uid] ?? 0,
      walking: walking,
      time: time,
      mood: won
          ? CatMood.happy
          : valueNum(p['stunUntil']) > sim.now
          ? CatMood.dizzy
          : _inDanger(at)
          ? CatMood.scared
          : CatMood.calm,
    );
    c.restore();
    if (ghost) c.restore();
    timed('shieldUntil', (_) {
      final bubble = Rect.fromCircle(center: const Offset(0, -28), radius: 64);
      c.drawOval(
        bubble,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0x00c79bff),
              KittenPower.cake.color.withValues(alpha: .55),
            ],
            stops: const [.6, 1],
          ).createShader(bubble),
      );
      c.drawOval(
        bubble,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5,
      );
    });
    timed('boxUntil', (_) {
      c.save();
      c.translate(26, -128);
      c.scale(.42);
      paintPowerIcon(c, KittenPower.box);
      c.restore();
    });
    timed('immuneUntil', (_) {
      c.drawCircle(
        const Offset(0, -28),
        62,
        Paint()
          ..color = Colors.white.withValues(alpha: .8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6,
      );
    });
    if (p['paw'] == true) {
      c.save();
      c.translate(-62, -128);
      c.scale(.42);
      paintPowerIcon(c, KittenPower.paw);
      c.restore();
    }
    if (mine && sim.now - valueNum(sim.state['startsAt']) < 3500) {
      final bob = reducedMotion ? 0.0 : math.sin(sim.now / 160) * 8;
      final arrow = Path()
        ..moveTo(-18, -142 + bob)
        ..lineTo(18, -142 + bob)
        ..lineTo(0, -116 + bob)
        ..close();
      c.drawPath(arrow, Paint()..color = ring);
      c.drawPath(
        arrow,
        Paint()
          ..color = const Color(0xff2a2430)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5,
      );
    }
    c.restore();
  }

  /// The cat spins, then drifts up as a small ghost with a halo.
  void _fallen(Canvas c, double cell, String uid, ({Offset at, int time}) f) {
    final t = ((sim.now - f.time) / 1300).clamp(0.0, 1.0);
    if (t >= 1) return;
    final rise = reducedMotion ? 0.0 : math.max(0.0, t - .35) * 190;
    c.save();
    c.translate(f.at.dx * cell, f.at.dy * cell);
    c.scale(cell / 100);
    c.saveLayer(
      const Rect.fromLTWH(-140, -330, 280, 400),
      Paint()..color = Colors.white.withValues(alpha: 1 - t * t),
    );
    c.translate(0, -28 - rise);
    if (!reducedMotion) c.rotate(math.sin(math.min(1, t / .35) * math.pi) * .5);
    if (t > .35) {
      c.drawOval(
        const Rect.fromLTWH(-26, -76, 52, 16),
        Paint()
          ..color = const Color(0xffffe27a)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7,
      );
    }
    c.translate(-64, -63);
    c.scale(1.28);
    paintBomberCat(
      c,
      _kind(uid),
      outfit: _outfit(uid),
      mood: CatMood.dizzy,
      time: reducedMotion ? 1 : t * 3,
    );
    c.restore();
    c.restore();
  }

  void _pickup(Canvas c, double cell) {
    final t = (sim.now - sim.powerAt) / 1100;
    final power = KittenPower.values
        .where((p) => p.name == sim.lastPower)
        .firstOrNull;
    if (power == null || t < 0 || t >= 1 || !sim.alive(sim.localId)) return;
    final label = textCache.get(
      ('bomber', power.gain, cell),
      () => TextSpan(
        text: power.gain,
        style: TextStyle(
          fontFamily: 'Fredoka',
          fontSize: cell * .5,
          fontWeight: FontWeight.w700,
          color: Colors.white,
          shadows: const [
            Shadow(color: Color(0xff2a2430), blurRadius: 3),
            Shadow(color: Color(0xff2a2430), offset: Offset(0, 1.5)),
          ],
        ),
      ),
    );
    final double width = sim.columns * cell,
        x = (sim.local.dx * cell - label.width / 2).clamp(
          2.0,
          math.max(2.0, width - label.width - 2),
        ),
        y = math.max<double>(
          2,
          (sim.local.dy - 1.5 - (reducedMotion ? 0.0 : t * .7)) * cell,
        );
    label.paint(c, Offset(x, y));
  }

  @override
  bool shouldRepaint(BomberBoardPainter old) =>
      old.sim != sim || old.reducedMotion != reducedMotion;
}
