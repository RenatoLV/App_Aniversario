import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../juice.dart';
import '../bloc_stickers.dart';
import '../cat_care.dart';
import '../game_audio.dart';
import '../game_pause_sheet.dart';
import '../pc_controls.dart';
import '../store.dart';
import 'bomber_ai.dart';
import 'bomber_art.dart';
import 'bomber_cats.dart';
import 'bomber_config.dart';
import 'bomber_controls.dart';
import 'bomber_network.dart';
import 'bomber_painter.dart';
import 'bomber_simulation.dart';

/// What the menu should start after this match closes.
enum BomberNext { again, harder, rematch }

/// What was asked from the options, besides going on.
enum BomberChoice { restart, leave }

String bomberMessage(Object error) {
  final text = '$error';
  return error is! StateError && text.startsWith('Exception: ')
      ? text.substring(11)
      : 'Sin conexión con el servidor. Revisa tu internet e intenta de nuevo.';
}

class BomberGameScreen extends StatefulWidget {
  const BomberGameScreen({
    super.key,
    required this.sim,
    required this.store,
    this.room,
    this.connect,
  });

  /// Tests replace the link with Firebase.
  @visibleForTesting
  final BomberNetwork Function(String room, BomberSimulation sim)? connect;
  final GameStore store;
  final BomberSimulation sim;
  final String? room;
  @override
  State<BomberGameScreen> createState() => _BomberGameScreenState();
}

class _BomberGameScreenState extends State<BomberGameScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker ticker;
  late final settings = BomberSettings(widget.store.prefs);
  BomberNetwork? network;
  final focus = FocusNode();
  Duration? last;

  /// Milliseconds with their fraction: at 120 frames a second a frame lasts
  /// 8.33, and rounding each one made the game run 4 % slow.
  late double _localMs;
  int get localTime => _localMs.floor();
  int hudAt = 0, _paidCoins = 0, _messageAt = 0;
  int? _finishedAt;
  bool _toldSudden = false;

  /// Two reasons to rest: the app is behind, or the options are open.
  bool _away = false, _choosing = false;
  bool paused = false, readySent = false, _paidWin = false;
  bool _leaving = false, _exitCompleted = false, _showResult = false;
  String message = '';
  late final String _rewardId;
  final keys = <LogicalKeyboardKey>{};
  BomberSimulation get sim => widget.sim;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _localMs = DateTime.now().millisecondsSinceEpoch.toDouble();
    _rewardId = widget.room ?? 'training:$localTime';
    sim.now = localTime;
    sim.onEffect = (effect) {
      GameAudio.instance.play(switch (effect) {
        'explosion' => GameSfx.bomberBlast,
        'power' => GameSfx.bomberPower,
        'hit' => GameSfx.bomberHit,
        'shield' => GameSfx.marusArmor,
        'wall' => GameSfx.clear,
        _ => GameSfx.bomberDrop,
      });
      if (effect == 'explosion') HapticFeedback.mediumImpact();
    };
    if (widget.room != null) {
      network = (widget.connect ?? BomberNetwork.new)(widget.room!, sim)
        ..start();
    }
    _winCoins;
    ticker = createTicker(_tick)..start();
  }

  void _tick(Duration elapsed) {
    final dt = math.min(
      .05,
      math.max(0.0, (elapsed - (last ?? elapsed)).inMicroseconds / 1000000),
    );
    last = elapsed;
    if (paused) return;
    _localMs += dt * 1000;
    sim.tick(
      dt,
      sim.online
          ? DateTime.now().millisecondsSinceEpoch + sim.clockOffset
          : localTime,
    );
    _countdown();
    _shields();
    if (sim.online && sim.status == 'ready' && !readySent) {
      readySent = true;
      unawaited(_ready());
    }
    if (sim.finished) _finishedAt ??= localTime;
    // Leave time to see the last blast before covering the arena.
    final show = _finishedAt != null && localTime - _finishedAt! > 1500;
    if (localTime - hudAt > 180 || show) {
      _pay();
      hudAt = localTime;
      if (sim.sudden && !_toldSudden) {
        _toldSudden = true;
        message = '¡Muerte súbita! Los bloques se cierran desde el borde.';
        _messageAt = localTime;
        HapticFeedback.heavyImpact();
      }
      if (message.isNotEmpty && localTime - _messageAt > 3500) message = '';
      if (mounted) setState(() => _showResult = show);
      if (show) ticker.stop();
    }
  }

  final Map<String, double> _immune = {};

  /// A blow that a paw or a cake took instead of the cat.
  void _shields() {
    for (final uid in sim.players.keys) {
      final until = valueNum(sim.stats(uid)['immuneUntil']);
      if (until > (_immune[uid] ?? 0)) sim.onEffect?.call('shield');
      _immune[uid] = until;
    }
  }

  int _count = 0;

  /// One beep for each number and a brighter one to start.
  void _countdown() {
    final left = sim.status == 'playing' ? sim.countdown : 0;
    if (left == _count) return;
    if (left > 0 && left <= 3) GameAudio.instance.play(GameSfx.casinoStop);
    if (left == 0 && sim.playing) GameAudio.instance.play(GameSfx.reveal);
    _count = left;
  }

  Future<void> _ready() async {
    try {
      await BomberNetwork.request('ready', room: widget.room);
    } catch (e) {
      _say(bomberMessage(e));
      // The ticker asks again after a pause, so a lost connection recovers.
      await Future<void>.delayed(const Duration(seconds: 2));
      readySent = false;
    }
  }

  /// Fixed when the match starts: the result screen changes the level.
  late final int _winCoins = network == null && widget.room == null
      ? settings.level.winCoins
      : GameStore.bomberWinCoins;

  void _pay() {
    final won =
        sim.finished && objectMap(sim.state['result'])['winner'] == sim.localId;
    if (sim.coins <= _paidCoins && (!won || _paidWin)) return;
    final newWin = won && !_paidWin;
    _paidCoins = sim.coins;
    _paidWin = _paidWin || won;
    unawaited(() async {
      await widget.store.rewardBomber(
        _rewardId,
        coins: _paidCoins,
        won: won,
        winCoins: _winCoins,
      );
      if (!newWin) return;
      for (final count in [5, 10]) {
        if (widget.store.bomberWins >= count) {
          await widget.store.unlockAchievement('bomber:$count');
        }
      }
    }());
  }

  void _say(String text) {
    if (!mounted) return;
    _messageAt = localTime;
    setState(() => message = text);
  }

  /// Plays against the AI without leaving the queue: the search keeps its place
  /// and this screen comes back as soon as a rival appears.
  Future<void> _practice() async {
    final navigator = Navigator.of(context), here = ModalRoute.of(context);
    BomberNext? next;
    do {
      final cat = _catOf(sim, sim.localId);
      final route = MaterialPageRoute<BomberNext>(
        builder: (_) => BomberGameScreen(
          store: widget.store,
          sim: BomberSimulation.training(
            mapId: valueNum(sim.board['mapId']).toInt().clamp(0, 3),
            cat: cat,
            outfit: _outfitOf(sim, sim.localId).toJson(),
            rivalOutfit: widget.store.catCare
                .outfit(cat == BomberCat.lady ? CatKind.maru : CatKind.lady)
                .toJson(),
            level: settings.level,
            seed: DateTime.now().millisecondsSinceEpoch & 0x7fffffff,
          ),
        ),
      );
      void found() {
        if (route.isActive && const {'ready', 'playing'}.contains(sim.status)) {
          navigator.popUntil((r) => r == here);
        }
      }

      sim.addListener(found);
      next = await navigator.push(route);
      if (!mounted) return;
      sim.removeListener(found);
      if (next == BomberNext.harder) {
        settings.level = BomberLevel.values[settings.level.index + 1];
        unawaited(settings.save());
      }
    } while (next != null && sim.status == 'waiting');
    focus.requestFocus();
  }

  void _release() {
    sim.input = Offset.zero;
    keys.clear();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _release();
    if (sim.online) return;
    _away = state != AppLifecycleState.resumed;
    ticker.muted = paused = _away || _choosing;
    last = null;
  }

  Future<void> _exit([BomberNext? next]) async {
    if (_leaving) return;
    setState(() => _leaving = true);
    _say('Cerrando la partida…');
    _release();
    ticker.stop();
    _pay(); // Coins from the last moment, before leaving.
    if (network != null) {
      try {
        // A finished match is already released. Otherwise, release the server
        // assignment before the menu can start another match.
        if (!sim.finished) {
          await BomberNetwork.request('leave', room: widget.room);
        }
      } catch (_) {
        if (!mounted) return;
        setState(() => _leaving = false);
        _say('No se pudo cerrar la sala. Intenta salir de nuevo.');
        if (!_showResult) {
          last = null; // The ticker counts from zero again.
          unawaited(ticker.start());
        }
        return;
      }
      await network!.close();
    }
    if (!mounted) return;
    setState(() => _exitCompleted = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context, next);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ticker.dispose();
    focus.dispose();
    if (network != null) {
      unawaited(network!.close());
      if (!_exitCompleted && !sim.finished) {
        unawaited(
          BomberNetwork.request(
            'leave',
            room: widget.room,
          ).catchError((_) => <String, dynamic>{}),
        );
      }
    }
    BomberBoardPainter.release(sim);
    sim.dispose();
    super.dispose();
  }

  Future<void> bomb() async {
    if (paused || !sim.canBomb(sim.localId) || sim.finished) return;
    unawaited(HapticFeedback.lightImpact());
    if (network == null) {
      sim.place(sim.localId);
      return;
    }
    try {
      await network!.bomb();
    } catch (e) {
      _say(bomberMessage(e));
    }
  }

  static final _gameKeys = {
    LogicalKeyboardKey.escape,
    LogicalKeyboardKey.space,
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.keyW,
    LogicalKeyboardKey.keyA,
    LogicalKeyboardKey.keyS,
    LogicalKeyboardKey.keyD,
  };

  /// Keys of the game do not also move the focus between buttons.
  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    // With the result in sight, the arrows and space belong to its buttons.
    if (_showResult) return KeyEventResult.ignored;
    keyboard(event);
    return _gameKeys.contains(event.logicalKey)
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  void keyboard(KeyEvent event) {
    final key = event.logicalKey;
    if (event is KeyUpEvent) {
      keys.remove(key);
    } else {
      keys.add(key);
    }
    if (key == LogicalKeyboardKey.escape && event is KeyDownEvent) {
      if (!_leaving) unawaited(_options());
      return;
    }
    if (key == LogicalKeyboardKey.space && event is KeyDownEvent) {
      bomb();
      return;
    }
    double held(LogicalKeyboardKey a, LogicalKeyboardKey b) =>
        keys.contains(a) || keys.contains(b) ? 1 : 0;
    sim.input = Offset(
      held(LogicalKeyboardKey.arrowRight, LogicalKeyboardKey.keyD) -
          held(LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.keyA),
      held(LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.keyS) -
          held(LogicalKeyboardKey.arrowUp, LogicalKeyboardKey.keyW),
    );
  }

  /// Leaving a live duel gives it away: ask first.
  Future<void> _askToLeave() async {
    if (_leaving || _asking) return;
    final duel =
        sim.online && !_showResult && (sim.playing || sim.status == 'settling');
    if (duel) {
      _release();
      _asking = true;
      final yes = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: const Text('¿Rendirte?'),
          content: const Text(
            'La partida sigue en curso. Si sales ahora, gana tu rival.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Salir y rendirme'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Seguir jugando'),
            ),
          ],
        ),
      );
      _asking = false;
      if (!mounted) return;
      if (yes != true) {
        focus.requestFocus();
        return;
      }
    }
    await _exit();
  }

  bool _asking = false;

  Future<void> _options() async {
    _release();
    _choosing = !sim.online;
    if (_choosing) {
      ticker.muted = paused = true;
      GameAudio.instance.pauseGame(true);
    }
    final choice = await showModalBottomSheet<BomberChoice>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => BomberOptionsSheet(settings: settings, paused: paused),
    );
    GameAudio.instance.pauseGame(false);
    if (!mounted) return;
    if (choice != null) {
      _choosing = false;
      return choice == BomberChoice.restart
          ? _exit(BomberNext.again)
          : _askToLeave();
    }
    _choosing = false;
    ticker.muted = paused = _away;
    last = null;
    setState(() {});
    focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final arena =
        bomberArenas[valueNum(sim.board['mapId']).toInt().clamp(0, 3)];
    return PopScope(
      canPop: _exitCompleted,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) unawaited(_askToLeave());
      },
      child: Focus(
        focusNode: focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Scaffold(
          body: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  arena.background,
                  Color.lerp(arena.background, arena.floor, .45)!,
                ],
              ),
            ),
            child: SafeArea(
              child: LayoutBuilder(
                builder: (context, box) => box.maxWidth > box.maxHeight * 1.05
                    ? _wide(arena)
                    : _tall(arena, box),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tall(BomberArena arena, BoxConstraints box) => Column(
    children: [
      _hud(arena),
      Expanded(
        child: LayoutBuilder(
          builder: (context, room) {
            final controls = _showResult ? 0.0 : 148.0;
            final height = math.min(
              math.max(80.0, room.maxHeight - controls),
              (room.maxWidth - 12) * sim.rows / sim.columns,
            );
            if (_showResult) return _result(arena);
            return Column(
              children: [
                SizedBox(height: height, child: _board(arena)),
                Expanded(child: _controls(arena)),
                if (hasKeyboard) _keysHint(),
              ],
            );
          },
        ),
      ),
    ],
  );

  Widget _wide(BomberArena arena) => Column(
    children: [
      _hud(arena),
      Expanded(
        child: _showResult
            ? _result(arena)
            : Row(
                textDirection: settings.leftHanded
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                children: [
                  Expanded(child: _stick(arena)),
                  Expanded(flex: 3, child: _board(arena)),
                  Expanded(
                    // Lower on a tablet, where the thumb rests.
                    child: Align(
                      alignment: Alignment(
                        0,
                        MediaQuery.sizeOf(context).shortestSide >= 600 ? .6 : 0,
                      ),
                      child: _bombButton(arena),
                    ),
                  ),
                ],
              ),
      ),
      if (hasKeyboard && !_showResult) _keysHint(),
    ],
  );

  Widget _keysHint() => const KeyboardHint(
    'WASD o flechas: moverte · Espacio: bomba · Esc: opciones',
    dark: true,
  );

  Widget _controls(BomberArena arena) => Row(
    textDirection: settings.leftHanded ? TextDirection.rtl : TextDirection.ltr,
    children: [
      Expanded(flex: 3, child: _stick(arena)),
      Expanded(flex: 2, child: Center(child: _bombButton(arena))),
    ],
  );

  Widget _stick(BomberArena arena) => BomberJoystick(
    onChanged: (v) => sim.input = v,
    color: arena.accent,
    arrows: settings.arrows,
  );

  Widget _bombButton(BomberArena arena) => BomberBombButton(
    ready: sim.playing && sim.alive(sim.localId)
        ? math.max(0, sim.bombsReady(sim.localId))
        : 0,
    color: arena.accent,
    onPressed: bomb,
  );

  Widget _hud(BomberArena arena) {
    final low = sim.sudden || sim.playing && sim.remaining <= 30;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 2, 6, 6),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Salir de la partida',
                color: Colors.white,
                onPressed: _leaving ? null : _askToLeave,
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              Expanded(
                child: Center(
                  child: FittedBox(
                    child: Text(
                      '${sim.remaining ~/ 60}:${(sim.remaining % 60).toString().padLeft(2, '0')}',
                      style: TextStyle(
                        fontFamily: 'Fredoka',
                        color: low ? bomberRivalColor : arena.accent,
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
              if (network != null)
                ValueListenableBuilder(
                  valueListenable: network!.latency,
                  builder: (context, ms, _) => ms == 0
                      ? const SizedBox.shrink()
                      : Tooltip(
                          message:
                              'Ida y vuelta al servidor: $ms ms. ${ms < 250 ? 'Conexión buena.' : 'Conexión lenta.'}',
                          child: Row(
                            children: [
                              Icon(
                                ms < 250
                                    ? Icons.wifi_rounded
                                    : Icons.wifi_2_bar_rounded,
                                size: 18,
                                color: Colors.white,
                              ),
                              Text(
                                ' $ms',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              IconButton(
                tooltip: 'Opciones y cómo jugar',
                color: Colors.white,
                onPressed: _leaving ? null : _options,
                icon: const Icon(Icons.tune_rounded),
              ),
            ],
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Row(
              children: [
                Expanded(
                  child: _PlayerCard(
                    sim: sim,
                    uid: sim.localId,
                    color: arena.accent,
                    coins: sim.coins,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _PlayerCard(
                    sim: sim,
                    uid: sim.rival,
                    color: bomberRivalColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _board(BomberArena arena) => Center(
    child: AspectRatio(
      aspectRatio: sim.columns / sim.rows,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Semantics(
              label: 'Arena ${arena.name}',
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: BomberBoardPainter(
                    sim,
                    reducedMotion: MediaQuery.disableAnimationsOf(context),
                  ),
                ),
              ),
            ),
            if (sim.state.isEmpty ||
                const {'waiting', 'ready'}.contains(sim.status) ||
                sim.countdown > 0)
              _waiting(arena),
            Align(alignment: Alignment.topCenter, child: _notices()),
          ],
        ),
      ),
    ),
  );

  Widget _notices() {
    Widget strip(String text) => text.isEmpty
        ? const SizedBox.shrink()
        : Container(
            margin: const EdgeInsets.all(6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xf22a2430),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Semantics(
              liveRegion: true,
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xffffe3a3), fontSize: 13),
              ),
            ),
          );
    if (message.isNotEmpty || network == null) return strip(message);
    return ValueListenableBuilder(
      valueListenable: network!.connection,
      builder: (context, value, _) => strip(value),
    );
  }

  int get _waited =>
      ((sim.now - valueNum(sim.state['createdAt'], sim.now + .0)) / 1000)
          .floor()
          .clamp(0, 60);

  Widget _waiting(BomberArena arena) {
    final counting = sim.status == 'playing' && sim.countdown > 0,
        searching = sim.status == 'waiting';
    return ColoredBox(
      color: arena.background.withValues(alpha: counting ? .35 : .82),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (counting && network != null)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    '¡Rival encontrado!',
                    key: ValueKey('bomber-rival-found'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Fredoka',
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      shadows: [
                        Shadow(color: Color(0xff2a2430), blurRadius: 8),
                      ],
                    ),
                  ),
                ),
              if (counting)
                TweenAnimationBuilder(
                  key: ValueKey(sim.countdown),
                  tween: Tween(begin: 1.7, end: 1.0),
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutBack,
                  builder: (_, scale, child) =>
                      Transform.scale(scale: scale, child: child),
                  child: Text(
                    '${sim.countdown}',
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      fontFamily: 'Fredoka',
                      fontSize: 96,
                      height: 1,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      shadows: [
                        Shadow(color: Color(0xff2a2430), blurRadius: 10),
                      ],
                    ),
                  ),
                )
              else ...[
                const CircularProgressIndicator(color: Colors.white),
                const SizedBox(height: 16),
                Text(
                  searching ? 'Esperando a otro gatito' : 'Preparando la arena',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 20,
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (searching) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Llevas ${_waited}s de 60',
                    key: const ValueKey('bomber-waited'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    style: _primary(arena).copyWith(
                      minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
                      textStyle: const WidgetStatePropertyAll(
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                    ),
                    onPressed: _leaving ? null : _practice,
                    child: const Text(
                      'Practicar contra la IA',
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Sigues en la fila: volverás aquí si aparece un rival.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white),
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: _leaving ? null : _exit,
                    child: const Text('Cancelar búsqueda'),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _played(Map<String, dynamic> result) {
    final seconds =
        ((valueNum(result['at'], sim.now.toDouble()) -
                    valueNum(sim.state['startsAt'])) /
                1000)
            .clamp(0, BomberConfig.duration / 1000)
            .round();
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  Widget _result(BomberArena arena) {
    final result = objectMap(sim.state['result']),
        winner = result['winner'],
        won = winner == sim.localId,
        draw = winner == 'draw' || winner == null,
        started = sim.state['startsAt'] != null;
    final level = settings.level,
        harder = network == null && won && level != BomberLevel.values.last
            ? BomberLevel.values[level.index + 1]
            : null;
    final total = sim.coins + (won ? _winCoins : 0);
    final declined = sim.state['declined'] == true;
    final (title, detail) = declined
        ? (
            'Ahora no puede jugar',
            'Rechazó tu invitación. Busca otro rival o juega contra la IA.',
          )
        : !started
        ? (
            'No apareció un rival',
            'Prueba otra vez o juega contra la IA mientras tanto.',
          )
        : draw
        ? ('¡Empate de patitas!', 'Los dos cayeron o se acabó el tiempo.')
        : won
        ? ('¡Miau victoria!', 'Tu rival quedó hecho humito.')
        : ('Te pilló el ¡pum!', 'Antes de poner una bomba, busca tu salida.');
    return Stack(
      fit: StackFit.expand,
      children: [
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 150,
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: CustomPaint(
                          painter: BomberKittenPainter(
                            _catOf(sim, sim.localId),
                            outfit: _outfitOf(sim, sim.localId),
                            mood: won
                                ? CatMood.happy
                                : started
                                ? CatMood.dizzy
                                : CatMood.calm,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Fredoka',
                      color: arena.accent,
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    detail,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 15),
                  ),
                  const SizedBox(height: 14),
                  if (total > 0)
                    Text(
                      'Ganaste $total monedas',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xffffd45c),
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  if (started) ...[
                    const SizedBox(height: 14),
                    Wrap(
                      key: const ValueKey('bomber-stats'),
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final (icon, name, value) in [
                          (
                            Icons.brightness_1_rounded,
                            'Bombas',
                            '${sim.bombsPlaced}',
                          ),
                          (
                            Icons.inventory_2_rounded,
                            'Cajas rotas',
                            '${sim.cratesBroken}',
                          ),
                          (Icons.bolt_rounded, 'Poderes', '${sim.powersTaken}'),
                          (Icons.timer_rounded, 'Tiempo', _played(result)),
                        ])
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white12,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  WidgetSpan(
                                    alignment: PlaceholderAlignment.middle,
                                    child: Icon(
                                      icon,
                                      size: 16,
                                      color: arena.accent,
                                    ),
                                  ),
                                  TextSpan(text: ' $name: '),
                                  TextSpan(
                                    text: value,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (message.isNotEmpty) _notices(),
                  const SizedBox(height: 18),
                  if (network != null && started && sim.rival != null) ...[
                    ValueListenableBuilder(
                      valueListenable: network!.rematch,
                      builder: (context, asked, _) => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (asked)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Semantics(
                                liveRegion: true,
                                child: Text(
                                  '${objectMap(sim.members[sim.rival])['name'] ?? 'Tu rival'} quiere la revancha',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Color(0xffffe3a3),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          FilledButton(
                            style: _primary(arena),
                            onPressed: _leaving
                                ? null
                                : () => _exit(BomberNext.rematch),
                            child: Text(
                              asked ? 'Aceptar revancha' : 'Pedir revancha',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  FilledButton(
                    style: network != null && started
                        ? FilledButton.styleFrom(
                            backgroundColor: Colors.white24,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(48, 52),
                          )
                        : _primary(arena),
                    onPressed: _leaving ? null : () => _exit(BomberNext.again),
                    child: Text(
                      network == null
                          ? 'Jugar de nuevo'
                          : 'Buscar otra partida',
                      textAlign: TextAlign.center,
                    ),
                  ),
                  if (harder != null) ...[
                    const SizedBox(height: 10),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white),
                        minimumSize: const Size(48, 52),
                      ),
                      onPressed: _leaving
                          ? null
                          : () => _exit(BomberNext.harder),
                      child: Text('Subir a ${harder.label}'),
                    ),
                  ],
                  const SizedBox(height: 6),
                  if (won)
                    KeepMemoryButton(
                      dark: true,
                      onKeep: () => widget.store.keepMoment(
                        '💣 ¡Ganamos una partida de Bomber Miau!',
                      ),
                    ),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: _leaving ? null : _exit,
                    child: const Text('Volver al menú'),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (won) const ConfettiOnce(),
      ],
    );
  }
}

ButtonStyle _primary(BomberArena arena) => FilledButton.styleFrom(
  backgroundColor: arena.accent,
  foregroundColor: const Color(0xff2a2430),
  minimumSize: const Size(48, 56),
  textStyle: const TextStyle(
    fontFamily: 'Fredoka',
    fontSize: 19,
    fontWeight: FontWeight.w700,
  ),
);

BomberCat _catOf(BomberSimulation sim, String? uid) =>
    BomberCat.values.asNameMap()[objectMap(sim.members[uid])['cat']] ??
    BomberCat.maru;
CatOutfit _outfitOf(BomberSimulation sim, String? uid) =>
    CatOutfit.fromJson(objectMap(sim.members[uid])['outfit']);

class _PlayerCard extends StatelessWidget {
  const _PlayerCard({
    required this.sim,
    required this.uid,
    required this.color,
    this.coins,
  });
  final BomberSimulation sim;
  final String? uid;
  final Color color;
  final int? coins;

  @override
  Widget build(BuildContext context) {
    final stats = uid == null ? <String, dynamic>{} : sim.stats(uid!),
        mine = coins != null,
        alive = uid == null || sim.alive(uid!);
    final name = mine
        ? 'Tú'
        : '${objectMap(sim.members[uid])['name'] ?? 'Rival'}';
    final speed = valueNum(stats['speed'], 1);
    final pips = [
      (KittenPower.tuna, '${stats['maxBombs'] ?? 1}'),
      (KittenPower.yarn, '${stats['range'] ?? 2}'),
      // Each fish adds 15 %; show how many it took.
      (KittenPower.fish, '${(math.log(speed) / math.log(1.15)).round()}'),
    ];
    int left(String key) =>
        math.max(0, ((valueNum(stats[key]) - sim.now) / 1000).ceil());
    final box = left('boxUntil'), cake = left('shieldUntil');
    final effects = [
      if (alive && stats['paw'] == true)
        (KittenPower.paw, 'Lista', 'patita de la suerte lista'),
      if (alive && box > 0)
        (KittenPower.box, '$box s', 'atraviesa cajas $box segundos'),
      if (alive && cake > 0)
        (KittenPower.cake, '$cake s', 'escudo $cake segundos'),
    ];
    return Semantics(
      label:
          '$name: ${pips[0].$2} bombas, alcance ${pips[1].$2}, velocidad ${pips[2].$2}'
          '${mine ? ', $coins monedas' : ''}${alive ? '' : ', eliminado'}'
          '${[for (final e in effects) ', ${e.$3}'].join()}',
      excludeSemantics: true,
      // The icons shrink if the text takes their room; the label says it all.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 5, 8, 5),
          decoration: BoxDecoration(
            color: const Color(0xff2a2430).withValues(alpha: .55),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color, width: 2),
          ),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 40,
                child: uid == null
                    ? const Icon(Icons.search_rounded, color: Colors.white)
                    : CustomPaint(
                        painter: BomberKittenPainter(
                          _catOf(sim, uid),
                          outfit: _outfitOf(sim, uid),
                          mood: alive ? CatMood.calm : CatMood.dizzy,
                        ),
                      ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        if (mine)
                          Text(
                            '+$coins',
                            style: const TextStyle(
                              color: Color(0xffffd45c),
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                      ],
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        children: [
                          for (final (power, value) in pips) ...[
                            SizedBox.square(
                              dimension: 17,
                              child: CustomPaint(
                                painter: BomberPowerPainter(power),
                              ),
                            ),
                            Text(
                              ' $value   ',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    // Always there, so the arena does not move under the thumb.
                    SizedBox(
                      height: 18,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          children: [
                            for (final (power, value, _) in effects)
                              Container(
                                margin: const EdgeInsets.only(right: 4),
                                padding: const EdgeInsets.fromLTRB(3, 1, 6, 1),
                                decoration: BoxDecoration(
                                  color: const Color(0xffffe3a3),
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Row(
                                  children: [
                                    SizedBox.square(
                                      dimension: 14,
                                      child: CustomPaint(
                                        painter: BomberPowerPainter(power),
                                      ),
                                    ),
                                    Text(
                                      ' $value',
                                      style: const TextStyle(
                                        color: Color(0xff2a2430),
                                        fontSize: 11,
                                        height: 1.1,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BomberOptionsSheet extends StatefulWidget {
  const BomberOptionsSheet({
    super.key,
    required this.settings,
    this.paused = false,
  });
  final BomberSettings settings;
  final bool paused;
  @override
  State<BomberOptionsSheet> createState() => _BomberOptionsSheetState();
}

class _BomberOptionsSheetState extends State<BomberOptionsSheet> {
  void _set(void Function() change) {
    setState(change);
    unawaited(widget.settings.save());
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings, text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.paused ? 'Partida en pausa' : 'Opciones',
            style: text.titleLarge,
          ),
          const SizedBox(height: 8),
          GamePauseActions(
            onResume: () => Navigator.pop(context),
            resumeLabel: widget.paused ? 'Reanudar' : 'Seguir jugando',
            // Online, the other player decides too.
            onRestart: widget.paused
                ? () => Navigator.pop(context, BomberChoice.restart)
                : null,
            onExit: () => Navigator.pop(context, BomberChoice.leave),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Usar flechas fijas'),
            subtitle: const Text('Si prefieres no usar la palanca.'),
            value: s.arrows,
            onChanged: (v) => _set(() => s.arrows = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Modo zurdo'),
            subtitle: const Text('Pone la bomba a la izquierda.'),
            value: s.leftHanded,
            onChanged: (v) => _set(() => s.leftHanded = v),
          ),
          const SizedBox(height: 8),
          Text('Cómo jugar', style: text.titleMedium),
          const SizedBox(height: 4),
          const Text(
            'Rompe cajas, junta poderes y sé el último gatito en pie. La bomba explota en 2,8 segundos y las casillas rojas marcan hasta dónde llega. Las paredes frenan el fuego. Contra la IA, en los últimos 45 segundos los bloques se cierran desde el borde y ningún poder te salva de ellos. Ganar entrega 90, 150 o 220 monedas según la dificultad, y 150 en línea. En el computador usa las flechas o WASD, la barra espaciadora para la bomba y Esc para estas opciones.',
          ),
          const SizedBox(height: 10),
          const BomberPowerList(),
        ],
      ),
    );
  }
}

class BomberPowerList extends StatelessWidget {
  const BomberPowerList({super.key, this.color});
  final Color? color;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final power in KittenPower.values)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 44,
                child: CustomPaint(painter: BomberPowerPainter(power)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: power.label,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                    children: [
                      TextSpan(
                        text: '\n${power.effect}',
                        style: const TextStyle(fontWeight: FontWeight.w400),
                      ),
                    ],
                  ),
                  style: TextStyle(color: color),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}
