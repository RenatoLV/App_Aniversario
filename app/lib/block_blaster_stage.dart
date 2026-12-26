import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'cat_character.dart';
import 'game.dart';
import 'text_cache.dart';

/// Each stretch of points lights the board with another color.
const blockStages = <({int from, String name, Color glow, Color deep})>[
  (from: 0, name: '', glow: Color(0xff8d73ff), deep: Color(0xff241b45)),
  (
    from: 1000,
    name: '¡Modo ronroneo!',
    glow: Color(0xff3fd8ff),
    deep: Color(0xff14294a),
  ),
  (
    from: 2500,
    name: '¡Modo travesura!',
    glow: Color(0xffff7ac8),
    deep: Color(0xff3a1840),
  ),
  (
    from: 5000,
    name: '¡Modo zarpazo!',
    glow: Color(0xffffb13d),
    deep: Color(0xff3d2230),
  ),
  (
    from: 10000,
    name: '¡Leyenda felina!',
    glow: Color(0xff5cf0a8),
    deep: Color(0xff123632),
  ),
];

int blockStageOf(int score) =>
    blockStages.lastIndexWhere((stage) => score >= stage.from);

/// Everything one placement shows, frozen when it happens so that playing fast
/// never cuts a previous animation short.
class BlockMove {
  BlockMove({
    required this.placed,
    required this.color,
    required this.points,
    this.cleared = const {},
    this.rows = const [],
    this.columns = const [],
    this.combo = 0,
    this.clean = false,
    this.cat = CatKind.maru,
    this.shout,
  }) : center = placed.isEmpty
           ? const Offset(4, 4)
           : placed
                     .map((i) => Offset(i % 8 + .5, i ~/ 8 + .5))
                     .reduce((a, b) => a + b) /
                 placed.length.toDouble();

  final List<int> placed, rows, columns;
  final Map<int, int> cleared;
  final int color, points, combo;
  final CatKind cat;

  /// Nothing was left on the board.
  final bool clean;

  /// Record or new stage; it takes the place of the usual cheer.
  final String? shout;
  final Offset center;
  double start = 0;

  int get lines => rows.length + columns.length;
  bool get party => lines >= 3 || clean;
  double get life => party
      ? 1.9
      : lines > 0
      ? 1.35
      : shout != null
      ? 1.35
      : .75;

  String get cheer =>
      (clean ? '¡Tablero limpio! +${BlockGame.cleanBoardPoints}' : shout) ??
      (combo >= 3
          ? '¡Combo x$combo!'
          : switch (lines) {
              0 => '',
              1 => combo > 1 ? '¡Combo x$combo!' : '¡Zarpazo!',
              2 => '¡Doble zarpazo!',
              3 => '¡Purrfecto!',
              _ => '¡Miauravilloso!',
            });
}

/// Clock shared by the board, the cats and the score. It only runs while there
/// is something to show.
class BlockFx extends ChangeNotifier {
  BlockFx(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;
  final moves = <BlockMove>[];
  double now = 0, _base = 0;

  bool get busy => moves.isNotEmpty;

  void add(BlockMove move) {
    move.start = now;
    moves.add(move);
    if (!_ticker.isActive) {
      _base = now;
      _ticker.start();
    }
    notifyListeners();
  }

  void clear() {
    moves.clear();
    _ticker.stop();
    notifyListeners();
  }

  void _tick(Duration elapsed) {
    now = _base + elapsed.inMicroseconds / 1e6;
    moves.removeWhere((move) => now - move.start >= move.life);
    if (moves.isEmpty) _ticker.stop();
    notifyListeners();
  }

  double age(BlockMove move) => now - move.start;

  /// Only double clears and bigger push the board, briefly and fading out.
  /// Placing a piece never moves it: the piece is what lands.
  Offset get push {
    var offset = Offset.zero;
    for (final move in moves) {
      final t = age(move) - .16;
      if (move.lines < 2 || t < 0 || t > .3) continue;
      final force = math.min(move.lines, 4) * 1.3 * (1 - t / .3);
      offset += Offset(math.sin(t * 62) * force * .6, math.cos(t * 54) * force);
    }
    return offset;
  }

  /// 0 to 1 while a clear is being celebrated.
  double get joy {
    var best = 0.0;
    for (final move in moves) {
      if (move.lines == 0) continue;
      final t = age(move) / move.life;
      best = math.max(best, math.sin(t.clamp(0.0, 1.0) * math.pi));
    }
    return best;
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

/// A chunky candy block: lit from above, dark at the feet, a paw pressed in.
void paintBlockTile(
  Canvas canvas,
  Rect rect,
  Color color, {
  double light = 0,
  double opacity = 1,
}) {
  final side = rect.width;
  if (side < 1 || opacity <= 0) return;
  Color tone(Color c) =>
      Color.lerp(c, Colors.white, light)!.withValues(alpha: opacity);
  final edge = side * .15;
  final inner = rect.deflate(edge);
  final body = RRect.fromRectAndRadius(rect, Radius.circular(side * .16));
  final paint = Paint()..color = tone(color);
  canvas.save();
  canvas.clipRRect(body);
  canvas.drawRect(rect, paint);
  void face(Offset a, Offset b, Offset c, Offset d, Color shade) =>
      canvas.drawPath(
        Path()..addPolygon([a, b, c, d], true),
        paint..color = tone(shade),
      );
  face(
    rect.topLeft,
    rect.topRight,
    inner.topRight,
    inner.topLeft,
    Color.lerp(color, Colors.white, .55)!,
  );
  face(
    rect.topLeft,
    inner.topLeft,
    inner.bottomLeft,
    rect.bottomLeft,
    Color.lerp(color, Colors.white, .24)!,
  );
  face(
    rect.topRight,
    inner.topRight,
    inner.bottomRight,
    rect.bottomRight,
    Color.lerp(color, Colors.black, .17)!,
  );
  face(
    rect.bottomLeft,
    inner.bottomLeft,
    inner.bottomRight,
    rect.bottomRight,
    Color.lerp(color, Colors.black, .36)!,
  );
  canvas.restore();
  final mark = side * .5;
  final at = rect.center.translate(0, side * .02);
  _paw(
    canvas,
    at.translate(0, side * .03),
    mark,
    tone(Color.lerp(color, Colors.white, .5)!),
  );
  _paw(canvas, at, mark, tone(Color.lerp(color, Colors.black, .2)!));
}

void _paw(Canvas canvas, Offset center, double size, Color color) {
  final paint = Paint()..color = color;
  canvas.drawOval(
    Rect.fromCenter(
      center: center.translate(0, size * .17),
      width: size * .54,
      height: size * .42,
    ),
    paint,
  );
  for (final (dx, dy) in const [
    (-.33, -.03),
    (-.13, -.25),
    (.13, -.25),
    (.33, -.03),
  ]) {
    canvas.drawOval(
      Rect.fromCenter(
        center: center.translate(size * dx, size * dy),
        width: size * .19,
        height: size * .25,
      ),
      paint,
    );
  }
}

/// Where the piece would land and which lines it would finish.
class BlockGhost {
  BlockGhost(BlockGame game, this.shape, int x, int y)
    : cells = {
        for (final c in BlockGame.shapes[shape])
          (y + c.y) * BlockGame.size + x + c.x,
      } {
    const n = BlockGame.size;
    bool full(Iterable<int> line) =>
        line.every((i) => game.board[i] > 0 || cells.contains(i));
    for (var k = 0; k < n; k++) {
      final row = [for (var i = 0; i < n; i++) k * n + i];
      final column = [for (var i = 0; i < n; i++) i * n + k];
      if (full(row)) lines.addAll(row);
      if (full(column)) lines.addAll(column);
    }
  }

  final int shape;
  final Set<int> cells;
  final Set<int> lines = {};

  /// Where a tap on [tile] leaves the piece: it starts there or, without room,
  /// goes to the nearest spot that still covers the tile.
  static int? at(BlockGame game, int shape, int tile) {
    const n = BlockGame.size;
    final x = tile % n, y = tile ~/ n;
    int? best;
    var nearest = double.infinity;
    for (final c in BlockGame.shapes[shape]) {
      final away = Offset(c.x.toDouble(), c.y.toDouble()).distance;
      if (away >= nearest || !game.fits(shape, x - c.x, y - c.y)) continue;
      nearest = away;
      best = (y - c.y) * n + x - c.x;
    }
    return best;
  }

  /// The free spot nearest to [x], [y] (in cells), like a small magnet.
  static int? snap(BlockGame game, int shape, double x, double y) {
    int? best;
    var nearest = .85;
    for (var cy = y.floor() - 1; cy <= y.floor() + 2; cy++) {
      for (var cx = x.floor() - 1; cx <= x.floor() + 2; cx++) {
        final away =
            (Offset(cx.toDouble(), cy.toDouble()) - Offset(x, y)).distance;
        if (away >= nearest || !game.fits(shape, cx, cy)) continue;
        nearest = away;
        best = cy * BlockGame.size + cx;
      }
    }
    return best;
  }
}

class BlockBoardPainter extends CustomPainter {
  BlockBoardPainter({
    required this.fx,
    required List<int> board,
    required this.colors,
    required this.stage,
    this.ghost,
    this.lost = 0,
    this.still = false,
  }) : board = List.of(board),
       super(repaint: fx);

  final BlockFx fx;
  final List<int> board;
  final List<Color> colors;
  final int stage;
  final BlockGhost? ghost;

  /// 0 to 1: how much of the board went grey after the last move.
  final double lost;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    const n = BlockGame.size;
    final cell = size.width / n;
    Rect at(int i, [double shrink = 1]) => Rect.fromLTWH(
      i % n * cell + shrink,
      i ~/ n * cell + shrink,
      cell - shrink * 2,
      cell - shrink * 2,
    );
    final deep = blockStages[stage].deep;
    final empty = Paint()..color = deep;
    final rim = Paint()
      ..color = Color.lerp(deep, Colors.black, .42)!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    final landing = <int, double>{}; // cell → seconds since it landed
    for (final move in fx.moves) {
      for (final i in move.placed) {
        landing[i] = fx.age(move);
      }
    }
    final ghostColor = ghost == null ? null : colors[ghost!.shape + 1];
    for (var i = 0; i < n * n; i++) {
      final slot = RRect.fromRectAndRadius(at(i), Radius.circular(cell * .13));
      canvas.drawRRect(slot, empty);
      canvas.drawRRect(slot, rim);
      final promised = ghost?.lines.contains(i) ?? false;
      if (board[i] == 0) {
        if (ghost?.cells.contains(i) ?? false) {
          paintBlockTile(
            canvas,
            at(i),
            ghostColor!,
            opacity: promised ? .8 : .5,
          );
        }
        continue;
      }
      var rect = at(i), light = 0.0;
      final age = landing[i];
      if (age != null && !still && age < .24) {
        // Lands a bit larger and settles, with a flash that fades.
        final t = age / .24;
        rect = rect.inflate(cell * .11 * (1 - Curves.easeOutBack.transform(t)));
        light = .6 * (1 - t);
      }
      var color = promised ? ghostColor! : colors[board[i]];
      final grey = (lost * n * 1.4 - (n - 1 - i ~/ n)).clamp(0.0, 1.0);
      if (grey > 0) color = Color.lerp(color, const Color(0xff6f6a86), grey)!;
      paintBlockTile(canvas, rect, color, light: promised ? .16 : light);
    }
    for (final move in fx.moves) {
      if (move.lines > 0) _clear(canvas, size, cell, move);
    }
  }

  void _clear(Canvas canvas, Size size, double cell, BlockMove move) {
    final age = fx.age(move);
    if (still) {
      final fade = 1 - (age / .4).clamp(0.0, 1.0);
      for (final tile in move.cleared.entries) {
        paintBlockTile(
          canvas,
          Rect.fromLTWH(
            tile.key % 8 * cell + 1,
            tile.key ~/ 8 * cell + 1,
            cell - 2,
            cell - 2,
          ),
          colors[tile.value],
          opacity: fade,
        );
      }
      return;
    }
    final glow = colors[move.color];
    // The light runs out from the piece that finished the line.
    final reach = Curves.easeOut.transform((age / .3).clamp(0.0, 1.0));
    final beam = 1 - ((age - .22) / .3).clamp(0.0, 1.0);
    if (beam > 0) {
      void line(Rect area) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(area.inflate(3), const Radius.circular(9)),
          Paint()..color = glow.withValues(alpha: .45 * beam),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            area.deflate(cell * .3 * age.clamp(0.0, .5) * 2),
            const Radius.circular(9),
          ),
          Paint()..color = Colors.white.withValues(alpha: .8 * beam),
        );
      }

      for (final row in move.rows) {
        final from = move.center.dx * cell * (1 - reach);
        final to = from + size.width * reach;
        line(Rect.fromLTRB(from, row * cell, to, (row + 1) * cell));
      }
      for (final column in move.columns) {
        final from = move.center.dy * cell * (1 - reach);
        final to = from + size.height * reach;
        line(Rect.fromLTRB(column * cell, from, (column + 1) * cell, to));
      }
    }
    for (final tile in move.cleared.entries) {
      final spot = Offset(tile.key % 8 + .5, tile.key ~/ 8 + .5);
      final t = age - .1 - (spot - move.center).distance * .032;
      final color = colors[tile.value];
      final center = spot * cell;
      if (t < 0) {
        paintBlockTile(
          canvas,
          Rect.fromCenter(center: center, width: cell - 2, height: cell - 2),
          Color.lerp(color, glow, .5)!,
          light: .25,
        );
        continue;
      }
      if (t < .2) {
        final k = t / .2;
        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.rotate(k * (tile.key.isEven ? .7 : -.7));
        final side = (cell - 2) * (1 + .22 * math.sin(k * math.pi) - k * .85);
        paintBlockTile(
          canvas,
          Rect.fromCenter(center: Offset.zero, width: side, height: side),
          color,
          light: .5 * (1 - k),
        );
        canvas.restore();
      }
      final fly = (t - .06) / .62;
      if (fly <= 0 || fly >= 1) continue;
      final random = math.Random(tile.key * 31 + move.points);
      for (var k = 0; k < 4; k++) {
        final angle = random.nextDouble() * math.pi * 2;
        final speed = cell * (1.1 + random.nextDouble() * 2.1);
        final p =
            center +
            Offset(
              math.cos(angle) * speed * fly,
              math.sin(angle) * speed * fly -
                  cell * fly +
                  cell * 3.4 * fly * fly,
            );
        final chip = cell * (.12 + random.nextDouble() * .12) * (1 - fly);
        canvas.save();
        canvas.translate(p.dx, p.dy);
        canvas.rotate(angle + fly * 7);
        if (k == 0) {
          _paw(canvas, Offset.zero, chip * 3, Colors.white);
        } else {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: chip * 2,
                height: chip * 2,
              ),
              Radius.circular(chip * .5),
            ),
            Paint()..color = Color.lerp(color, Colors.white, k * .18)!,
          );
        }
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(BlockBoardPainter old) =>
      old.stage != stage ||
      old.lost != lost ||
      old.still != still ||
      old.ghost != ghost ||
      !_same(old.board, board);

  static bool _same(List<int> a, List<int> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Paws, cats and words above the board. They may leave its edges.
class BlockPartyPainter extends CustomPainter {
  BlockPartyPainter({
    required this.fx,
    required this.colors,
    required this.outfits,
    this.still = false,
  }) : super(repaint: fx);

  final BlockFx fx;
  final List<Color> colors;
  final Map<CatKind, CatOutfit> outfits;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / BlockGame.size;
    for (final move in fx.moves) {
      if (!still) {
        if (move.party) {
          _pounce(canvas, size, move);
        } else if (move.lines > 0) {
          _swipe(canvas, size, cell, move);
        }
      }
    }
    // Only the newest words, so quick moves never write over each other.
    if (fx.moves.isNotEmpty) _words(canvas, size, cell, fx.moves.last);
  }

  static CatKind _other(CatKind cat) =>
      cat == CatKind.maru ? CatKind.lady : CatKind.maru;

  /// One paw per line, reaching in from the edge and brushing it away.
  void _swipe(Canvas canvas, Size size, double cell, BlockMove move) {
    final lines = [
      for (final row in move.rows) (row: true, at: (row + .5) * cell),
      for (final column in move.columns) (row: false, at: (column + .5) * cell),
    ];
    for (var i = 0; i < lines.length; i++) {
      final t = (fx.age(move) - .04 - i * .1) / .62;
      if (t <= 0 || t >= 1) continue;
      final line = lines[i];
      final way = i.isEven;
      final cat = way ? move.cat : _other(move.cat);
      // Out quickly, back slower.
      final out = t < .5
          ? Curves.easeOutCubic.transform(t * 2)
          : 1 - Curves.easeInCubic.transform(t * 2 - 1);
      final span = size.width * out;
      final sway = math.sin(t * math.pi * 2) * cell * .22;
      final far = way ? span : size.width - span;
      final from = way ? -cell * 1.5 : size.width + cell * 1.5;
      paintCatForeleg(
        canvas,
        cat: cat,
        shoulder: line.row ? Offset(from, line.at) : Offset(line.at, from),
        paw: line.row
            ? Offset(far, line.at + sway)
            : Offset(line.at + sway, far),
        size: cell * 4.4,
        pads: true,
      );
    }
  }

  /// Three lines or more: both jump in, stomp and clap paws.
  void _pounce(Canvas canvas, Size size, BlockMove move) {
    final age = fx.age(move);
    final t = (age / move.life).clamp(0.0, 1.0);
    final box = size.width * .36;
    final ground = size.height * .66;
    for (final side in const [-1.0, 1.0]) {
      final cat = side < 0 ? CatKind.maru : CatKind.lady;
      double x, y, angle = 0, step = 0;
      if (t < .28) {
        final k = t / .28;
        x = size.width / 2 + side * size.width * (.75 - .52 * k);
        y = ground - math.sin(k * math.pi) * size.height * .42;
        angle = side * (1 - k) * -.5;
      } else if (t < .78) {
        final k = (t - .28) / .5;
        final hop = math.sin(k * math.pi * 3).abs();
        x = size.width / 2 + side * size.width * (.23 - .05 * hop);
        y = ground - hop * size.height * .1;
        angle = side * hop * -.12;
        step = side * math.sin(k * math.pi * 6);
      } else {
        final k = Curves.easeIn.transform((t - .78) / .22);
        x = size.width / 2 + side * size.width * (.23 + .62 * k);
        y = ground - math.sin(k * math.pi) * size.height * .2;
        angle = side * k * .5;
      }
      if (t >= .28 && t < .5) {
        final k = (t - .28) / .22;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(x, ground + box * .02),
            width: box * (.5 + k * 1.3),
            height: box * (.14 + k * .36),
          ),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4 * (1 - k) + .5
            ..color = Colors.white.withValues(alpha: 1 - k),
        );
      }
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      canvas.translate(-box / 2, -box * .94);
      WalkingCatPainter(
        cat: cat,
        outfit: outfits[cat] ?? const CatOutfit(),
        phase: (age * .8) % 1,
        turn: -side * .35,
        step: step,
        joy: .6,
      ).paint(canvas, Size.square(box));
      canvas.restore();
    }
  }

  void _words(Canvas canvas, Size size, double cell, BlockMove move) {
    final age = fx.age(move);
    final leave = 1 - ((age - move.life + .3) / .3).clamp(0.0, 1.0);
    final enter = still ? 1.0 : (age / .24).clamp(0.0, 1.0);
    final rise = still ? 0.0 : age * cell * .5;
    final color = colors[move.color];
    void write(String text, Offset at, double scale, Color ink) {
      final big = scale > 1;
      final fill = textCache.get(
        ('block', text, ink.toARGB32()),
        () => TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: 'Nunito',
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: ink,
            letterSpacing: .5,
          ),
        ),
      );
      final border = textCache.get(
        ('block-border', text),
        () => TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: 'Nunito',
            fontSize: 30,
            fontWeight: FontWeight.w900,
            letterSpacing: .5,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeJoin = StrokeJoin.round
              ..strokeWidth = 8
              ..color = const Color(0xff2a1246),
          ),
        ),
      );
      final wanted = scale * cell / 36;
      final most = (size.width - 12) / fill.width;
      final zoom =
          math.min(wanted, most) *
          (big ? Curves.easeOutBack.transform(enter) : enter);
      final half = Offset(fill.width, fill.height) / 2;
      final double x = at.dx
          .clamp(
            math.min(half.dx * zoom + 4, size.width / 2),
            math.max(size.width - half.dx * zoom - 4, size.width / 2),
          )
          .toDouble();
      final bounds = Rect.fromCenter(
        center: Offset.zero,
        width: fill.width + 16,
        height: fill.height + 16,
      );
      canvas.save();
      canvas.translate(x, at.dy);
      canvas.scale(math.max(.01, zoom));
      if (leave < 1) {
        canvas.saveLayer(
          bounds,
          Paint()..color = Colors.white.withValues(alpha: leave),
        );
      }
      border.paint(canvas, -half);
      fill.paint(canvas, -half);
      if (leave < 1) canvas.restore();
      canvas.restore();
    }

    final cheer = move.cheer;
    final spot = Offset(
      move.center.dx * cell,
      (move.center.dy * cell - rise).clamp(cell, size.height - cell),
    );
    if (cheer.isEmpty) {
      write('+${move.points}', spot, .8, Colors.white);
      return;
    }
    final y = move.party ? size.height * .2 : size.height * .42;
    write(
      cheer,
      Offset(size.width / 2, y),
      move.lines >= 2 || move.combo > 2 ? 1.6 : 1.3,
      Color.lerp(color, Colors.white, .45)!,
    );
    write(
      '+${move.points}',
      Offset(size.width / 2, y + cell * 1.15),
      1,
      const Color(0xffffe27a),
    );
  }

  @override
  bool shouldRepaint(BlockPartyPainter old) =>
      old.still != still || old.outfits != outfits;
}

/// Maru and Lady peeking over the board. They watch the piece you drag, hop
/// when a line goes and pet back; the streak is counted between them.
class BlockCatPerch extends StatelessWidget {
  const BlockCatPerch({
    super.key,
    required this.fx,
    required this.combo,
    this.left = 0,
    required this.look,
    required this.color,
  });

  static const height = 48.0;
  final BlockFx fx;
  final int combo;

  /// Pieces left to keep the streak.
  final int left;

  /// -1 to 1, where the dragged piece is; null when there is none.
  final double? look;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    Widget cat(CatKind kind, double side) => AnimatedBuilder(
      animation: fx,
      builder: (context, _) {
        final joy = still ? 0.0 : fx.joy;
        final hop = joy == 0 ? 0.0 : math.sin(fx.now * 13 + side).abs() * joy;
        return Transform.translate(
          offset: Offset(0, 10 - hop * 12),
          child: CatActor(
            cat: kind,
            size: 64,
            action: CatAction.blocks,
            active: joy > .2,
            showLabel: false,
            showShadow: false,
            turn: look == null ? 0 : ((look! - side) * .45).clamp(-.6, .6),
          ),
        );
      },
    );
    return SizedBox(
      height: height,
      child: Row(
        children: [
          const SizedBox(width: 6),
          _peek(cat(CatKind.maru, -1)),
          Expanded(
            child: Center(
              child: AnimatedSwitcher(
                duration: Duration(milliseconds: still ? 0 : 260),
                transitionBuilder: (child, animation) => ScaleTransition(
                  scale: CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutBack,
                    reverseCurve: Curves.easeIn,
                  ),
                  child: child,
                ),
                child: combo < 2
                    ? const SizedBox.shrink()
                    : Container(
                        key: ValueKey(combo),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xff2a1246),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: color, width: 2),
                        ),
                        child: FittedBox(
                          child: Semantics(
                            label: 'Racha por $combo, quedan $left piezas',
                            excludeSemantics: true,
                            child: Row(
                              children: [
                                Text(
                                  'Racha x$combo',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                for (var i = 0; i < BlockGame.streakTurns; i++)
                                  Icon(
                                    Icons.pets,
                                    size: 13,
                                    color: i < left ? color : Colors.white24,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
              ),
            ),
          ),
          _peek(cat(CatKind.lady, 1)),
          const SizedBox(width: 6),
        ],
      ),
    );
  }

  /// Cuts at the board's edge but leaves room above for the hop.
  Widget _peek(Widget child) => SizedBox(
    width: 64,
    height: height,
    child: ClipRect(
      clipper: const _PeekClipper(),
      child: OverflowBox(
        alignment: Alignment.topCenter,
        maxHeight: 90,
        child: child,
      ),
    ),
  );
}

class _PeekClipper extends CustomClipper<Rect> {
  const _PeekClipper();
  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-20, -40, size.width + 20, size.height);
  @override
  bool shouldReclip(_PeekClipper old) => false;
}

/// The score climbs instead of jumping, and swells while it does.
class BlockScore extends StatelessWidget {
  const BlockScore({super.key, required this.score, required this.glow});
  final int score;
  final Color glow;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: 'Puntuación $score',
    excludeSemantics: true,
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: score.toDouble()),
      duration: Duration(
        milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 520,
      ),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        final left = score == 0 ? 0.0 : (score - value).abs();
        return Transform.scale(
          scale: 1 + math.min(left / 100, 1) * .2,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${value.round()}',
              style: TextStyle(
                fontSize: 38,
                height: 1.1,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                fontFeatures: const [FontFeature.tabularFigures()],
                shadows: [Shadow(color: glow, blurRadius: 16)],
              ),
            ),
          ),
        );
      },
    ),
  );
}
