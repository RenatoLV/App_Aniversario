import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../audio_settings_panel.dart';
import '../cat_character.dart';
import '../daily_goals.dart';
import '../game_audio.dart';
import '../store.dart';
import 'art/space_ship_art.dart';
import 'space_defeat_overlay.dart';
import 'space_invaders_game.dart';
import 'space_hud.dart';
import 'space_invaders_painter.dart';
import 'space_victory_overlay.dart';

class SpaceInvadersScreen extends StatefulWidget {
  const SpaceInvadersScreen({super.key, required this.store});

  final GameStore store;

  @override
  State<SpaceInvadersScreen> createState() => _SpaceInvadersScreenState();
}

class _SpaceInvadersScreenState extends State<SpaceInvadersScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late SpaceInvadersGame _game;
  late final Ticker _ticker;
  final FocusNode _focusNode = FocusNode();

  bool _started = false;
  bool _paused = false;
  bool _autoFire = true;
  bool _leftHeld = false;
  bool _rightHeld = false;
  bool _fireHeld = false;
  bool _endSaved = false;
  bool _reduceMotion = false;
  int _best = 0;
  int _unlockedLevel = 1;
  int _selectedLevel = 1;
  int _lastPaidWave = 1;
  int _paidFieldCoins = 0;
  int _paidScoreBonus = 0;

  /// Everything this run paid, and the record it had to beat.
  int _runCoins = 0;
  int _bestBefore = 0;

  /// Prize of this run's ending; null until the last boss falls.
  int? _victoryReward;
  bool _firstVictory = false;

  /// Nothing is being played: defeat, or the ending waiting for a choice.
  bool get _ended => _game.over || _game.victory;
  Duration? _lastTick;
  double? _dragLastX;

  /// Only the arena repaints on every frame; the widgets around it rebuild
  /// when something they show has changed.
  final _frame = ValueNotifier(0);
  Object? _shown;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _best = widget.store.prefs.getInt('space.best') ?? 0;
    _unlockedLevel = (widget.store.prefs.getInt('space.unlocked') ?? 1).clamp(
      1,
      5,
    );
    _selectedLevel = _unlockedLevel;
    final savedCat = widget.store.prefs.getString('space.cat');
    final initialCat = savedCat == 'lady' ? SpaceCat.lady : SpaceCat.maru;
    _initRun(initialCat, _selectedLevel);
    _ticker = createTicker(_onTick)..start();
  }

  void _initRun(SpaceCat cat, int level) {
    _game = SpaceInvadersGame(
      leadCat: cat,
      startingLevel: level,
      seed: DateTime.now().millisecondsSinceEpoch & 0x7fffffff,
    );
    _lastPaidWave = _game.wave;
    _paidFieldCoins = 0;
    _paidScoreBonus = 0;
    _runCoins = 0;
    _bestBefore = _best;
    _victoryReward = null;
    _firstVictory = false;
    _endSaved = false;
    _lastTick = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Also when already paused: Android may close the app from here.
    if (state != AppLifecycleState.resumed) _saveBest();
    if (state != AppLifecycleState.resumed && _started && !_paused && !_ended) {
      setState(() {
        _paused = true;
        _leftHeld = false;
        _rightHeld = false;
        _fireHeld = false;
        _lastTick = null;
      });
      GameAudio.instance.pauseGame(true);
    }
  }

  @override
  void dispose() {
    _saveBest();
    GameAudio.instance.pauseGame(false);
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _frame.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    if (!_started || _paused || _ended) {
      _lastTick = elapsed;
      return;
    }
    final prev = _lastTick;
    _lastTick = elapsed;
    // The clock keeps counting while muted, so the first frame after a pause
    // has no valid reference and lasts a normal frame.
    final dt = prev == null
        ? 1 / 60
        : (elapsed - prev).inMicroseconds / 1e6;
    if (dt <= 0) return;

    final moveInput = (_rightHeld ? 1.0 : 0.0) - (_leftHeld ? 1.0 : 0.0);
    _game.step(dt, moveInput: moveInput, firing: _autoFire || _fireHeld);
    _drainEvents();
    _syncRewards();

    if (_ended && !_endSaved) {
      _finishRun();
    }
    if (!mounted) return;
    _frame.value++;
    final now = (SpaceHudState(_game), _ended, _runCoins);
    if (now != _shown) setState(() => _shown = now);
  }

  void _pay(int coins, {DailyGoal? goal}) {
    _runCoins += coins;
    unawaited(widget.store.collectLeapCoins(coins, goal: goal, steps: 1));
  }

  void _syncRewards() {
    if (_game.coinsCollected > _paidFieldCoins) {
      final delta = _game.coinsCollected - _paidFieldCoins;
      _paidFieldCoins = _game.coinsCollected;
      // Runs are never restored, so these counters already prevent paying twice
      // and no receipt has to live in the save forever.
      _pay(delta);
    }
    if (_game.level > _unlockedLevel && _game.level <= spaceLevels.length) {
      _unlockedLevel = _game.level;
      unawaited(widget.store.prefs.setInt('space.unlocked', _unlockedLevel));
    }
    if (_game.wave > _lastPaidWave) {
      final clearedWave = _lastPaidWave;
      _lastPaidWave = _game.wave;
      final isBossClear = clearedWave % 3 == 0;
      _pay(isBossClear ? 60 : 25, goal: DailyGoal.waves);
    }
    if (_game.campaignCompleted && _victoryReward == null) _payVictory();
  }

  /// Paid as soon as the last boss falls, so leaving early never loses it.
  void _payVictory() {
    const id = GameStore.spaceCampaignAchievement;
    _firstVictory = !widget.store.achievementUnlocked(id);
    if (_firstVictory) {
      _victoryReward = GameStore.achievementRewards[id]!.$2;
      _runCoins += _victoryReward!;
      unawaited(widget.store.unlockAchievement(id));
    } else {
      _victoryReward = GameStore.spaceRepeatVictoryCoins;
      _pay(_victoryReward!);
    }
    HapticFeedback.heavyImpact();
  }

  void _continueAfterVictory() {
    setState(() {
      _game.continueAfterVictory();
      _endSaved = false;
      _lastTick = null;
      _leftHeld = _rightHeld = _fireHeld = false;
    });
    _focusNode.requestFocus();
  }

  void _chooseLevel() => setState(() {
    _selectedLevel = _unlockedLevel;
    _initRun(_game.leadCat, _selectedLevel);
    _started = false;
    _paused = false;
  });

  void _drainEvents() {
    if (_game.pendingEvents.isEmpty) return;
    for (final ev in _game.pendingEvents) {
      switch (ev) {
        case SpaceEvent.shoot:
          GameAudio.instance.play(GameSfx.spaceShoot);
        case SpaceEvent.laser:
          GameAudio.instance.play(GameSfx.spaceLaser);
        case SpaceEvent.hit:
          GameAudio.instance.play(GameSfx.place);
        case SpaceEvent.enemyDown:
          GameAudio.instance.play(GameSfx.spaceExplosion);
        case SpaceEvent.power:
          GameAudio.instance.play(GameSfx.spacePower);
          if (_game.duoActive) GameAudio.instance.play(GameSfx.kitten);
          HapticFeedback.lightImpact();
        case SpaceEvent.coin:
          GameAudio.instance.play(GameSfx.coin);
        case SpaceEvent.hurt:
          GameAudio.instance.play(GameSfx.marusDefeat);
          HapticFeedback.mediumImpact();
        case SpaceEvent.waveClear:
          GameAudio.instance.play(GameSfx.kitten);
        case SpaceEvent.ufo:
          GameAudio.instance.play(GameSfx.abduction);
        case SpaceEvent.bossWarn:
          GameAudio.instance.play(GameSfx.spaceBossWarn);
          HapticFeedback.heavyImpact();
        case SpaceEvent.bossLand:
          GameAudio.instance.play(GameSfx.spaceExplosion);
          HapticFeedback.heavyImpact();
        case SpaceEvent.bossRage:
          GameAudio.instance.play(GameSfx.spaceBossWarn);
          HapticFeedback.heavyImpact();
        case SpaceEvent.miauReady:
          GameAudio.instance.play(GameSfx.kitten);
          HapticFeedback.lightImpact();
        case SpaceEvent.miau:
          GameAudio.instance.play(GameSfx.spaceBossDown);
          HapticFeedback.heavyImpact();
        case SpaceEvent.bossDown:
          GameAudio.instance.play(GameSfx.spaceBossDown);
          HapticFeedback.heavyImpact();
      }
    }
    _game.pendingEvents.clear();
  }

  void _saveBest() {
    if (_game.score <= _best) return;
    _best = _game.score;
    unawaited(widget.store.prefs.setInt('space.best', _best));
  }

  void _finishRun() {
    _endSaved = true;
    _syncRewards();
    _saveBest();
    if (_game.score > 0) {
      final bonus = (_game.score ~/ 25).clamp(5, 100);
      // A run that goes on after the ending only adds what is missing.
      final missing = bonus - _paidScoreBonus;
      if (missing > 0) {
        _paidScoreBonus = bonus;
        _pay(missing);
      }
    }
  }

  void _selectLead(SpaceCat cat) {
    setState(() {
      _game.leadCat = cat;
      unawaited(widget.store.prefs.setString('space.cat', cat.name));
    });
  }

  /// Back to the level that was lost, already unlocked, instead of the one the
  /// run started from. The endless stretch, too, goes on where it stopped.
  int get _retryLevel => _game.level;

  void _retry() {
    _selectedLevel = _retryLevel;
    _startOrRestart();
  }

  void _selectLevel(int level) {
    if (level > _unlockedLevel) return;
    setState(() {
      _selectedLevel = level;
      _game.startLevel(level);
    });
  }

  void _startOrRestart([SpaceCat? cat]) {
    _saveBest();
    GameAudio.instance.pauseGame(false);
    setState(() {
      _initRun(cat ?? _game.leadCat, _selectedLevel);
      _started = true;
      _paused = false;
      _lastTick = null;
      _leftHeld = false;
      _rightHeld = false;
      _fireHeld = false;
    });
    _focusNode.requestFocus();
  }

  void _useMiau() {
    if (!_started || _paused || _ended) return;
    if (_game.tryMiau()) setState(() {});
    _focusNode.requestFocus();
  }

  void _togglePause() {
    if (!_started || _ended) return;
    setState(() {
      _paused = !_paused;
      _lastTick = null;
      _leftHeld = _rightHeld = _fireHeld = false;
    });
    GameAudio.instance.pauseGame(_paused);
    _focusNode.requestFocus();
  }

  void _openAudioSettings() {
    final wasPaused = _paused;
    if (_started && !_paused && !_ended) {
      setState(() => _paused = true);
    }
    showDialog<void>(
      context: context,
      builder: (_) => AudioSettingsPanel(audio: GameAudio.instance),
    ).then((_) {
      if (mounted && _started && !wasPaused && !_ended) {
        setState(() {
          _paused = false;
          _lastTick = null;
          _leftHeld = _rightHeld = _fireHeld = false;
        });
      }
      if (mounted) _focusNode.requestFocus();
    });
  }

  void _showHelp() {
    final wasPaused = _paused;
    if (_started && !_paused && !_ended) {
      setState(() => _paused = true);
    }
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cómo jugar Miau Invaders'),
        content: const SingleChildScrollView(
          child: Text(
            'Supera los 5 niveles espaciales y derrota al jefe de cada sector. Al vencer al último ganas un premio y puedes seguir sin fin.\n\n'
            'Los refugios son tuyos: tus disparos los atraviesan y solo los rompe el enemigo. Se reparan un poco al pasar de nivel, no entre oleadas.\n\n'
            'Si la formación llega abajo, la misión termina aunque te queden corazones.\n\n'
            'Monedas y controles:\n'
            '• Desliza el dedo por el espacio o usa las flechas.\n'
            '• Con teclado: Espacio dispara, X lanza el zarpazo y Esc pausa.\n'
            '• Atrapa monedas doradas en pleno vuelo para sumarlas directo a tu monedero.\n\n'
            'Zarpazo cósmico:\n'
            '• Se carga con 15 disparos que den en un enemigo. Los que fallan no suman.\n'
            '• Cuando esté listo, toca el botón de la huella: golpea a todos y borra los disparos enemigos.\n\n'
            'Latas de poder:\n'
            '• Huellas: Maru y Lady vuelan juntos.\n'
            '• Plumas: disparo triple.\n'
            '• Punto rojo: láser que atraviesa enemigos.\n'
            '• Garras: disparo rápido.\n'
            '• Corazón: recupera una vida o activa el escudo.\n'
            '• Repite un arma en el mismo nivel y vuelve más fuerte, aunque la primera se haya acabado.\n\n'
            'Al llegar un jefe cae un corazón. A mitad de vida se enoja, suelta un arma y usa un ataque especial que siempre deja un espacio para escapar.',
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Listo'),
          ),
        ],
      ),
    ).then((_) {
      if (mounted && _started && !wasPaused && !_ended) {
        setState(() {
          _paused = false;
          _lastTick = null;
          _leftHeld = _rightHeld = _fireHeld = false;
        });
      }
      if (mounted) _focusNode.requestFocus();
    });
  }

  KeyEventResult _handleKey(FocusNode _, KeyEvent event) {
    final down = event is KeyDownEvent || event is KeyRepeatEvent;
    final up = event is KeyUpEvent;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.keyA) {
      if (down) _leftHeld = true;
      if (up) _leftHeld = false;
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.keyD) {
      if (down) _rightHeld = true;
      if (up) _rightHeld = false;
      return KeyEventResult.handled;
    }
    // Outside the game, space presses the focused button.
    if (key == LogicalKeyboardKey.space && !_started) {
      return KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.arrowUp) {
      if (down) {
        _fireHeld = true;
        if (_started && !_paused && !_ended) _game.tryFire();
      }
      if (up) _fireHeld = false;
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyX || key == LogicalKeyboardKey.arrowDown) {
      if (event is KeyDownEvent) _useMiau();
      return KeyEventResult.handled;
    }
    if ((key == LogicalKeyboardKey.keyP || key == LogicalKeyboardKey.escape) &&
        event is KeyDownEvent &&
        _started &&
        !_ended) {
      _togglePause();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    // Nothing to compute in the menu, paused or finished.
    _ticker.muted = !_started || _paused || _ended;
    final maruOutfit = widget.store.catCare.outfit(CatKind.maru);
    final ladyOutfit = widget.store.catCare.outfit(CatKind.lady);
    final playing = _started && !_paused && !_ended;

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKey,
      child: Scaffold(
        backgroundColor: const Color(0xff0d1533),
        body: SafeArea(
          child: Column(
            children: [
              SpaceHudBar(
                game: _game,
                best: math.max(_best, _game.score),
                coins: _runCoins,
                started: _started,
                paused: _paused,
                reduceMotion: _reduceMotion,
                onPause: _started && !_ended ? _togglePause : null,
                onHelp: _showHelp,
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) => Stack(
                    fit: StackFit.expand,
                    children: [
                      GestureDetector(
                        key: const ValueKey('space-invaders-arena'),
                        behavior: HitTestBehavior.opaque,
                        onPanStart: (d) => _dragLastX = d.localPosition.dx,
                        onPanUpdate: (d) {
                          if (!playing) return;
                          final prev = _dragLastX ?? d.localPosition.dx;
                          _dragLastX = d.localPosition.dx;
                          final view = SpaceInvadersPainter.viewOf(
                            constraints.biggest,
                          );
                          _game.moveBy(
                            (d.localPosition.dx - prev) *
                                view.width /
                                constraints.maxWidth,
                          );
                        },
                        onPanEnd: (_) => _dragLastX = null,
                        onPanCancel: () => _dragLastX = null,
                        onTap: () {
                          if (playing) {
                            _game.tryFire();
                          }
                        },
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: SpaceInvadersPainter(
                              game: _game,
                              maruOutfit: maruOutfit,
                              ladyOutfit: ladyOutfit,
                              reduceMotion: _reduceMotion,
                              repaint: _frame,
                            ),
                          ),
                        ),
                      ),
                      if (_started && !_ended)
                        SpaceContextBar(
                          game: _game,
                          reduceMotion: _reduceMotion,
                        ),
                      if (!_started)
                        _PilotStartOverlay(
                          leadCat: _game.leadCat,
                          maruOutfit: maruOutfit,
                          ladyOutfit: ladyOutfit,
                          selectedLevel: _selectedLevel,
                          unlockedLevel: _unlockedLevel,
                          campaignCompleted: widget.store.achievementUnlocked(
                            GameStore.spaceCampaignAchievement,
                          ),
                          onSelectCat: _selectLead,
                          onSelectLevel: _selectLevel,
                          onAudioSettings: _openAudioSettings,
                          onStart: () => _startOrRestart(),
                        ),
                      if (_started && _paused && !_ended)
                        _PauseOverlay(
                          onResume: _togglePause,
                          onAudioSettings: _openAudioSettings,
                          onRestart: () => _startOrRestart(),
                          onExit: () => Navigator.pop(context),
                        ),
                      if (_game.over)
                        SpaceDefeatOverlay(
                          game: _game,
                          coins: _runCoins,
                          previousBest: _bestBefore,
                          retryLevel: _retryLevel,
                          outfit: _game.leadCat == SpaceCat.maru
                              ? maruOutfit
                              : ladyOutfit,
                          onAgain: _retry,
                          onChangeLevel: _chooseLevel,
                          onHome: () => Navigator.pop(context),
                        ),
                      if (_game.victory)
                        SpaceVictoryOverlay(
                          score: _game.score,
                          coins: _runCoins,
                          best: math.max(_best, _game.score),
                          reward: _victoryReward ?? 0,
                          firstTime: _firstVictory,
                          maruOutfit: maruOutfit,
                          ladyOutfit: ladyOutfit,
                          onContinue: _continueAfterVictory,
                          onChangeLevel: _chooseLevel,
                          onHome: () => Navigator.pop(context),
                        ),
                    ],
                  ),
                ),
              ),
              SpaceControlsBar(
                enabled: playing,
                miauCharge: _game.miauCharge,
                onMiau: _useMiau,
                autoFire: _autoFire,
                onLeftChanged: (v) => setState(() => _leftHeld = v),
                onRightChanged: (v) => setState(() => _rightHeld = v),
                onFireTap: () {
                  if (playing) {
                    _game.tryFire();
                  }
                },
                onToggleAutoFire: () {
                  setState(() => _autoFire = !_autoFire);
                  _focusNode.requestFocus();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PilotStartOverlay extends StatelessWidget {
  const _PilotStartOverlay({
    required this.leadCat,
    required this.maruOutfit,
    required this.ladyOutfit,
    required this.selectedLevel,
    required this.unlockedLevel,
    required this.campaignCompleted,
    required this.onSelectCat,
    required this.onSelectLevel,
    required this.onAudioSettings,
    required this.onStart,
  });

  final SpaceCat leadCat;
  final CatOutfit maruOutfit, ladyOutfit;
  final int selectedLevel;
  final int unlockedLevel;
  final bool campaignCompleted;
  final ValueChanged<SpaceCat> onSelectCat;
  final ValueChanged<int> onSelectLevel;
  final VoidCallback onAudioSettings;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) => Container(
    color: const Color(0xcc0d1533),
    alignment: Alignment.center,
    padding: const EdgeInsets.all(10),
    child: SingleChildScrollView(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Card(
          color: const Color(0xff1c2859),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xff67c9ff), width: 1.5),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Defiende la galaxia',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontFamily: 'Fredoka',
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                ExcludeSemantics(
                  child: SizedBox(
                    height: 96,
                    width: 150,
                    child: CustomPaint(
                      painter: SpaceBossPortrait(
                        spaceLevels[selectedLevel - 1].bossKind,
                      ),
                    ),
                  ),
                ),
                Text(
                  'Jefe: ${spaceLevels[selectedLevel - 1].bossName}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xffffd878),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Nivel $selectedLevel · ${spaceLevels[selectedLevel - 1].name}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xffa9f4ff),
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                if (campaignCompleted) ...[
                  const SizedBox(height: 4),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.star_rounded,
                        size: 18,
                        color: Color(0xffffd34d),
                      ),
                      SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Campaña completada',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xffffe566),
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final lvl in spaceLevels)
                      ChoiceChip(
                        label: Text('Nv ${lvl.level}'),
                        selected: selectedLevel == lvl.level,
                        onSelected: lvl.level <= unlockedLevel
                            ? (_) => onSelectLevel(lvl.level)
                            : null,
                        selectedColor: const Color(0xffa9f4ff),
                        disabledColor: const Color(0xff19234d),
                        backgroundColor: const Color(0xff283875),
                        labelStyle: TextStyle(
                          color: lvl.level > unlockedLevel
                              ? Colors.white38
                              : selectedLevel == lvl.level
                              ? const Color(0xff141c38)
                              : Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final (cat, outfit, name, shot, color) in [
                      (
                        SpaceCat.maru,
                        maruOutfit,
                        'Maru',
                        'Lanza huellas',
                        const Color(0xff67c9ff),
                      ),
                      (
                        SpaceCat.lady,
                        ladyOutfit,
                        'Lady',
                        'Lanza corazones',
                        const Color(0xfff584ca),
                      ),
                    ])
                      _PilotCard(
                        cat: cat,
                        outfit: outfit,
                        name: name,
                        shot: shot,
                        color: color,
                        selected: leadCat == cat,
                        onTap: () => onSelectCat(cat),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      backgroundColor: const Color(0xffa9f4ff),
                      foregroundColor: const Color(0xff141c38),
                    ),
                    onPressed: onStart,
                    icon: const Icon(Icons.rocket_launch_rounded),
                    label: const Text('¡Despegar!'),
                  ),
                ),
                const SizedBox(height: 6),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    foregroundColor: const Color(0xffd7e6ff),
                  ),
                  onPressed: onAudioSettings,
                  icon: const Icon(Icons.volume_up_rounded),
                  label: const Text('Sonido y música'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _PilotCard extends StatelessWidget {
  const _PilotCard({
    required this.cat,
    required this.outfit,
    required this.name,
    required this.shot,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final SpaceCat cat;
  final CatOutfit outfit;
  final String name, shot;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: selected ? const Color(0xff34478f) : const Color(0xff222f66),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? color : const Color(0xff3d4c8c),
          width: selected ? 3 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 132),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                ExcludeSemantics(
                  child: SizedBox(
                    height: 84,
                    width: 100,
                    child: CustomPaint(painter: SpacePilotPainter(cat, outfit)),
                  ),
                ),
                Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
                Text(
                  shot,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xffd7e6ff),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _PauseOverlay extends StatelessWidget {
  const _PauseOverlay({
    required this.onResume,
    required this.onAudioSettings,
    required this.onRestart,
    required this.onExit,
  });

  final VoidCallback onResume, onAudioSettings, onRestart, onExit;

  @override
  Widget build(BuildContext context) => Container(
    color: const Color(0xcc0d1533),
    alignment: Alignment.center,
    padding: const EdgeInsets.all(14),
    child: SingleChildScrollView(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Card(
          color: const Color(0xff1c2859),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Partida en pausa',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: onResume,
                    child: const Text('Seguir jugando'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: onAudioSettings,
                    child: const Text('Sonido y música'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: onRestart,
                    child: const Text('Reiniciar'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      foregroundColor: const Color(0xffd7e6ff),
                    ),
                    onPressed: onExit,
                    child: const Text('Salir'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
