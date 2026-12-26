import 'dart:math';

typedef Cell = ({int x, int y});

class BlockGame {
  static const size = 8;
  static const shapes = <List<Cell>>[
    // Legacy ID: retain indices/colors in saved boards, never deal this piece.
    [(x: 0, y: 0)],
    [(x: 0, y: 0), (x: 1, y: 0)],
    [(x: 0, y: 0), (x: 1, y: 0), (x: 2, y: 0)],
    [(x: 0, y: 0), (x: 0, y: 1), (x: 0, y: 2)],
    [(x: 0, y: 0), (x: 1, y: 0), (x: 0, y: 1), (x: 1, y: 1)],
    [(x: 0, y: 0), (x: 0, y: 1), (x: 1, y: 1)],
    [(x: 0, y: 0), (x: 1, y: 0), (x: 2, y: 0), (x: 1, y: 1)],
    // Since 1.17. New shapes go at the end: a saved board stores positions.
    [(x: 0, y: 0), (x: 0, y: 1)],
    [(x: 0, y: 0), (x: 1, y: 0), (x: 2, y: 0), (x: 3, y: 0)],
    [(x: 0, y: 0), (x: 0, y: 1), (x: 0, y: 2), (x: 0, y: 3)],
    [(x: 0, y: 0), (x: 1, y: 0), (x: 0, y: 1)],
    [(x: 1, y: 0), (x: 0, y: 1), (x: 1, y: 1), (x: 2, y: 1)],
    [(x: 0, y: 0), (x: 0, y: 1), (x: 1, y: 1), (x: 0, y: 2)],
    [(x: 0, y: 0), (x: 0, y: 1), (x: 0, y: 2), (x: 1, y: 2)],
    [(x: 1, y: 0), (x: 1, y: 1), (x: 0, y: 2), (x: 1, y: 2)],
    [
      (x: 0, y: 0), (x: 1, y: 0), (x: 2, y: 0), //
      (x: 0, y: 1), (x: 1, y: 1), (x: 2, y: 1), //
      (x: 0, y: 2), (x: 1, y: 2), (x: 2, y: 2), //
    ],
  ];
  static const playableShapeIds = [
    1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, //
  ];

  /// Clearing together pays more than one line at a time.
  static const linePoints = [0, 100, 300, 600, 1000];
  static const cleanBoardPoints = 500, cleanBoardCoins = 15;
  static const pieceCoins = 2, lineCoins = 10;

  /// A streak survives this many pieces without a line.
  static const streakTurns = 3;
  final Random random;
  List<int> board = List.filled(size * size, 0);
  List<int?> tray = [];
  int score = 0;
  int combo = 0;
  int _idle = 0;

  /// Pieces left to clear a line before the streak ends.
  int get streakLeft => combo == 0 ? 0 : streakTurns - _idle;
  int lastClearedCount = 0;

  /// The last piece left nothing on the board.
  bool lastCleanBoard = false;
  List<int> lastClearedRows = [];
  List<int> lastClearedColumns = [];
  Map<int, int> lastClearedTiles = {};
  int? selected;
  BlockGame({Random? random}) : random = random ?? Random() {
    refill();
  }

  void refill() {
    tray = List.generate(
      3,
      (_) => playableShapeIds[random.nextInt(playableShapeIds.length)],
    );
    // Three identical pieces leave nothing to decide.
    if (tray.toSet().length == 1) {
      final others = playableShapeIds.where((id) => id != tray[0]).toList();
      tray[2] = others[random.nextInt(others.length)];
    }
    // Never deal three pieces without room while another one would fit.
    if (over) {
      final open = playableShapeIds.where(hasRoom).toList();
      if (open.isNotEmpty) {
        tray[random.nextInt(tray.length)] = open[random.nextInt(open.length)];
      }
    }
    selected = null;
  }

  bool hasRoom(int shape) => List.generate(
    size * size,
    (i) => i,
  ).any((i) => fits(shape, i % size, i ~/ size));

  bool fits(int shape, int x, int y) => shapes[shape].every(
    (c) =>
        x + c.x >= 0 &&
        x + c.x < size &&
        y + c.y >= 0 &&
        y + c.y < size &&
        board[(y + c.y) * size + x + c.x] == 0,
  );
  bool get over => !tray.whereType<int>().any(hasRoom);

  /// Returns earned coins, or null for an invalid placement. Clear lines simultaneously.
  int? place(int x, int y) {
    if (selected == null || tray[selected!] == null) return null;
    final shape = tray[selected!]!;
    if (!fits(shape, x, y)) return null;
    for (final c in shapes[shape]) {
      board[(y + c.y) * size + x + c.x] = shape + 1;
    }
    final rows = [
      for (var y = 0; y < size; y++)
        if (List.generate(size, (x) => board[y * size + x]).every((v) => v > 0))
          y,
    ];
    final cols = [
      for (var x = 0; x < size; x++)
        if (List.generate(size, (y) => board[y * size + x]).every((v) => v > 0))
          x,
    ];
    lastClearedRows = rows;
    lastClearedColumns = cols;
    lastClearedTiles = {
      for (var i = 0; i < board.length; i++)
        if (rows.contains(i ~/ size) || cols.contains(i % size)) i: board[i],
    };
    for (var i = 0; i < board.length; i++) {
      if (rows.contains(i ~/ size) || cols.contains(i % size)) board[i] = 0;
    }
    final lines = rows.length + cols.length;
    lastClearedCount = lines;
    lastCleanBoard = lines > 0 && board.every((v) => v == 0);
    if (lines > 0) {
      combo++;
      _idle = 0;
    } else if (combo > 0 && ++_idle >= streakTurns) {
      combo = 0;
      _idle = 0;
    }
    score +=
        shapes[shape].length * 10 +
        linePoints[min(lines, linePoints.length - 1)] +
        // Capped, now that a streak is easier to keep.
        (lines > 0 && combo > 1 ? min(combo, 8) * 75 : 0) +
        (lastCleanBoard ? cleanBoardPoints : 0);
    tray[selected!] = null;
    selected = null;
    if (tray.every((s) => s == null)) refill();
    return pieceCoins +
        lines * lineCoins +
        (lastCleanBoard ? cleanBoardCoins : 0);
  }

  /// This game went past the old record; reaching it exactly does not count.
  bool beaten = false;

  Map<String, dynamic> toJson() => {
    'board': board,
    'tray': tray,
    'score': score,
    'combo': combo,
    'idle': _idle,
    if (beaten) 'beaten': true,
  };
  void restore(Map<String, dynamic> json) {
    final b = List<int>.from(json['board'] as List);
    final t = List<int?>.from(json['tray'] as List);
    if (b.length != 64 ||
        b.any((v) => v < 0 || v > shapes.length) ||
        t.length != 3 ||
        t.any((v) => v != null && (v < 0 || v >= shapes.length))) {
      throw const FormatException('Invalid game');
    }
    board = b;
    // Upgrade an old single-block offer to the two-block piece without moving
    // any placed tiles or changing the remaining shape IDs.
    tray = t.map((shape) => shape == 0 ? 1 : shape).toList();
    selected = null;
    score = json['score'] as int;
    beaten = json['beaten'] == true;
    combo = json['combo'] as int? ?? 0;
    _idle = (json['idle'] as int? ?? 0).clamp(0, streakTurns - 1);
  }
}
