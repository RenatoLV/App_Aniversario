import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'cat_character.dart';
import 'christmas_decor.dart';
import 'match3.dart';
import 'store.dart';
import 'game_audio.dart';
import 'audio_settings_panel.dart';
import 'game_result.dart';
import 'paw_background.dart';
import 'tablet_board.dart';

part 'sweet_effects.dart';

const _sweetColors = [
  Color(0xffff749d),
  Color(0xffffa95e),
  Color(0xffffd36c),
  Color(0xff65d3b0),
  Color(0xff72caff),
  Color(0xffb999ff),
];

class SweetScreen extends StatefulWidget {
  final GameStore store;
  const SweetScreen({super.key, required this.store});
  @override
  State<SweetScreen> createState() => _SweetScreenState();
}

class _SweetScreenState extends State<SweetScreen>
    with TickerProviderStateMixin {
  late SweetGame _game;
  int _paidBlasts = 0;
  late SweetFrame _frame;
  late final AnimationController _effects;
  late final AnimationController _power;
  bool _reduceMotion = false;
  late bool _wide = widget.store.prefs.getBool('ui.sweet.wide') ?? false;
  int _effectVariant = 0;
  bool _busy = false;
  bool _resultShown = false;
  int? _selected;
  String _booster = '';
  Offset? _dragStart;
  ({_SweetPower action, int from, int to})? _powerEffect;
  @override
  void initState() {
    super.initState();
    _effects = AnimationController(vsync: this, value: 1);
    _power = AnimationController(vsync: this, value: 1);
    _game = SweetGame(seed: DateTime.now().millisecondsSinceEpoch & 0xffffffff);
    try {
      final raw = widget.store.prefs.getString('sweet.v1');
      if (raw != null) {
        final saved = jsonDecode(raw) as Map<String, dynamic>;
        _game = SweetGame.fromJson(saved);
        final paid = saved['paidBlasts'];
        if (paid is int) _paidBlasts = paid.clamp(0, _game.explosions);
      }
    } catch (_) {
      /* Keep the new board if a saved board is damaged. */
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_game.won || _game.lost) _showResult();
    });
    _frame = SweetFrame(
      _game,
      _game.won
          ? SweetPhase.victory
          : _game.lost
          ? SweetPhase.defeat
          : SweetPhase.input,
      'Desliza una ficha hacia su vecina para combinar 3.',
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _effects.value = 1;
      _power.value = 1;
      _powerEffect = null;
    }
  }

  @override
  void dispose() {
    _effects.dispose();
    _power.dispose();
    super.dispose();
  }

  void _playPower(_SweetPower action, int from, int to) {
    if (_reduceMotion) return;
    _powerEffect = (action: action, from: from, to: to);
    _power.duration = Duration(
      milliseconds: switch (action) {
        _SweetPower.hammer => 430,
        _SweetPower.switchTiles => 350,
        _SweetPower.extraMoves => 560,
      },
    );
    _power.forward(from: 0);
  }

  Future<void> _save() async {
    try {
      for (var i = _paidBlasts + 1; i <= _game.explosions; i++) {
        await widget.store.rewardGameCoins('sweet:${_game.id}:blast:$i', 5);
        if (widget.store.saveError != null) {
          throw StateError('Premio pendiente');
        }
        _paidBlasts = i;
      }
      if (_game.won) {
        await widget.store.rewardGameCoins('sweet:${_game.id}:win', 100);
      }
      for (final level in [5, 10]) {
        if (_game.level >= level) {
          await widget.store.unlockAchievement('sweet:$level');
        }
      }
      if (_game.score > (widget.store.prefs.getInt('sweet.best') ?? 0)) {
        await widget.store.prefs.setInt('sweet.best', _game.score);
      }
      final ok = await widget.store.prefs.setString(
        'sweet.v1',
        jsonEncode({..._game.toJson(), 'paidBlasts': _paidBlasts}),
      );
      if (!ok) throw StateError('save');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo guardar la partida.')),
        );
      }
    }
  }

  Future<void> _play(int a, int b) async {
    if (_busy || _game.won || _game.lost) return;
    if (!_game.cells[a].movable || !_game.cells[b].movable) {
      setState(
        () => _frame = SweetFrame(
          _game,
          SweetPhase.input,
          'Esa ficha está bloqueada. Prueba otra dirección.',
        ),
      );
      return;
    }
    GameAudio.instance.play(GameSfx.place);
    final free = _booster == 'switch';
    final moved = _game.move(a, b, free: free);
    if (moved) {
      if (free) _playPower(_SweetPower.switchTiles, a, b);
      _booster = '';
    }
    _selected = null;
    await _replay(
      caption: moved ? null : 'Sin combinación: conservas el movimiento.',
    );
  }

  Future<void> _replay({String? caption}) async {
    setState(() => _busy = true);
    await _save();
    var signalledClear = false;
    for (final frame in _game.frames) {
      if (!mounted) return;
      if (frame.phase == SweetPhase.clear ||
          frame.phase == SweetPhase.enchant) {
        if (!_reduceMotion || !signalledClear) {
          GameAudio.instance.play(
            frame.phase == SweetPhase.enchant ? GameSfx.reveal : GameSfx.clear,
          );
          HapticFeedback.lightImpact();
          signalledClear = true;
        }
      }
      if (_reduceMotion) continue;
      final duration = _sweetPhaseDuration(frame);
      if (duration == Duration.zero) continue;
      setState(() {
        _frame = frame;
        if (_hasSweetEffect(frame.phase)) _effectVariant++;
      });
      _effects.duration = duration;
      _effects.forward(from: 0);
      await Future<void>.delayed(duration);
    }
    if (!mounted) return;
    if (_game.won) GameAudio.instance.play(GameSfx.kitten);
    setState(() {
      _busy = false;
      _frame = SweetFrame(
        _game,
        _game.won
            ? SweetPhase.victory
            : _game.lost
            ? SweetPhase.defeat
            : SweetPhase.input,
        _game.won
            ? '¡Nivel superado! +100 monedas 🐾'
            : _game.lost
            ? '¡Maru y Lady creen en ti! Inténtalo otra vez.'
            : caption ?? 'Desliza una ficha hacia su vecina para combinar 3.',
      );
    });
    if (_game.won || _game.lost) _showResult();
  }

  Future<void> _showResult() async {
    if (_resultShown || !mounted) return;
    _resultShown = true;
    final layers = _game.jellyLeft;
    final cells = _game.cells.where((c) => c.jelly > 0).length;
    final total = math.max(_game.initialJelly, layers);
    final cleared = total - layers;
    final progress = '$cleared de $total capas despejadas';
    final next = await showGameResult(
      context,
      game: ResultTheme.sweet,
      victory: _game.won,
      title: _game.won ? '¡Dulce victoria!' : '¡Una combinación más!',
      detail: 'Candy Churu Cat · Nivel ${_game.level}',
      stat: '${_game.score} puntos',
      objective: Column(
        children: [
          Text(
            progress,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: Color(0xff70415b),
            ),
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: cleared / total,
            semanticsLabel: 'Gelatina despejada',
            semanticsValue: progress,
            minHeight: 8,
            borderRadius: BorderRadius.circular(6),
            color: const Color(0xff984273),
            backgroundColor: const Color(0xffeedbe7),
          ),
        ],
      ),
      caption: _game.won
          ? '¡Gelatinas despejadas! +100 monedas. Recuperas un poder de cada tipo para el siguiente nivel.'
          : 'Te ${layers == 1 ? 'faltó 1 capa' : 'faltaron $layers capas'} en $cells ${cells == 1 ? 'casilla' : 'casillas'}. Tus poderes restantes se conservan al reintentar.',
      again: _game.won ? 'Siguiente nivel' : 'Reintentar',
    );
    if (!mounted) return;
    if (next == true) {
      await _restart(next: _game.won);
    } else {
      Navigator.pop(context);
    }
  }

  void _tap(int i) {
    if (_busy || _game.won || _game.lost) return;
    if (_booster == 'hammer') {
      if (_game.hammer(i)) {
        _booster = '';
        _selected = null;
        _playPower(_SweetPower.hammer, i, i);
        _replay();
      }
      return;
    }
    if (!_game.cells[i].movable) return;
    if (_selected != null && _game.adjacent(_selected!, i)) {
      _play(_selected!, i);
    } else {
      setState(() => _selected = _selected == i ? null : i);
    }
  }

  void _swipe(int i, Offset end) {
    if (_dragStart == null ||
        _busy ||
        _game.won ||
        _game.lost ||
        _booster == 'hammer') {
      return;
    }
    final delta = end - _dragStart!;
    if (delta.distance < 12) return;
    // Wait for a clear axis instead of guessing on a diagonal gesture.
    if (math.max(delta.dx.abs(), delta.dy.abs()) <
        math.min(delta.dx.abs(), delta.dy.abs()) * 1.25) {
      return;
    }
    _dragStart = null; // At most one adjacent swap per continuous drag.
    final x = i % 9, y = i ~/ 9;
    final dx = delta.dx.abs() > delta.dy.abs() ? delta.dx.sign.toInt() : 0;
    final dy = dx == 0 ? delta.dy.sign.toInt() : 0;
    if (x + dx < 0 || x + dx > 8 || y + dy < 0 || y + dy > 8) return;
    _play(i, (y + dy) * 9 + x + dx);
  }

  Future<void> _restart({bool next = false}) async {
    if (_busy) return;
    if (!next && !_game.lost && !_game.won) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('¿Reiniciar este nivel?'),
          content: const Text(
            'Comenzarás con un tablero nuevo y los potenciadores del nivel.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Seguir jugando'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Reiniciar'),
            ),
          ],
        ),
      );
      if (yes != true || !mounted) return;
    }
    setState(() {
      _paidBlasts = 0;
      _game = SweetGame(
        level: _game.level + (next ? 1 : 0),
        seed: DateTime.now().millisecondsSinceEpoch & 0xffffffff,
        hammers: _game.hammers + (next ? 1 : 0),
        switches: _game.switches + (next ? 1 : 0),
        extraMoves: _game.extraMoves + (next ? 1 : 0),
      );
      _resultShown = false;
      _selected = null;
      _booster = '';
      _powerEffect = null;
      _power.value = 1;
      _effects.value = 1;
      _frame = SweetFrame(
        _game,
        SweetPhase.input,
        '¡Nuevos premios para nuestros bigotes!',
      );
    });
    await _save();
  }

  void _help() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Candy Churu Cat'),
      content: const SingleChildScrollView(
        child: Text(
          'Desliza un premio a una casilla vecina o toca dos casillas. Combina 3 del mismo tipo para limpiar gelatina. Un intercambio sin combinación vuelve atrás sin gastar turno.\n\n'
          '4 en línea: premio rayado que limpia una fila o columna.\n5 en L/T: regalo envuelto, dos explosiones.\n5 en línea: ovillo mágico que elimina un color.\n\n'
          'Combina dos especiales: rayados forman una cruz; rayado y envuelto limpian 3 filas y columnas; dos envueltos explotan dos veces en 5×5. Ovillo y rayado convierten un color en rayados; ovillo y envuelto activan regalos y otro color; dos ovillos limpian todo.\n\n'
          'Nivel 2: glaseado y lazos. Nivel 3: doble gelatina y chocolate que crece si no lo eliminas. Nivel 4: huecos. Combina junto al glaseado o chocolate; combina un premio atrapado para liberar su lazo.\n\n'
          'Cada explosión de dulces da 5 monedas y completar un nivel da 100. Llegar a los niveles 5 y 10 desbloquea logros de premio único.\n\nCada nivel trae 3 martillos, 2 cambios libres y un +5. El martillo y el cambio libre no gastan turno. Limpia toda la gelatina para ganar y convertir los movimientos sobrantes en una fiesta de rayados.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('¡A jugar!'),
        ),
      ],
    ),
  );

  Offset _tileOrigin(int i) {
    var source = _frame.tileSources[i];
    if ((_frame.phase == SweetPhase.swap || _frame.phase == SweetPhase.input) &&
        _frame.affected.length == 2 &&
        _frame.affected.contains(i)) {
      source = _frame.affected.firstWhere((n) => n != i);
    }
    if (source != null) {
      return Offset(
        (source % 9 - i % 9).toDouble(),
        (source ~/ 9 - i ~/ 9).toDouble(),
      );
    }
    return _frame.phase == SweetPhase.spawn &&
            _frame.affected.contains(i) &&
            _frame.cells[i].color >= 0
        ? const Offset(0, -.45)
        : Offset.zero;
  }

  Widget _mascot(CatKind kind) {
    final side = kind == CatKind.maru ? 1.0 : -1.0;
    final cat = CatActor(
      cat: kind,
      size: 64,
      action: CatAction.blocks,
      active: _busy || _game.won,
      focus: .24 * side,
      showLabel: false,
    );
    final reacting = !_reduceMotion && _hasSweetEffect(_frame.phase);
    return AnimatedBuilder(
      animation: reacting ? _effects : kAlwaysDismissedAnimation,
      child: cat,
      builder: (_, child) {
        final t = reacting ? _effects.value : 0.0;
        final hop = math.sin(t * math.pi);
        final sway = math.sin(t * math.pi * 2) * side;
        final (offset, angle) = switch ((_frame.phase, _frame.effect)) {
          (SweetPhase.victory, _) => (
            Offset(side * 3 * sway.abs(), -12 * hop * (.65 + .35 * sway)),
            sway * .13,
          ),
          (SweetPhase.shuffle, _) => (Offset(side * 5 * hop, 0), sway * .15),
          (_, SweetEffect.striped) => (
            Offset(side * 8 * hop, -3 * hop),
            sway * .08,
          ),
          (_, SweetEffect.wrapped) => (Offset(0, -10 * hop), side * hop * .15),
          (_, SweetEffect.bomb || SweetEffect.fusion) => (
            Offset(side * 4 * sway.abs(), -8 * hop),
            sway * .19,
          ),
          _ => (Offset(0, -5 * hop), sway * .08),
        };
        // Reuse the board's timing so each cat reacts and settles with the move.
        final delayed = t - side * .09 * hop;
        final rebound = math.sin(delayed * math.pi * 2).abs() * hop;
        final (accent, tilt, squash) = switch ((_effectVariant + 3) % 4) {
          1 => (
            Offset(0, -(kind == CatKind.maru ? 4 : 6) * rebound),
            side * .07 * rebound,
            -.035 * rebound,
          ),
          2 => (Offset(side * 3 * hop, 2 * hop), side * .12 * hop, .08 * hop),
          3 => (
            Offset(side * 3 * math.sin(t * math.pi * 3) * hop, -3 * rebound),
            .10 * sway * hop,
            -.045 * rebound,
          ),
          _ => (Offset.zero, 0.0, 0.0),
        };
        return Transform.translate(
          offset: offset + accent,
          transformHitTests: false,
          child: Transform.rotate(
            angle: angle + tilt,
            transformHitTests: false,
            child: Transform.scale(
              scaleX: 1 + squash * .55,
              scaleY: 1 - squash,
              transformHitTests: false,
              child: child,
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final jelly = _frame.cells.fold(0, (n, c) => n + c.jelly);
    final wide = canExpandBoard(context) && _wide;
    final ended = !_busy && (_game.won || _game.lost);
    return Scaffold(
      backgroundColor: const Color(0xfffff5ed),
      appBar: AppBar(
        backgroundColor: const Color(0xfffff5ed),
        title: const Text('Candy Churu Cat'),
        actions: [
          if (canExpandBoard(context))
            TabletBoardToggle(
              expanded: _wide,
              onToggle: () {
                setState(() => _wide = !_wide);
                widget.store.prefs.setBool('ui.sweet.wide', _wide);
              },
            ),
          const AudioSettingsButton(),
          IconButton(
            tooltip: 'Cómo jugar',
            onPressed: _help,
            icon: const Icon(Icons.help_outline),
          ),
          IconButton(
            tooltip: 'Reiniciar nivel',
            onPressed: _busy ? null : () => _restart(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: PawBackground(
        wallpaper: PawWallpaper.candy,
        decoration: const _SweetBackground(),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: wide ? 1180 : 500),
              child: LayoutBuilder(
                builder: (context, c) {
                  final split =
                      wide && c.maxWidth >= TabletBoardLayout.minimumSplitWidth;
                  final available =
                      c.maxWidth -
                      24 -
                      (split
                          ? TabletBoardLayout.panelWidth + TabletBoardLayout.gap
                          : 0);
                  final boardSize = math.min(
                    available,
                    wide
                        ? math.min(700.0, c.maxHeight - (split ? 24 : 230))
                        : math.max(220.0, c.maxHeight - 290),
                  );
                  final moving = <int, Offset>{};
                  if (!_reduceMotion) {
                    for (var i = 0; i < _frame.cells.length; i++) {
                      final offset = _tileOrigin(i);
                      if (offset != Offset.zero) moving[i] = offset;
                    }
                  }
                  final mascots =
                      !_reduceMotion &&
                          _frame.phase == SweetPhase.clear &&
                          (_frame.chain > 1 ||
                              _frame.effect != SweetEffect.match)
                      ? <CatPainter>[
                          MaruPainter(
                            outfit: CatCareScope.outfitOf(
                              context,
                              CatKind.maru,
                            ),
                          ),
                          LadyPainter(
                            outfit: CatCareScope.outfitOf(
                              context,
                              CatKind.lady,
                            ),
                          ),
                        ]
                      : const <CatPainter>[];
                  return TabletBoardLayout(
                    padding: const EdgeInsets.all(12),
                    split: split,
                    header: [
                      Row(
                        children: [
                          _mascot(CatKind.maru),
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  'NIVEL ${_game.level}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    letterSpacing: 2,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xff73435b),
                                  ),
                                ),
                                const Text(
                                  'Una fiesta de patitas',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 18,
                                  ),
                                ),
                                Text(
                                  '${_frame.score} puntos',
                                  style: const TextStyle(
                                    color: Color(0xff805c74),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _mascot(CatKind.lady),
                        ],
                      ),
                      AnimatedBuilder(
                        animation: widget.store,
                        builder: (context, _) => Container(
                          key: const ValueKey('sweet-wallet'),
                          margin: const EdgeInsets.only(top: 8, bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xfffff3c5), Color(0xffffdfa1)],
                            ),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: const Color(0xfffffff1),
                              width: 2,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x18a35c47),
                                blurRadius: 12,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.monetization_on_rounded,
                                color: Color(0xffc9821d),
                                size: 28,
                              ),
                              const SizedBox(width: 9),
                              const Flexible(
                                child: Text(
                                  'Tu monedero',
                                  style: TextStyle(
                                    color: Color(0xff78512c),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      '${widget.store.coins}',
                                      key: const ValueKey(
                                        'sweet-wallet-balance',
                                      ),
                                      style: const TextStyle(
                                        color: Color(0xff78512c),
                                        fontSize: 21,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Expanded(
                            child: _stat(
                              '🍮',
                              '$jelly',
                              jelly == 1 ? 'capa' : 'capas',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: _movementStat()),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                    board: Center(
                      child: SizedBox(
                        key: const ValueKey("sweet-board-area"),
                        width: boardSize,
                        height: boardSize,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                color: const Color(0xff573f66),
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x30573f66),
                                    blurRadius: 14,
                                    offset: Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: MediaQuery(
                                data: MediaQuery.of(context).copyWith(
                                  // Small tiles need a shorter drag threshold than page scrolling.
                                  gestureSettings: const DeviceGestureSettings(
                                    touchSlop: 6,
                                  ),
                                ),
                                child: GridView.builder(
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount: 81,
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: 9,
                                        crossAxisSpacing: 2,
                                        mainAxisSpacing: 2,
                                      ),
                                  itemBuilder: (context, i) {
                                    final cell = _frame.cells[i];
                                    final clearing =
                                        _frame.phase == SweetPhase.clear &&
                                        _frame.affected.contains(i);
                                    return Semantics(
                                      label:
                                          'Fila ${i ~/ 9 + 1}, columna ${i % 9 + 1}, ${cell.hole
                                              ? 'hueco'
                                              : cell.chocolate
                                              ? 'chocolate'
                                              : cell.frosting > 0
                                              ? 'glaseado'
                                              : _sweetNames[cell.color.clamp(0, 6)]}',
                                      button: !cell.hole,
                                      child: GestureDetector(
                                        key: ValueKey('sweet-tile-$i'),
                                        behavior: HitTestBehavior.opaque,
                                        dragStartBehavior:
                                            DragStartBehavior.down,
                                        onTap: () => _tap(i),
                                        onPanStart: (d) => _dragStart =
                                            !_busy &&
                                                !_game.won &&
                                                !_game.lost &&
                                                _booster != 'hammer'
                                            ? d.globalPosition
                                            : null,
                                        onPanEnd: (_) => _dragStart = null,
                                        onPanCancel: () => _dragStart = null,
                                        onPanUpdate: (d) =>
                                            _swipe(i, d.globalPosition),
                                        child: AnimatedScale(
                                          scale: clearing ? .78 : 1,
                                          duration: _reduceMotion
                                              ? Duration.zero
                                              : const Duration(
                                                  milliseconds: 170,
                                                ),
                                          curve: Curves.easeInOutCubic,
                                          child: AnimatedContainer(
                                            duration: _reduceMotion
                                                ? Duration.zero
                                                : const Duration(
                                                    milliseconds: 155,
                                                  ),
                                            decoration: BoxDecoration(
                                              color: cell.hole
                                                  ? Colors.transparent
                                                  : clearing
                                                  ? const Color(0xffffefaa)
                                                  : cell.jelly == 2
                                                  ? const Color(0xffc96fe0)
                                                  : cell.jelly > 0
                                                  ? const Color(0xff926ab0)
                                                  : const Color(0xff74577e),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                color: _selected == i
                                                    ? Colors.white
                                                    : cell.jelly == 2
                                                    ? const Color(0xffffb1f4)
                                                    : Colors.transparent,
                                                width: 2,
                                              ),
                                            ),
                                            child: moving.containsKey(i)
                                                ? null
                                                : CustomPaint(
                                                    painter: _SweetPainter(
                                                      cell,
                                                    ),
                                                  ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                            if (!_reduceMotion &&
                                (moving.isNotEmpty ||
                                    _hasSweetEffect(_frame.phase)))
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: RepaintBoundary(
                                    child: CustomPaint(
                                      key: const ValueKey('sweet-board-motion'),
                                      painter: _SweetBoardMotion(
                                        frame: _frame,
                                        moving: moving,
                                        progress: _effects,
                                        variant: _effectVariant,
                                        mascots: mascots,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            if (_powerEffect case final power?)
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: RepaintBoundary(
                                    child: CustomPaint(
                                      key: ValueKey(
                                        'sweet-power-${power.action.name}',
                                      ),
                                      painter: _SweetPowerMotion(
                                        effect: power,
                                        progress: _power,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            if (!_reduceMotion &&
                                _frame.phase == SweetPhase.clear &&
                                _frame.chain > 1)
                              Positioned.fill(
                                child: ExcludeSemantics(
                                  child: IgnorePointer(
                                    child: _SweetComboBadge(
                                      chain: _frame.chain,
                                      progress: _effects,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    controls: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Center(
                          child: Text(
                            _booster == 'hammer'
                                ? 'Toca una casilla con el martillo'
                                : _booster == 'switch'
                                ? 'Desliza una ficha para un cambio libre'
                                : _frame.caption,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xff69476d),
                            ),
                          ),
                        ),
                      ),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _tool(
                            '🔨',
                            '${_game.hammers}',
                            'hammer',
                            _game.hammers,
                          ),
                          _tool(
                            '🔄',
                            '${_game.switches}',
                            'switch',
                            _game.switches,
                          ),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              visualDensity: VisualDensity.standard,
                            ),
                            onPressed: _busy || ended || _game.extraMoves == 0
                                ? null
                                : () {
                                    if (!_game.addMoves()) return;
                                    setState(
                                      () => _frame = SweetFrame(
                                        _game,
                                        SweetPhase.input,
                                        '¡Cinco patitas extra!',
                                      ),
                                    );
                                    _playPower(_SweetPower.extraMoves, 40, 40);
                                    _save();
                                  },
                            child: Text('+5 (${_game.extraMoves})'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (ended)
                        FilledButton.icon(
                          onPressed: () => _restart(next: _game.won),
                          icon: Icon(
                            _game.won ? Icons.arrow_forward : Icons.refresh,
                          ),
                          label: Text(
                            _game.won
                                ? 'Siguiente nivel'
                                : 'Intentarlo de nuevo',
                          ),
                        ),
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          '3 iguales · 4 rayado · L/T regalo · 5 ovillo mágico',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xff69476d),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _stat(String icon, String value, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Text(
      '$icon $value $label',
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
    ),
  );

  Widget _movementStat() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
    ),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: AnimatedSwitcher(
        duration: _reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 250),
        transitionBuilder: (child, animation) => ScaleTransition(
          scale: CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
          child: child,
        ),
        child: Text(
          '🐾 ${_frame.moves} movimientos',
          key: ValueKey(_frame.moves),
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
        ),
      ),
    ),
  );
  Widget _tool(
    String icon,
    String count,
    String type,
    int remaining,
  ) => Tooltip(
    message: type == 'hammer'
        ? 'Martillo: toca una casilla para romperla sin gastar un movimiento'
        : 'Cambio libre: desliza dos fichas vecinas aunque no formen combinación',
    child: OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        visualDensity: VisualDensity.standard,
        backgroundColor: _booster == type ? const Color(0xffffdba8) : null,
      ),
      onPressed: _busy || _game.won || _game.lost || remaining <= 0
          ? null
          : () => setState(() {
              _booster = _booster == type ? '' : type;
              _selected = null;
            }),
      child: AnimatedScale(
        scale: !_reduceMotion && _booster == type ? 1.08 : 1,
        duration: _reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 180),
        curve: Curves.easeOutBack,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text('$icon $count'),
            ),
            if (_booster == type)
              Positioned(
                right: -12,
                top: -25,
                child: ExcludeSemantics(
                  child: IgnorePointer(
                    child: CatActor(
                      cat: type == 'hammer' ? CatKind.maru : CatKind.lady,
                      size: 28,
                      action: CatAction.blocks,
                      active: true,
                      showLabel: false,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

const _sweetNames = [
  'patita rosa',
  'pez naranja',
  'campana amarilla',
  'leche verde',
  'ovillo azul',
  'pluma violeta',
  'ovillo mágico',
];

/// Original vector tokens: recognizable by silhouette as well as color.
class _SweetPainter extends CustomPainter {
  final SweetCell cell;
  _SweetPainter(this.cell);
  @override
  void paint(Canvas canvas, Size size) {
    if (cell.hole) return;
    canvas.save();
    canvas.scale(size.width / 40, size.height / 40);
    if (cell.special != SweetSpecial.none) {
      canvas.drawCircle(
        const Offset(20, 20),
        18,
        Paint()
          ..color = const Color(0xffffe18c).withValues(alpha: .5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawCircle(
        const Offset(20, 20),
        18,
        Paint()
          ..color = cell.special == SweetSpecial.bomb
              ? const Color(0xfff4cfff)
              : const Color(0xffffe8a3)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
    }
    final p = Paint()
      ..color = cell.chocolate
          ? const Color(0xff754333)
          : cell.frosting > 0
          ? const Color(0xffffead3)
          : cell.color < 0
          ? Colors.transparent
          : cell.color == 6
          ? const Color(0xff473454)
          : _sweetColors[cell.color];
    void oval(double x, double y, double w, double h) =>
        canvas.drawOval(Rect.fromLTWH(x, y, w, h), p);
    if (cell.chocolate || cell.frosting > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(4, 4, 32, 32),
          const Radius.circular(6),
        ),
        p,
      );
      p
        ..color = cell.chocolate ? const Color(0xffa86a4c) : Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(8, 8, 24, 24),
          const Radius.circular(4),
        ),
        p,
      );
      if (cell.frosting > 1) {
        canvas.drawLine(const Offset(9, 20), const Offset(31, 20), p);
      }
    } else if (cell.color >= 0) {
      switch (cell.color) {
        case 0:
          oval(10, 19, 21, 16);
          oval(5, 11, 7, 10);
          oval(14, 5, 7, 11);
          oval(24, 7, 7, 10);
          oval(31, 15, 6, 9);
        case 1:
          oval(9, 11, 24, 19);
          canvas.drawPath(
            Path()
              ..moveTo(12, 20)
              ..lineTo(3, 10)
              ..lineTo(3, 30)
              ..close(),
            p,
          );
          p.color = Colors.white;
          oval(26, 15, 3, 3);
        case 2:
          canvas.drawPath(
            Path()
              ..moveTo(8, 29)
              ..quadraticBezierTo(11, 23, 11, 16)
              ..quadraticBezierTo(20, 2, 29, 16)
              ..quadraticBezierTo(29, 23, 33, 29)
              ..close(),
            p,
          );
          oval(17, 30, 8, 6);
        case 3:
          canvas.drawPath(
            Path()
              ..moveTo(12, 5)
              ..lineTo(27, 5)
              ..lineTo(31, 13)
              ..lineTo(31, 34)
              ..lineTo(9, 34)
              ..lineTo(9, 13)
              ..close(),
            p,
          );
          p.color = Colors.white.withValues(alpha: .75);
          oval(14, 19, 12, 10);
        case 4:
          oval(5, 6, 29, 29);
          p
            ..color = Colors.white.withValues(alpha: .65)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2;
          for (var y = 12.0; y < 32; y += 6) {
            canvas.drawArc(
              Rect.fromLTWH(8, y - 7, 22, 14),
              0,
              math.pi,
              false,
              p,
            );
          }
        case 5:
          canvas.drawPath(
            Path()
              ..moveTo(8, 33)
              ..quadraticBezierTo(5, 10, 29, 5)
              ..quadraticBezierTo(40, 22, 8, 33)
              ..close(),
            p,
          );
          p
            ..color = Colors.white.withValues(alpha: .6)
            ..strokeWidth = 2;
          canvas.drawLine(const Offset(7, 35), const Offset(28, 11), p);
        default:
          oval(4, 4, 32, 32);
          for (var n = 0; n < 8; n++) {
            p.color = _sweetColors[n % 6];
            oval(18 + math.cos(n) * 11, 18 + math.sin(n) * 11, 4, 4);
          }
      }
      p
        ..style = PaintingStyle.stroke
        ..color = Colors.white
        ..strokeWidth = 2;
      if (cell.special == SweetSpecial.row ||
          cell.special == SweetSpecial.column) {
        p
          ..color = const Color(0xfffff2a1)
          ..strokeWidth = 3;
        for (var n = 12.0; n <= 28; n += 8) {
          canvas.drawLine(
            cell.special == SweetSpecial.row ? Offset(7, n) : Offset(n, 7),
            cell.special == SweetSpecial.row ? Offset(33, n) : Offset(n, 33),
            p,
          );
        }
      } else if (cell.special == SweetSpecial.wrapped) {
        p
          ..color = const Color(0xffffe38e)
          ..strokeWidth = 3;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(4, 4, 32, 32),
            const Radius.circular(6),
          ),
          p,
        );
        canvas.drawLine(const Offset(20, 4), const Offset(20, 36), p);
        canvas.drawLine(const Offset(4, 20), const Offset(36, 20), p);
        canvas.drawOval(const Rect.fromLTWH(9, 3, 11, 7), p);
        canvas.drawOval(const Rect.fromLTWH(20, 3, 11, 7), p);
      }
      if (cell.locked) {
        p
          ..color = const Color(0xff39273c)
          ..strokeWidth = 4;
        canvas.drawLine(const Offset(5, 5), const Offset(35, 35), p);
        canvas.drawLine(const Offset(35, 5), const Offset(5, 35), p);
        canvas.drawCircle(const Offset(20, 20), 6, p);
      }
    }
    if (cell.jelly > 0 && !cell.hole) {
      final jellyPaint = Paint()
        ..color = (cell.jelly > 1
                ? const Color(0xffffe0fc)
                : const Color(0xffffc9f5))
            .withValues(alpha: cell.jelly > 1 ? .68 : .38)
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell.jelly > 1 ? 2.1 : 1.3;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(2.5, 2.5, 35, 35),
          const Radius.circular(8),
        ),
        jellyPaint,
      );
      if (cell.frosting == 0 && !cell.chocolate) {
        jellyPaint
          ..color = Colors.white.withValues(alpha: .34)
          ..style = PaintingStyle.fill;
        canvas.drawOval(const Rect.fromLTWH(8, 7, 8, 3), jellyPaint);
        if (cell.jelly > 1) {
          jellyPaint.color = const Color(0xffffefff).withValues(alpha: .65);
          canvas.drawOval(const Rect.fromLTWH(25, 29, 7, 3), jellyPaint);
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SweetPainter oldDelegate) => true;
}

void _paintPaw(Canvas canvas, Offset center, double scale, Color color) {
  final p = Paint()..color = color;
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.scale(scale);
  canvas.drawOval(const Rect.fromLTWH(-5, -1, 10, 8), p);
  for (final offset in [
    const Offset(-6, -4),
    const Offset(-2, -7),
    const Offset(3, -7),
    const Offset(7, -3),
  ]) {
    canvas.drawOval(Rect.fromCenter(center: offset, width: 4, height: 5), p);
  }
  canvas.restore();
}

class _SweetBackground extends CustomPainter {
  const _SweetBackground();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    // A soft vanilla spotlight keeps the play area readable.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -.2),
          radius: .85,
          colors: [Color(0xcffffaf1), Color(0x00fffaf1)],
        ).createShader(Offset.zero & size),
    );
    for (var layer = 0; layer < 3; layer++) {
      final baseline = size.height * (.82 + layer * .06);
      final hill = Path()..moveTo(0, baseline);
      for (var i = 0; i < 6; i++) {
        final left = size.width * i / 6, right = size.width * (i + 1) / 6;
        hill.quadraticBezierTo(
          (left + right) / 2,
          baseline - 38 - layer * 8,
          right,
          baseline,
        );
      }
      hill
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(
        hill,
        Paint()
          ..color = const [
            Color(0x65d3b5ec),
            Color(0x85a4dcd4),
            Color(0xa6ffe5c6),
          ][layer],
      );
    }
    // Wrapped sweets and spiral lollipops frame the board, rather than covering it.
    for (var n = 0; n < 8; n++) {
      final right = n.isOdd;
      final at = Offset(
        right ? size.width - 12 : 12,
        42 + (n ~/ 2) * size.height / 4,
      );
      final color = _sweetColors[(n + 1) % _sweetColors.length];
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate((right ? -1 : 1) * .32);
      if (n % 3 == 0) {
        canvas.drawLine(
          const Offset(0, 12),
          const Offset(0, 56),
          Paint()
            ..color = const Color(0xb3ffffff)
            ..strokeWidth = 5
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawCircle(
          Offset.zero,
          23,
          Paint()..color = color.withValues(alpha: .5),
        );
        final spiral = Path();
        for (var step = 0; step <= 65; step++) {
          final angle = step / 65 * math.pi * 5;
          final radius = step / 65 * 18;
          final point = Offset(math.cos(angle), math.sin(angle)) * radius;
          if (step == 0) {
            spiral.moveTo(point.dx, point.dy);
          } else {
            spiral.lineTo(point.dx, point.dy);
          }
        }
        canvas.drawPath(
          spiral,
          Paint()
            ..color = const Color(0xaaffffff)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round,
        );
      } else {
        final wrappers = Path()
          ..moveTo(-16, 0)
          ..lineTo(-29, -12)
          ..lineTo(-29, 12)
          ..close()
          ..moveTo(16, 0)
          ..lineTo(29, -12)
          ..lineTo(29, 12)
          ..close();
        canvas.drawPath(wrappers, Paint()..color = color.withValues(alpha: .3));
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-18, -12, 36, 24),
            const Radius.circular(10),
          ),
          Paint()..color = color.withValues(alpha: .45),
        );
        canvas.drawLine(
          const Offset(-8, -7),
          const Offset(5, -7),
          Paint()
            ..color = const Color(0x99ffffff)
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round,
        );
      }
      canvas.restore();
    }
    for (var n = 0; n < 42; n++) {
      final at = Offset(
        size.width * (((n * 47) % 97) / 97),
        size.height * (((n * 31) % 89) / 89),
      );
      final color = _sweetColors[n % _sweetColors.length].withValues(
        alpha: .22,
      );
      canvas.drawLine(
        at,
        at + Offset(n.isEven ? 4 : -3, 6),
        Paint()
          ..color = color
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round,
      );
      if (n % 7 == 0) {
        _paintPaw(canvas, at + const Offset(8, 16), 1.5, color);
      }
    }
    ChristmasGarlandPainter(
      swags: 4,
    ).paint(canvas, Size(size.width, 16));
    const ChristmasSnowPainter(.25, count: 16, opacity: .35).paint(canvas, size);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SweetBackground oldDelegate) => false;
}
