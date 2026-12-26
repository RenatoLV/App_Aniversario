import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'audio_settings_panel.dart';
import 'block_blaster_background.dart';
import 'block_blaster_stage.dart';
import 'cat_character.dart';
import 'coin_badge.dart';
import 'game.dart';
import 'game_audio.dart';
import 'game_pause_sheet.dart';
import 'game_result.dart';
import 'pc_controls.dart';
import 'store.dart';
import 'tablet_board.dart';

const tileColors = [
  Color(0xfff3e8ff),
  Color(0xffff6482),
  Color(0xffffbd3c),
  Color(0xff38df8b),
  Color(0xff32c8ff),
  Color(0xffbd7cff),
  Color(0xffff7b36),
  Color(0xfff5e94f),
  Color(0xffff8fd0),
  Color(0xff4fe3d0),
  Color(0xff8fa2ff),
  Color(0xffb6e35a),
  Color(0xffff9a8a),
  Color(0xffe08bff),
  Color(0xff6fd6a0),
  Color(0xffffcf70),
  Color(0xffff5f5f),
];

class BlockScreen extends StatefulWidget {
  final GameStore store;
  const BlockScreen({super.key, required this.store});
  @override
  State<BlockScreen> createState() => _BlockScreenState();
}

class _BlockScreenState extends State<BlockScreen>
    with TickerProviderStateMixin {
  late final BlockFx _fx = BlockFx(this);

  /// What you chose; without a choice, wide screens use their width.
  late bool? _wideChoice = store.prefs.getBool('ui.blocks.wide');
  bool get _wide =>
      _wideChoice ??
      MediaQuery.sizeOf(context).width >= TabletBoardLayout.minimumSplitWidth;

  bool _gameOverShown = false;
  CatKind _clearCat = CatKind.lady;
  int? _hover;
  double? _look;
  int _deal = 0;

  /// A finger would hide the piece, so it floats above it; a mouse does not.
  bool _touch = !RendererBinding.instance.mouseTracker.mouseIsConnected;
  final _boardKey = GlobalKey();
  GameStore get store => widget.store;

  void _playBlockSound(int lines, {bool clean = false}) {
    GameAudio.instance.play(lines > 0 ? GameSfx.clear : GameSfx.place);
    if (lines > 0) GameAudio.instance.play(GameSfx.kitten);
    if (clean || lines > 1 || lines > 0 && store.game.combo > 2) {
      GameAudio.instance.play(GameSfx.combo);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && store.game.over) _showGameOver();
    });
  }

  @override
  void dispose() {
    _fx.dispose();
    super.dispose();
  }

  void _place(int x, int y) {
    final g = store.game;
    final slot = g.selected;
    final shape = slot == null ? null : g.tray[slot];
    final before = g.score, record = store.best, beaten = g.beaten;
    if (shape == null || !store.place(x, y)) {
      HapticFeedback.lightImpact();
      return;
    }
    final lines = g.lastClearedCount;
    if (lines > 0) {
      _clearCat = _clearCat == CatKind.lady ? CatKind.maru : CatKind.lady;
    }
    final stage = blockStageOf(g.score);
    final move = BlockMove(
      placed: [
        for (final c in BlockGame.shapes[shape])
          (y + c.y) * BlockGame.size + x + c.x,
      ],
      color: shape + 1,
      points: g.score - before,
      cleared: g.lastClearedTiles,
      rows: g.lastClearedRows,
      columns: g.lastClearedColumns,
      combo: lines > 0 ? g.combo : 0,
      clean: g.lastCleanBoard,
      cat: _clearCat,
      shout: stage > blockStageOf(before)
          ? blockStages[stage].name
          : record > 0 && !beaten && g.beaten
          ? '¡Nuevo récord!'
          : null,
    );
    _fx.add(move);
    _playBlockSound(lines, clean: g.lastCleanBoard);
    if (lines > 1) {
      HapticFeedback.heavyImpact();
    } else if (lines == 1) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.selectionClick();
    }
    setState(() {
      _hover = null;
      if (g.tray.every((piece) => piece != null)) _deal++;
    });
    if (g.over) {
      Future.delayed(
        Duration(milliseconds: math.max(1000, (move.life * 1000).round())),
        () {
          if (mounted && store.game.over) _showGameOver();
        },
      );
    }
  }

  Future<void> _showGameOver() async {
    if (_gameOverShown || !mounted) return;
    _gameOverShown = true;
    unawaited(HapticFeedback.mediumImpact());
    final choice = await showDialog<int>(
      context: context,
      barrierColor: const Color(0xee130b2a),
      builder: (dialogContext) => _GameOverDialog(
        score: store.game.score,
        best: store.best,
        record: store.game.beaten,
        coins: store.coins,
        onKeep: store.game.beaten
            ? () => store.keepMoment(
                '🧩 ¡Nuevo récord en Block Blaster: ${store.game.score} puntos!',
              )
            : null,
        onAgain: () => Navigator.pop(dialogContext, 1),
        onHome: () => Navigator.pop(dialogContext, 2),
      ),
    );
    if (!mounted) return;
    // Also when dismissed: "Nueva partida" must be able to end again.
    setState(() => _gameOverShown = false);
    if (choice == 1) {
      _newGame();
    } else if (choice == 2) {
      Navigator.pop(context);
    }
  }

  void _newGame() {
    _fx.clear();
    _deal++;
    store.newGame();
  }

  void _options() => showGameOptions(
    context,
    dark: true,
    message: 'Tu partida se guarda sola.',
    restartLabel: 'Nueva partida',
    onRestart: _askNewGame,
    onExit: () => Navigator.pop(context),
  );

  Future<void> _askNewGame() async {
    final g = store.game;
    if (g.score > 0 && !g.over) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('¿Empezar otra partida?'),
          content: const Text(
            'Conservas monedas y récord. Se vaciará este tablero.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Seguir jugando'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Nueva partida'),
            ),
          ],
        ),
      );
      if (yes != true || !mounted) return;
    }
    _newGame();
  }

  static Size _pieceSize(int shape, double step) {
    final cells = BlockGame.shapes[shape];
    return Size(
      (cells.map((c) => c.x).reduce(math.max) + 1) * step,
      (cells.map((c) => c.y).reduce(math.max) + 1) * step,
    );
  }

  /// The mouse shows what a tap on that tile would do.
  void _aim(Offset? at, double step) {
    final g = store.game;
    final shape = g.selected == null ? null : g.tray[g.selected!];
    int? cell;
    if (at != null && shape != null) {
      final x = at.dx ~/ step, y = at.dy ~/ step;
      if (at.dx >= 0 && at.dy >= 0 && x < 8 && y < 8) {
        cell = BlockGhost.at(g, shape, y * 8 + x);
      }
    }
    if (cell == _hover) return;
    setState(() {
      _hover = cell;
      _look = cell == null ? null : (cell % 8 - 3) / 4;
    });
  }

  void _tapTile(int tile) {
    final g = store.game;
    final shape = g.selected == null ? null : g.tray[g.selected!];
    final cell = shape == null ? null : BlockGhost.at(g, shape, tile);
    _place((cell ?? tile) % 8, (cell ?? tile) ~/ 8);
  }

  /// Free cell nearest to the floating piece, not to the finger.
  int? _snap(DragTargetDetails<int> details, double step) {
    final box = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    final shape = store.game.tray[details.data];
    if (box == null || shape == null) return null;
    final at = box.globalToLocal(details.offset) / step;
    return BlockGhost.snap(store.game, shape, at.dx, at.dy);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final g = store.game;
      final size = MediaQuery.sizeOf(context);
      final safe = MediaQuery.paddingOf(context);
      final wide = canExpandBoard(context) && _wide;
      final width = math.min(
        size.width - safe.horizontal,
        wide ? 1180.0 : 520.0,
      );
      final split = wide && width >= TabletBoardLayout.minimumSplitWidth;
      final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final available =
          width -
          32 -
          (split ? TabletBoardLayout.panelWidth + TabletBoardLayout.gap : 0);
      final heightBudget = size.height - safe.vertical - (split ? 96 : 250);
      final compactBody = size.height - safe.vertical - kToolbarHeight - 24;
      final mobileBoardMax = (compactBody - 256).clamp(190.0, 520.0);
      final boardSize = wide
          ? math.min(
              math.min(700.0, available),
              // The single-column layout can scroll on shorter tablets.
              split ? heightBudget : math.max(520.0, heightBudget),
            )
          : math.min(available, mobileBoardMax);
      final boardStep = (boardSize - 18) / 8;
      // Tall phones have room to spare: bigger pieces are easier to grab.
      final double spare = split || textScale > 1.2
          ? 0
          : math.max(0, compactBody - 256 - boardSize);
      final trayHeight = 82 + math.min<double>(spare * .35, 46);
      // Only while everything is in sight: the closing message and very short
      // screens need to scroll down to "Nueva partida".
      final lockPortraitScroll =
          !wide && textScale < 1.5 && !g.over && compactBody >= 256 + 190;
      final stage = blockStageOf(g.score);
      final glow = blockStages[stage].glow;
      return EscapeShortcut(
        onEscape: _options,
        child: Scaffold(
          backgroundColor: const Color(0xff211342),
          appBar: AppBar(
            title: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'BLOCK BLASTER MARU EDITIONS',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1,
                  color: Colors.white,
                ),
              ),
            ),
            actions: [
              if (canExpandBoard(context))
                TabletBoardToggle(
                  expanded: _wide,
                  onToggle: () {
                    setState(() => _wideChoice = !_wide);
                    store.prefs.setBool('ui.blocks.wide', _wideChoice!);
                  },
                ),
              IconButton(
                key: const ValueKey('blocks-options'),
                tooltip: 'Opciones',
                onPressed: _options,
                icon: const Icon(Icons.pause_circle_outline_rounded),
              ),
              const AudioSettingsButton(color: Colors.white),
            ],
            backgroundColor: const Color(0xff38206c),
            foregroundColor: Colors.white,
          ),
          body: BlockBlasterBackground(
            // The whole screen receives the piece: at the edges its middle
            // floats outside the board, and the magnet still has to work.
            child: DragTarget<int>(
              onWillAcceptWithDetails: (details) =>
                  details.data >= 0 &&
                  details.data < 3 &&
                  g.tray[details.data] != null,
              onMove: (details) {
                final cell = _snap(details, boardStep);
                if (cell == _hover) return;
                if (cell != null) HapticFeedback.selectionClick();
                setState(() {
                  _hover = cell;
                  if (cell != null) _look = (cell % 8 - 3) / 4;
                });
              },
              onLeave: (_) => setState(() => _hover = null),
              onAcceptWithDetails: (details) {
                final cell = _snap(details, boardStep);
                if (cell == null) return;
                store.selectPiece(details.data);
                _place(cell % 8, cell ~/ 8);
              },
              builder: (context, _, _) => Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: width),
                  child: TabletBoardLayout(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      wide ? 12 : 8,
                      16,
                      wide ? 24 : 10,
                    ),
                    physics: lockPortraitScroll
                        ? const NeverScrollableScrollPhysics()
                        : null,
                    split: split,
                    header: [
                      _scoreRow(g, glow),
                      if (split) ...[
                        const SizedBox(height: 12),
                        Text(
                          g.selected == null
                              ? 'Arrastra una pieza al tablero, o elígela y toca dónde colocarla.'
                              : 'Toca una casilla para colocar la pieza elegida.',
                          style: const TextStyle(
                            color: Color(0xfff0e8ff),
                            fontSize: 13,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      Center(
                        child: SizedBox(
                          width: split ? null : boardSize,
                          child: BlockCatPerch(
                            fx: _fx,
                            combo: g.combo,
                            left: g.streakLeft,
                            look: _look,
                            color: glow,
                          ),
                        ),
                      ),
                    ],
                    board: Center(child: _board(g, boardSize, stage)),
                    controls: [
                      SizedBox(height: 10 + math.min<double>(spare * .15, 20)),
                      Row(
                        children: [
                          for (var t = 0; t < 3; t++)
                            Expanded(
                              child: SizedBox(
                                height: trayHeight,
                                child: g.tray[t] == null
                                    ? null
                                    : g.over || g.hasRoom(g.tray[t]!)
                                    ? _trayPiece(g, t, boardStep, trayHeight)
                                    : _NoRoom(
                                        child: _trayPiece(
                                          g,
                                          t,
                                          boardStep,
                                          trayHeight,
                                        ),
                                      ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      if (g.over)
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xff452261),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(color: const Color(0xffffb94e)),
                          ),
                          child: const Text(
                            '¡Buen intento, michi! No quedan movimientos. Tus monedas y tu récord se guardaron.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              height: 1.45,
                            ),
                          ),
                        ),
                      Center(
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xff54e7f3),
                          ),
                          onPressed: _askNewGame,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('NUEVA PARTIDA'),
                        ),
                      ),
                      const KeyboardHint(
                        'Arrastra una pieza o haz clic en ella y luego en el tablero · Esc: opciones',
                        dark: true,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _scoreRow(BlockGame g, Color glow) {
    Widget side(Widget icon, String value, String label, Alignment align) =>
        Expanded(
          child: Semantics(
            label: '$label $value',
            excludeSemantics: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: align,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  icon,
                  const SizedBox(width: 5),
                  Text(
                    value,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Color(0xffffdf7c),
                      fontSize: 18,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
    return Row(
      children: [
        side(
          const Icon(
            Icons.emoji_events_rounded,
            color: Color(0xffffdf7c),
            size: 22,
          ),
          chileanNumber(store.best),
          'Récord',
          Alignment.centerLeft,
        ),
        Expanded(
          flex: 2,
          child: Center(
            child: BlockScore(score: g.score, glow: glow),
          ),
        ),
        side(
          const CoinIcon(size: 22),
          chileanNumber(store.coins),
          'Monedas',
          Alignment.centerRight,
        ),
      ],
    );
  }

  Widget _board(BlockGame g, double boardSize, int stage) {
    final still = MediaQuery.disableAnimationsOf(context);
    final step = (boardSize - 18) / 8;
    final glow = blockStages[stage].glow;
    final piece = g.selected == null ? null : g.tray[g.selected!];
    final ghost =
        _hover == null ||
            piece == null ||
            !g.fits(piece, _hover! % 8, _hover! ~/ 8)
        ? null
        : BlockGhost(g, piece, _hover! % 8, _hover! ~/ 8);
    return SizedBox.square(
      key: const ValueKey('block-board-area'),
      dimension: boardSize,
      child: AnimatedBuilder(
        animation: _fx,
        builder: (context, child) => Transform.translate(
          offset: still ? Offset.zero : _fx.push,
          child: child,
        ),
        child: AnimatedContainer(
          duration: Duration(milliseconds: still ? 0 : 600),
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: Color.lerp(blockStages[stage].deep, Colors.black, .3),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: glow, width: 2),
            boxShadow: [
              BoxShadow(color: glow.withValues(alpha: .38), blurRadius: 22),
            ],
          ),
          child: MouseRegion(
            cursor: g.selected == null
                ? MouseCursor.defer
                : SystemMouseCursors.click,
            onHover: (event) => _aim(event.localPosition, step),
            onExit: (_) => _aim(null, step),
            child: Stack(
              key: _boardKey,
              clipBehavior: Clip.none,
              fit: StackFit.expand,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(end: g.over ? 1 : 0),
                  duration: Duration(milliseconds: still || !g.over ? 0 : 850),
                  builder: (context, lost, _) => RepaintBoundary(
                    child: CustomPaint(
                      painter: BlockBoardPainter(
                        fx: _fx,
                        board: g.board,
                        colors: tileColors,
                        stage: stage,
                        ghost: ghost,
                        lost: lost,
                        still: still,
                      ),
                    ),
                  ),
                ),
                GridView.builder(
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 64,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 8,
                  ),
                  itemBuilder: (context, i) => Semantics(
                    label:
                        'Casilla ${i % 8 + 1}, ${i ~/ 8 + 1}${g.board[i] > 0 ? ', ocupada' : ''}',
                    button: true,
                    child: GestureDetector(
                      key: ValueKey('tile-$i'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _tapTile(i),
                    ),
                  ),
                ),
                IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: BlockPartyPainter(
                        fx: _fx,
                        colors: tileColors,
                        outfits: {
                          for (final cat in CatKind.values)
                            cat: CatCareScope.outfitOf(context, cat),
                        },
                        still: still,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _pointer(PointerEvent event) {
    final touch = event.kind != ui.PointerDeviceKind.mouse;
    if (touch != _touch) setState(() => _touch = touch);
  }

  Widget _trayPiece(BlockGame g, int t, double step, double tall) {
    final shape = g.tray[t]!;
    final piece = _pieceSize(shape, step);
    // Like the board, a piece without room says so before you try it.
    final usable = g.hasRoom(shape);
    final rise = _touch ? piece.height / 2 + 48 : 0.0;
    final still = MediaQuery.disableAnimationsOf(context);
    final selected = g.selected == t;
    final longest = BlockGame.shapes[shape]
        .map((c) => math.max(c.x, c.y) + 1)
        .reduce(math.max);
    final mini = math.min(step * .72, (tall - 20) / math.max(3.2, longest));
    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 170),
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: const Color(0xff2a1f4c).withValues(alpha: selected ? .95 : .6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected ? const Color(0xffffe28a) : const Color(0x557157a5),
          width: 2,
        ),
      ),
      alignment: Alignment.center,
      child: Opacity(
        opacity: usable ? 1 : .32,
        child: CustomPaint(
          size: _pieceSize(shape, mini),
          painter: _PiecePainter(shape),
        ),
      ),
    );
    return Semantics(
      key: ValueKey('block-piece-$t'),
      button: true,
      selected: selected,
      label:
          'Pieza ${t + 1}, ${BlockGame.shapes[shape].length} bloques${usable ? '' : ', no cabe'}',
      child: MouseRegion(
        onEnter: _pointer,
        child: Listener(
          onPointerHover: _pointer,
          onPointerDown: _pointer,
          child: Draggable<int>(
            data: t,
            // What does not fit anywhere stays in the tray.
            maxSimultaneousDrags: usable ? 1 : 0,
            dragAnchorStrategy: (_, _, _) =>
                Offset(piece.width / 2, piece.height / 2 + rise),
            feedbackOffset: Offset(0, -rise),
            onDragStarted: () => store.selectPiece(t),
            onDragEnd: (_) => setState(() {
              _hover = null;
              _look = null;
            }),
            feedback: TweenAnimationBuilder<double>(
              tween: Tween(begin: still ? 1 : .62, end: 1),
              duration: const Duration(milliseconds: 110),
              curve: Curves.easeOut,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: CustomPaint(size: piece, painter: _PiecePainter(shape)),
            ),
            childWhenDragging: const SizedBox.expand(),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: usable ? () => store.selectPiece(t) : null,
              child: TweenAnimationBuilder<double>(
                key: ValueKey('$_deal-$t'),
                tween: Tween(begin: still ? 1 : 0, end: 1),
                duration: Duration(milliseconds: 260 + t * 90),
                curve: Curves.easeOutBack,
                builder: (context, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: card,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A piece that has nowhere to go right now.
class _NoRoom extends StatelessWidget {
  const _NoRoom({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      Opacity(opacity: .45, child: child),
      Positioned(
        left: 2,
        right: 2,
        bottom: 0,
        child: IgnorePointer(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xff452261),
                borderRadius: BorderRadius.circular(9),
              ),
              child: const Text(
                'Sin espacio',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

class _PiecePainter extends CustomPainter {
  const _PiecePainter(this.shape);
  final int shape;

  @override
  void paint(Canvas canvas, Size size) {
    final cells = BlockGame.shapes[shape];
    final step = size.width / (cells.map((c) => c.x).reduce(math.max) + 1);
    for (final cell in cells) {
      paintBlockTile(
        canvas,
        Rect.fromLTWH(cell.x * step + 1, cell.y * step + 1, step - 2, step - 2),
        tileColors[shape + 1],
      );
    }
  }

  @override
  bool shouldRepaint(_PiecePainter old) => old.shape != shape;
}

class _GameOverDialog extends StatelessWidget {
  final int score, best, coins;
  final bool record;
  final VoidCallback onAgain, onHome;
  const _GameOverDialog({
    required this.score,
    required this.best,
    required this.record,
    required this.coins,
    required this.onAgain,
    required this.onHome,
    this.onKeep,
  });
  final Future<void> Function()? onKeep;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    insetPadding: const EdgeInsets.all(18),
    child: GameResultCard(
      game: ResultTheme.blocks,
      victory: record,
      title: '¡Otra pieza, michi!',
      detail: 'Block Blaster · No quedan espacios para estas piezas',
      stat: '$score puntos',
      caption:
          '${record ? '¡Nuevo récord!' : 'Récord: $best'}\n${coinsText(coins)} para tus premios.',
      onKeep: onKeep,
      again: 'Otra partida',
      onAgain: onAgain,
      onHome: onHome,
    ),
  );
}
