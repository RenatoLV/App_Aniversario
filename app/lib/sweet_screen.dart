import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'paw_art.dart';
import 'cat_character.dart';
import 'christmas_decor.dart';
import 'match3.dart';
import 'sweet_levels.dart';
import 'store.dart';
import 'game_audio.dart';
import 'audio_settings_panel.dart';
import 'coin_badge.dart';
import 'game_pause_sheet.dart';
import 'pc_controls.dart';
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

  /// Furthest level reached. Past the campaign any of them can be chosen.
  int _highest = 1;

  /// Best stars of each level.
  final _stars = <int, int>{};
  bool get _campaignDone => _highest > sweetLevels.length;

  /// Leaves the party of the spare moves and goes straight to the result.
  bool _skipParty = false, _partying = false;
  late SweetFrame _frame;
  late final AnimationController _effects;
  late final AnimationController _power;
  late final AnimationController _hintNudge;
  Timer? _hintTimer;
  List<int>? _hint;
  static const _hintDelay = Duration(seconds: 6);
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
    _hintNudge = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
      value: 1,
    );
    _armHint();
    _game = SweetGame(seed: DateTime.now().millisecondsSinceEpoch & 0xffffffff);
    try {
      final raw = widget.store.prefs.getString('sweet.v1');
      if (raw != null) {
        final saved = jsonDecode(raw) as Map<String, dynamic>;
        _game = SweetGame.fromJson(saved);
        final paid = saved['paidBlasts'];
        if (paid is int) _paidBlasts = paid.clamp(0, _game.explosions);
        final highest = saved['highest'];
        if (highest is int) _highest = highest;
        if (saved['stars'] case final Map stars) {
          for (final e in stars.entries) {
            final level = int.tryParse('${e.key}');
            if (level != null && e.value is int) {
              _stars[level] = (e.value as int).clamp(1, 3);
            }
          }
        }
      }
    } catch (_) {
      /* Keep the new board if a saved board is damaged. */
    }
    _highest = math.max(_highest, _reached);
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
      _game.explosions == 0
          ? _game.tip
          : 'Desliza una ficha hacia su vecina para combinar 3.',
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
    _hintTimer?.cancel();
    _hintNudge.dispose();
    _effects.dispose();
    _power.dispose();
    super.dispose();
  }

  /// Drops any visible hint and starts waiting again.
  void _armHint() {
    _hintTimer?.cancel();
    if (_hint != null) {
      _hint = null;
      _hintNudge.value = 1;
      if (mounted) setState(() {});
    }
    _hintTimer = Timer(_hintDelay, _showHint);
  }

  void _showHint() {
    if (!mounted || _game.won || _game.lost) return;
    final waiting =
        !_busy &&
        _booster.isEmpty &&
        _dragStart == null &&
        (ModalRoute.of(context)?.isCurrent ?? true);
    if (waiting) {
      final move = _hint ?? _game.hintMove;
      if (move != null) {
        setState(() => _hint = move);
        if (!_reduceMotion) _hintNudge.forward(from: 0);
      }
    }
    // Nudges again while nobody plays; one short animation each time.
    _hintTimer = Timer(_hintDelay, _showHint);
  }

  /// The two hinted tiles lean towards each other three times and rest.
  Offset _hintOffset(int i) {
    final hint = _hint;
    if (hint == null || !hint.contains(i)) return Offset.zero;
    final other = hint.firstWhere((n) => n != i);
    final t = _hintNudge.value;
    final reach = math.sin(t * math.pi * 3).abs() * .13 * (1 - t * .5);
    return Offset((other % 9 - i % 9) * reach, (other ~/ 9 - i ~/ 9) * reach);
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

  /// What the wallet showed before the move, while it plays out.
  int? _walletHeld;
  int get _reached => _game.level + (_game.won ? 1 : 0);

  Future<void> _save() async {
    _highest = math.max(_highest, _reached);
    if (_game.won) {
      _stars[_game.level] = math.max(_stars[_game.level] ?? 0, _game.stars);
    }
    try {
      await widget.store.rewardSweet(
        _game.id,
        blasts: _game.explosions,
        won: _game.won,
        paidBlasts: _paidBlasts,
      );
      _paidBlasts = _game.explosions;
      for (final level in [5, 10]) {
        if (_game.level >= level) {
          await widget.store.unlockAchievement('sweet:$level');
        }
      }
      if (_highest > 20) await widget.store.unlockAchievement('sweet:20');
      if (_game.score > (widget.store.prefs.getInt('sweet.best') ?? 0)) {
        await widget.store.prefs.setInt('sweet.best', _game.score);
      }
      final ok = await widget.store.prefs.setString(
        'sweet.v1',
        jsonEncode({
          ..._game.toJson(),
          'paidBlasts': _paidBlasts,
          'highest': _highest,
          if (_stars.isNotEmpty)
            'stars': {for (final e in _stars.entries) '${e.key}': e.value},
        }),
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
    _armHint();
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
    // The prize is saved first, but the wallet waits for the explosions.
    setState(() {
      _walletHeld = widget.store.coins;
      _busy = true;
    });
    await _save();
    String? mixed;
    var signalledClear = false;
    _skipParty = false;
    _partying = false;
    for (final frame in _game.frames) {
      if (!mounted) return;
      if (_skipParty) break;
      if (frame.phase == SweetPhase.shuffle) mixed = frame.caption;
      if (_game.won && frame.phase == SweetPhase.victory) _partying = true;
      if (frame.phase == SweetPhase.clear ||
          frame.phase == SweetPhase.enchant) {
        if (!_reduceMotion || !signalledClear) {
          GameAudio.instance.play(
            frame.phase == SweetPhase.enchant
                ? GameSfx.reveal
                : frame.chain > 1
                ? GameSfx.combo
                : GameSfx.clear,
          );
          unawaited(HapticFeedback.lightImpact());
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
      unawaited(_effects.forward(from: 0));
      await Future<void>.delayed(duration);
    }
    if (!mounted) return;
    _partying = false;
    _armHint();
    if (_game.won) GameAudio.instance.play(GameSfx.kitten);
    setState(() {
      _busy = false;
      _walletHeld = null;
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
            // The board changed by itself: say it for longer than its frame.
            : mixed ??
                  caption ??
                  'Desliza una ficha hacia su vecina para combinar 3.',
      );
    });
    if (_game.won || _game.lost) unawaited(_showResult());
  }

  Future<void> _showResult() async {
    if (_resultShown || !mounted) return;
    _resultShown = true;
    final layers = _game.jellyLeft;
    final cells = _game.cells.where((c) => c.jelly > 0).length;
    final goals = [
      for (final goal in _game.goals)
        (
          goal: goal,
          left: _game.goalLeft(goal),
          // A damaged save may hold more than the map; never divide by zero.
          total: math.max(
            1,
            math.max(_game.goalTotal(goal), _game.goalLeft(goal)),
          ),
        ),
    ];
    final onlyJelly =
        goals.length == 1 && goals.first.goal.kind == SweetGoalKind.jelly;
    final missing = [
      for (final g in goals)
        if (g.left > 0) _goalLabel(g.goal, g.left),
    ].join(' y ');
    var rescued = false, picking = false;
    final closing = _game.won && _game.level == sweetLevels.length;
    final next = await showGameResult(
      context,
      game: ResultTheme.sweet,
      victory: _game.won,
      title: closing
          ? '¡Campaña completa!'
          : _game.won
          ? '¡Dulce victoria!'
          : '¡Una combinación más!',
      detail: 'Candy Churu Cat · Nivel ${_game.level}',
      stat: '${_game.score} puntos',
      objective: Column(
        children: [
          if (_game.won) ...[
            Semantics(
              label: '${_game.stars} de 3 estrellas',
              excludeSemantics: true,
              child: Row(
                key: const ValueKey('sweet-stars'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 3; i++)
                    Icon(
                      i < _game.stars
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 34,
                      color: const Color(0xffd99200),
                    ),
                ],
              ),
            ),
            if (_game.stars < 3)
              const Text(
                'Termina con más movimientos libres para ganar las 3.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Color(0xff70415b)),
              ),
            const SizedBox(height: 10),
          ],
          for (final (n, g) in goals.indexed) ...[
            if (n > 0) const SizedBox(height: 10),
            Text(
              _goalProgress(g.goal, g.total - g.left, g.total),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: Color(0xff70415b),
              ),
            ),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: (g.total - g.left) / g.total,
              semanticsLabel: 'Avance del objetivo',
              semanticsValue: _goalProgress(g.goal, g.total - g.left, g.total),
              minHeight: 8,
              borderRadius: BorderRadius.circular(6),
              color: const Color(0xff984273),
              backgroundColor: const Color(0xffeedbe7),
            ),
          ],
          if (_game.won && _campaignDone) ...[
            const SizedBox(height: 14),
            Builder(
              builder: (dialog) => SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const ValueKey('sweet-pick-level'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    foregroundColor: const Color(0xff70415b),
                  ),
                  onPressed: () {
                    picking = true;
                    Navigator.pop(dialog);
                  },
                  icon: const Icon(Icons.grid_view_rounded),
                  label: const Text('Elegir nivel'),
                ),
              ),
            ),
          ],
          if (_game.lost && _game.extraMoves > 0) ...[
            const SizedBox(height: 14),
            Builder(
              builder: (dialog) => SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const ValueKey('sweet-rescue'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    backgroundColor: const Color(0xffffd36c),
                    foregroundColor: const Color(0xff4e305f),
                  ),
                  onPressed: () {
                    rescued = true;
                    Navigator.pop(dialog);
                  },
                  icon: const Icon(Icons.pets),
                  label: Text(
                    _game.extraMoves == 1
                        ? 'Seguir con +5'
                        : 'Seguir con +5 (te quedan ${_game.extraMoves})',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
      onKeep: _game.won
          ? () => widget.store.keepMoment(
              '🍬 Superamos el nivel ${_game.level} de Candy con ${_game.stars} de 3 estrellas.',
            )
          : null,
      caption: closing
          ? '¡Superaste los 20 niveles con Maru y Lady! +100 monedas. Sigue en el modo infinito, con menos movimientos en cada vuelta, o vuelve a tu nivel favorito.'
          : _game.won && _replaying
          ? '¡Objetivos cumplidos otra vez! +100 monedas. Repetir un nivel no suma poderes.'
          : _game.won
          ? '¡Objetivos cumplidos! +100 monedas. Recuperas un poder de cada tipo para el siguiente nivel.'
          : !onlyJelly
          ? 'Te faltó: $missing. Tus poderes restantes se conservan al reintentar.'
          : 'Te ${layers == 1 ? 'faltó 1 capa' : 'faltaron $layers capas'} en $cells ${cells == 1 ? 'casilla' : 'casillas'}. Tus poderes restantes se conservan al reintentar.',
      again: closing
          ? 'Modo infinito${_highest > sweetLevels.length + 1 ? ' · nivel $_highest' : ''}'
          : _game.won
          ? 'Siguiente nivel'
          : 'Reintentar',
    );
    if (!mounted) return;
    if (rescued) {
      await _useExtraMoves();
    } else if (picking) {
      // Closing the list without choosing goes back to the result.
      if (!await _pickLevel() && mounted) {
        _resultShown = false;
        unawaited(_showResult());
      }
    } else if (next == true) {
      await _restart(next: _game.won);
    } else {
      Navigator.pop(context);
    }
  }

  /// The level just won had been won before.
  bool get _replaying => _game.level + 1 < _highest;

  Future<bool> _pickLevel() async {
    if (_busy) return false;
    final level = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: const Color(0xfffff5ed),
      constraints: BoxConstraints(
        maxWidth: 560,
        maxHeight: MediaQuery.sizeOf(context).height * .85,
      ),
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            children: [
              const Text(
                'Elige un nivel',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20),
              ),
              const Text(
                'Empezarás con un tablero nuevo y tus poderes de ahora.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const ValueKey('sweet-endless'),
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: () => Navigator.pop(sheet, _highest),
                icon: const Icon(Icons.all_inclusive_rounded),
                label: Text('Modo infinito · nivel $_highest'),
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var n = 1; n <= sweetLevels.length; n++)
                    OutlinedButton(
                      key: ValueKey('sweet-level-$n'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(56, 48),
                        visualDensity: VisualDensity.standard,
                      ),
                      onPressed: () => Navigator.pop(sheet, n),
                      child: Text(
                        '$n${_stars[n] == null ? '' : '\n${'★' * _stars[n]!}'}',
                        textAlign: TextAlign.center,
                        semanticsLabel:
                            'Nivel $n, ${sweetLevels[n - 1].name}${_stars[n] == null ? '' : ', ${_stars[n]} de 3 estrellas'}',
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (level == null || !mounted || _busy) return false;
    await _start(level);
    return true;
  }

  /// With moves to spare it asks first: it was easy to spend it by accident.
  Future<void> _askExtraMoves() async {
    if (_busy) return;
    if (_game.moves > 5) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('¿Usar +5 ahora?'),
          content: Text(
            'Te quedan ${_game.moves} movimientos. Si lo guardas, también sirve cuando se acaben.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Usar +5'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Guardarlo'),
            ),
          ],
        ),
      );
      if (yes != true || !mounted) return;
    }
    await _useExtraMoves();
  }

  Future<void> _useExtraMoves() async {
    if (_busy || !_game.addMoves()) return;
    _resultShown = false;
    _playPower(_SweetPower.extraMoves, 40, 40);
    if (_game.frames.isNotEmpty) {
      await _replay(caption: '¡Cinco patitas extra!'); // Reshuffled board.
      return;
    }
    setState(
      () =>
          _frame = SweetFrame(_game, SweetPhase.input, '¡Cinco patitas extra!'),
    );
    _armHint();
    await _save();
  }

  void _tap(int i) {
    if (_busy || _game.won || _game.lost) return;
    _armHint();
    if (_booster == 'hammer') {
      if (_game.hammer(i)) {
        _booster = '';
        _selected = null;
        _playPower(_SweetPower.hammer, i, i);
        _replay();
      } else if (_game.cells[i].churu) {
        setState(() {
          _booster = '';
          _frame = SweetFrame(
            _game,
            SweetPhase.input,
            'El churu no se rompe: ábrele camino hacia la flecha.',
          );
        });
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
    // Wait for a clear axis; the longer the drag, the smaller the lead one
    // axis needs. An exact diagonal still asks for nothing.
    if (math.max(delta.dx.abs(), delta.dy.abs()) <
        math.min(delta.dx.abs(), delta.dy.abs()) *
            (delta.distance < 28 ? 1.25 : 1.08)) {
      return;
    }
    _dragStart = null; // At most one adjacent swap per continuous drag.
    final x = i % 9, y = i ~/ 9;
    final dx = delta.dx.abs() > delta.dy.abs() ? delta.dx.sign.toInt() : 0;
    final dy = dx == 0 ? delta.dy.sign.toInt() : 0;
    if (x + dx < 0 || x + dx > 8 || y + dy < 0 || y + dy > 8) return;
    _play(i, (y + dy) * 9 + x + dx);
  }

  void _options() => showGameOptions(
    context,
    message: 'Tu nivel se guarda solo.',
    hint: 'Arrastra un dulce con el mouse, o haz clic en dos vecinos',
    restartLabel: 'Reiniciar nivel',
    onRestart: _busy ? null : _restart,
    onExit: () => Navigator.pop(context),
  );

  Future<void> _restart({bool next = false}) async {
    if (_busy) return;
    if (!next && !_game.lost && !_game.won) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('¿Reiniciar este nivel?'),
          content: const Text(
            'Comenzarás con un tablero nuevo y conservas los potenciadores que te quedan.',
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
    await _start(
      // Level 20 again leads to the farthest turn, not to the first one.
      !next
          ? _game.level
          : _game.level == sweetLevels.length
          ? math.max(_highest, _game.level + 1)
          : _game.level + 1,
      bonus: next && !_replaying ? 1 : 0,
    );
  }

  Future<void> _start(int level, {int bonus = 0}) async {
    setState(() {
      _paidBlasts = 0;
      _game = SweetGame(
        level: level,
        seed: DateTime.now().millisecondsSinceEpoch & 0xffffffff,
        hammers: _game.hammers + bonus,
        switches: _game.switches + bonus,
        extraMoves: _game.extraMoves + bonus,
      );
      _resultShown = false;
      _selected = null;
      _booster = '';
      _powerEffect = null;
      _power.value = 1;
      _effects.value = 1;
      _frame = SweetFrame(_game, SweetPhase.input, _game.tip);
    });
    _armHint();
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
          'Cada nivel muestra sus objetivos arriba del tablero: limpiar gelatina, juntar premios, romper glaseado, sumar puntos o bajar churus. Debes cumplirlos todos.\n\n'
          'Los churus no se combinan ni se rompen: combina debajo de ellos para bajarlos. Cuando uno esté justo sobre una flecha, deslízalo hacia ella.\n\n'
          'Combina junto al glaseado o al chocolate para romperlos; el chocolate crece si no lo tocas. Combina un premio atado para soltar su lazo.\n\n'
          'Cada explosión de dulces da 5 monedas y completar un nivel da 100. Llegar a los niveles 5 y 10 y terminar la campaña desbloquea logros de premio único.\n\nEmpiezas con 3 martillos, 2 cambios libres y un +5; al superar un nivel recuperas uno de cada uno. El martillo y el cambio libre no gastan turno. El +5 también sirve si te quedas sin movimientos.\n\nSi te detienes unos segundos, dos fichas se moverán para darte una pista. Al ganar, los movimientos sobrantes se convierten en una fiesta de rayados: toca «Saltar» para ir al resultado.\n\nAl superar los 20 niveles se abre el modo infinito y puedes volver a cualquiera. Repetir un nivel no suma poderes.',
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
    final churusLeft = _frame.cells.any((c) => c.churu);
    final wide = canExpandBoard(context) && _wide;
    final ended = !_busy && (_game.won || _game.lost);
    return EscapeShortcut(
      onEscape: _options,
      child: Scaffold(
        backgroundColor: const Color(0xfffff5ed),
        appBar: AppBar(
          backgroundColor: const Color(0xfffff5ed),
          titleSpacing: 0,
          title: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Candy Churu Cat'),
                AnimatedBuilder(
                  animation: widget.store,
                  builder: (context, _) => CoinBadge(
                    _walletHeld ?? widget.store.coins,
                    key: const ValueKey('sweet-wallet'),
                    framed: false,
                    size: 15,
                    label:
                        'Tu monedero: ${coinsText(_walletHeld ?? widget.store.coins)}',
                    textKey: const ValueKey('sweet-wallet-balance'),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            if (canExpandBoard(context))
              TabletBoardToggle(
                expanded: _wide,
                onToggle: () {
                  setState(() => _wide = !_wide);
                  widget.store.prefs.setBool('ui.sweet.wide', _wide);
                },
              ),
            IconButton(
              key: const ValueKey('sweet-options'),
              tooltip: 'Opciones',
              onPressed: _options,
              icon: const Icon(Icons.pause_circle_outline_rounded),
            ),
            const AudioSettingsButton(),
            if (_campaignDone)
              IconButton(
                tooltip: 'Elegir nivel',
                onPressed: _busy ? null : _pickLevel,
                icon: const Icon(Icons.grid_view_rounded),
              ),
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
                        wide &&
                        c.maxWidth >= TabletBoardLayout.minimumSplitWidth;
                    final available =
                        c.maxWidth -
                        24 -
                        (split
                            ? TabletBoardLayout.panelWidth +
                                  TabletBoardLayout.gap
                            : 0);
                    final boardSize = math.min(
                      available,
                      wide
                          ? (c.maxHeight - (split ? 24 : 230)).clamp(
                              200.0,
                              700.0,
                            )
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
                                    _game.level > sweetLevels.length
                                        ? 'INFINITO · NIVEL ${_game.level}'
                                        : 'NIVEL ${_game.level}',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      letterSpacing: 2,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xff73435b),
                                    ),
                                  ),
                                  Text(
                                    _game.name,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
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
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                spacing: 6,
                                children: [
                                  for (final goal in _game.goals)
                                    _goalStat(goal),
                                ],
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
                                    gestureSettings:
                                        const DeviceGestureSettings(
                                          touchSlop: 6,
                                        ),
                                  ),
                                  child: GridView.builder(
                                    physics:
                                        const NeverScrollableScrollPhysics(),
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
                                                : _sweetNames[cell.color.clamp(0, 7)]}${_hint?.contains(i) ?? false ? ', pista' : ''}',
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
                                          child: AnimatedBuilder(
                                            animation: _hintNudge,
                                            builder: (_, child) =>
                                                FractionalTranslation(
                                                  translation: _hintOffset(i),
                                                  child: child,
                                                ),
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
                                                        : _hint?.contains(i) ??
                                                              false
                                                        ? const Color(
                                                            0xffffe28a,
                                                          )
                                                        : cell.jelly == 2
                                                        ? const Color(
                                                            0xffffb1f4,
                                                          )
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
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              if (churusLeft)
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: CustomPaint(
                                      key: const ValueKey('sweet-exits'),
                                      painter: _SweetExits(_game.exits),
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
                                        key: const ValueKey(
                                          'sweet-board-motion',
                                        ),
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
                                  : _hint != null
                                  ? 'Pista: junta las dos fichas marcadas'
                                  : _frame.caption,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color(0xff69476d),
                              ),
                            ),
                          ),
                        ),
                        if (_partying)
                          FilledButton.icon(
                            key: const ValueKey('sweet-skip'),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(96, 52),
                            ),
                            onPressed: () => setState(() => _skipParty = true),
                            icon: const Icon(Icons.skip_next_rounded),
                            label: const Text('Saltar'),
                          )
                        else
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
                              Tooltip(
                                message: 'Cinco movimientos más',
                                child: OutlinedButton(
                                  style: _toolStyle(false),
                                  onPressed:
                                      _busy ||
                                          _game.won ||
                                          _game.extraMoves == 0
                                      ? null
                                      : _askExtraMoves,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text('+5 (${_game.extraMoves})'),
                                      const Text('Turnos', style: _toolName),
                                    ],
                                  ),
                                ),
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
      ),
    );
  }

  Widget _goalStat(SweetGoal goal) {
    final left = _game.goalLeft(goal, _frame);
    final done = left == 0;
    final label = _goalLabel(goal, left);
    final sample = switch (goal.kind) {
      SweetGoalKind.jelly => SweetCell(jelly: 2),
      SweetGoalKind.frosting => SweetCell(frosting: 1),
      SweetGoalKind.churu => SweetCell(color: SweetCell.churuColor),
      SweetGoalKind.collect => SweetCell(color: goal.color),
      SweetGoalKind.score => null,
    };
    return Semantics(
      label: done ? 'Objetivo cumplido' : 'Objetivo: faltan $label',
      excludeSemantics: true,
      child: AnimatedContainer(
        key: ValueKey('sweet-goal-${goal.kind.name}-${goal.color}'),
        duration: _reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: done ? const Color(0xffdcf5e6) : Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            if (done)
              const Icon(
                Icons.check_circle_rounded,
                size: 20,
                color: Color(0xff247a52),
              )
            else if (sample != null)
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: goal.kind == SweetGoalKind.jelly
                      ? const Color(0xffc96fe0)
                      : const Color(0xff74577e),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: CustomPaint(painter: _SweetPainter(sample)),
              )
            else
              const Icon(
                Icons.star_rounded,
                size: 22,
                color: Color(0xffc9821d),
              ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                done ? '¡Listo!' : label,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _movementStat() {
    final few = _frame.moves <= 5 && !_game.won;
    return TweenAnimationBuilder<double>(
      key: ValueKey('sweet-moves-${_frame.moves}'),
      tween: Tween(begin: _reduceMotion ? 0 : 1, end: 0),
      duration: Duration(milliseconds: few ? 520 : 250),
      curve: Curves.easeOut,
      builder: (_, t, child) =>
          Transform.scale(scale: few ? 1 + .12 * t : 1 - .12 * t, child: child),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
        decoration: BoxDecoration(
          color: few ? const Color(0xffffe1dc) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: few
              ? Border.all(color: const Color(0xffc0392b), width: 2)
              : null,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            _frame.moves == 1
                ? '🐾 1 movimiento'
                : '🐾 ${_frame.moves} movimientos',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 14,
              color: few ? const Color(0xff8e2418) : null,
            ),
          ),
        ),
      ),
    );
  }

  static const _toolName = TextStyle(fontSize: 12, height: 1.2);

  ButtonStyle _toolStyle(bool active) => OutlinedButton.styleFrom(
    minimumSize: const Size(84, 52),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    visualDensity: VisualDensity.standard,
    backgroundColor: active ? const Color(0xffffdba8) : null,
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
      style: _toolStyle(_booster == type),
      onPressed: _busy || _game.won || _game.lost || remaining <= 0
          ? null
          : () => setState(() {
              _booster = _booster == type ? '' : type;
              _selected = null;
              _armHint();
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('$icon $count'),
                  Text(
                    type == 'hammer' ? 'Martillo' : 'Cambio',
                    style: _toolName,
                  ),
                ],
              ),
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

String _goalLabel(SweetGoal goal, int n) {
  final one = n == 1;
  return switch (goal.kind) {
    SweetGoalKind.jelly => '$n ${one ? 'capa' : 'capas'}',
    SweetGoalKind.frosting => '$n ${one ? 'glaseado' : 'glaseados'}',
    SweetGoalKind.churu => '$n ${one ? 'churu' : 'churus'}',
    SweetGoalKind.score => '$n ${one ? 'punto' : 'puntos'}',
    SweetGoalKind.collect =>
      '$n ${one ? _collectNames[goal.color].$1 : _collectNames[goal.color].$2}',
  };
}

String _goalProgress(SweetGoal goal, int done, int total) =>
    '$done de ${_goalLabel(goal, total)} ${switch (goal.kind) {
          SweetGoalKind.jelly => total == 1 ? 'despejada' : 'despejadas',
          SweetGoalKind.frosting => total == 1 ? 'roto' : 'rotos',
          SweetGoalKind.churu => total == 1 ? 'entregado' : 'entregados',
          SweetGoalKind.score || SweetGoalKind.collect => '',
        }}'
        .trimRight();

const _collectNames = [
  ('patita', 'patitas'),
  ('pez', 'peces'),
  ('campana', 'campanas'),
  ('leche', 'leches'),
  ('ovillo', 'ovillos'),
  ('pluma', 'plumas'),
];

/// Small arrows on the squares where a churu leaves the board.
class _SweetExits extends CustomPainter {
  _SweetExits(this.exits);
  final Set<int> exits;

  @override
  void paint(Canvas canvas, Size size) {
    final step = _sweetStep(size);
    final fill = Paint()..color = const Color(0xffffe28a);
    final edge = Paint()
      ..color = const Color(0xff4e305f)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final i in exits) {
      final at = _sweetCenter(i, step) + Offset(0, step * .34);
      final arrow = Path()
        ..moveTo(at.dx - step * .16, at.dy)
        ..lineTo(at.dx + step * .16, at.dy)
        ..lineTo(at.dx, at.dy + step * .15)
        ..close();
      canvas
        ..drawPath(arrow, fill)
        ..drawPath(arrow, edge);
    }
  }

  @override
  bool shouldRepaint(_SweetExits old) => !setEquals(old.exits, exits);
}

const _sweetNames = [
  'patita rosa',
  'pez naranja',
  'campana amarilla',
  'leche verde',
  'ovillo azul',
  'pluma violeta',
  'ovillo mágico',
  'churu',
];

/// Original vector tokens: recognizable by silhouette as well as color.
class _SweetPainter extends CustomPainter {
  final SweetCell cell;
  _SweetPainter(this.cell) {
    _look;
  }

  /// The cell changes in place, so compare what it looked like when painted.
  late final _look = (
    cell.color,
    cell.jelly,
    cell.frosting,
    cell.special,
    cell.hole,
    cell.chocolate,
    cell.locked,
  );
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
          : cell.churu
          ? const Color(0xffffc2dc)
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
        case SweetCell.churuColor:
          canvas
            ..save()
            ..translate(20, 20)
            ..rotate(.5)
            ..drawRRect(
              RRect.fromRectAndRadius(
                const Rect.fromLTWH(-7, -16, 14, 32),
                const Radius.circular(4),
              ),
              p,
            );
          p.color = const Color(0xffd6407f);
          canvas
            ..drawRect(const Rect.fromLTWH(-7, -11, 14, 3), p)
            ..drawRect(const Rect.fromLTWH(-7, 10, 14, 2), p)
            ..drawOval(const Rect.fromLTWH(-4, -2, 8, 6.5), p);
          for (final x in [-4.6, -1.3, 2.0]) {
            canvas.drawOval(Rect.fromLTWH(x, -6, 2.6, 3.4), p);
          }
          canvas.restore();
        default:
          oval(4, 4, 32, 32);
          for (var n = 0; n < 8; n++) {
            p.color = _sweetColors[n % 6];
            final turn = n * math.pi / 4;
            oval(18 + math.cos(turn) * 11, 18 + math.sin(turn) * 11, 4, 4);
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
        ..color =
            (cell.jelly > 1 ? const Color(0xffffe0fc) : const Color(0xffffc9f5))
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
  bool shouldRepaint(_SweetPainter old) => old._look != _look;
}

void _paintPaw(Canvas canvas, Offset center, double scale, Color color) =>
    paintPawMark(canvas, center.translate(0, -scale), 17 * scale, color);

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
    ChristmasGarlandPainter(swags: 4).paint(canvas, Size(size.width, 16));
    const ChristmasSnowPainter(
      .25,
      count: 16,
      opacity: .35,
    ).paint(canvas, size);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SweetBackground oldDelegate) => false;
}
