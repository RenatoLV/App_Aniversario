import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../audio_settings_panel.dart';
import '../cat_character.dart';
import '../game_audio.dart';
import '../store.dart';
import 'space_invaders_game.dart';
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

  /// Prize of this run's ending; null until the last boss falls.
  int? _victoryReward;
  bool _firstVictory = false;

  /// Nothing is being played: defeat, or the ending waiting for a choice.
  bool get _ended => _game.over || _game.victory;
  Duration? _lastTick;
  double? _dragLastX;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _best = widget.store.prefs.getInt('space.best') ?? 0;
    _unlockedLevel =
        (widget.store.prefs.getInt('space.unlocked') ?? 1).clamp(1, 5);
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
    if (state != AppLifecycleState.resumed &&
        _started &&
        !_paused &&
        !_ended) {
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
    if (prev == null) return;
    final dt = (elapsed - prev).inMicroseconds / 1e6;
    if (dt <= 0) return;

    final moveInput = (_rightHeld ? 1.0 : 0.0) - (_leftHeld ? 1.0 : 0.0);
    _game.step(
      dt,
      moveInput: moveInput,
      firing: _autoFire || _fireHeld,
    );
    _drainEvents();
    _syncRewards();

    if (_ended && !_endSaved) {
      _finishRun();
    }
    if (mounted) setState(() {});
  }

  void _syncRewards() {
    if (_game.coinsCollected > _paidFieldCoins) {
      final delta = _game.coinsCollected - _paidFieldCoins;
      _paidFieldCoins = _game.coinsCollected;
      // Runs are never restored, so these counters already prevent paying twice
      // and no receipt has to live in the save forever.
      unawaited(widget.store.collectLeapCoins(delta));
    }
    if (_game.level > _unlockedLevel && _game.level <= spaceLevels.length) {
      _unlockedLevel = _game.level;
      unawaited(widget.store.prefs.setInt('space.unlocked', _unlockedLevel));
    }
    if (_game.wave > _lastPaidWave) {
      final clearedWave = _lastPaidWave;
      _lastPaidWave = _game.wave;
      final isBossClear = clearedWave % 3 == 0;
      unawaited(
        widget.store.collectLeapCoins(isBossClear ? 60 : 25),
      );
    }
    if (_game.campaignCompleted && _victoryReward == null) _payVictory();
  }

  /// Paid as soon as the last boss falls, so leaving early never loses it.
  void _payVictory() {
    const id = GameStore.spaceCampaignAchievement;
    _firstVictory = !widget.store.achievementUnlocked(id);
    if (_firstVictory) {
      _victoryReward = GameStore.achievementRewards[id]!.$2;
      unawaited(widget.store.unlockAchievement(id));
    } else {
      _victoryReward = GameStore.spaceRepeatVictoryCoins;
      unawaited(widget.store.collectLeapCoins(_victoryReward!));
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
        unawaited(widget.store.collectLeapCoins(missing));
      }
    }
  }

  void _selectLead(SpaceCat cat) {
    setState(() {
      _game.leadCat = cat;
      unawaited(widget.store.prefs.setString('space.cat', cat.name));
    });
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
      _leftHeld = false;
      _rightHeld = false;
      _fireHeld = false;
    });
    _focusNode.requestFocus();
  }

  void _togglePause() {
    if (!_started || _ended) return;
    setState(() {
      _paused = !_paused;
      _lastTick = null;
    });
    GameAudio.instance.pauseGame(_paused);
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
        });
      }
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
            'Los refugios son tuyos: tus disparos los atraviesan y solo los rompe el enemigo.\n\n'
            'Monedas y controles:\n'
            '• Desliza el dedo por el espacio o usa las flechas.\n'
            '• Atrapa monedas doradas en pleno vuelo para sumarlas directo a tu monedero.\n\n'
            'Poderes especiales:\n'
            '• 2× Dúo: salen Maru y Lady juntos.\n'
            '• 3V / LZ / ++: triple disparo, láser perforante o fuego rápido (recoger el mismo poder lo evoluciona a Súper!).\n'
            '• ES Escudo: cura un corazón o activa escudo estelar.',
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
        });
      }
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
    if (key == LogicalKeyboardKey.arrowRight || key == LogicalKeyboardKey.keyD) {
      if (down) _rightHeld = true;
      if (up) _rightHeld = false;
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.arrowUp) {
      if (down) {
        _fireHeld = true;
        if (_started && !_paused && !_ended) _game.tryFire();
      }
      if (up) _fireHeld = false;
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyP && event is KeyDownEvent) {
      _togglePause();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final maruOutfit = widget.store.catCare.outfit(CatKind.maru);
    final ladyOutfit = widget.store.catCare.outfit(CatKind.lady);
    final boss = _game.activeBoss;

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKey,
      child: Scaffold(
        backgroundColor: const Color(0xff0d1533),
        appBar: AppBar(
          backgroundColor: const Color(0xff141f4a),
          foregroundColor: Colors.white,
          title: Text('Miau Invaders · Nv.${_game.level}'),
          actions: [
            if (_started && !_ended)
              IconButton(
                tooltip: _paused ? 'Reanudar' : 'Pausar',
                icon: Icon(_paused ? Icons.play_arrow_rounded : Icons.pause_rounded),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: _togglePause,
              ),
            IconButton(
              tooltip: 'Cómo jugar',
              icon: const Icon(Icons.help_outline_rounded),
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: _showHelp,
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              _HudBar(game: _game, best: math.max(_best, _game.score)),
              if (boss != null) _BossBar(boss: boss, levelDef: _game.levelDef),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: LayoutBuilder(
                    builder: (context, constraints) => ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          GestureDetector(
                            key: const ValueKey('space-invaders-arena'),
                            behavior: HitTestBehavior.opaque,
                            onPanStart: (d) => _dragLastX = d.localPosition.dx,
                            onPanUpdate: (d) {
                              if (!_started || _paused || _ended) return;
                              final prev = _dragLastX ?? d.localPosition.dx;
                              _dragLastX = d.localPosition.dx;
                              final scale = math.min(
                                constraints.maxWidth / SpaceInvadersGame.arenaWidth,
                                constraints.maxHeight / SpaceInvadersGame.arenaHeight,
                              );
                              if (scale > 0) {
                                _game.moveBy((d.localPosition.dx - prev) / scale);
                                setState(() {});
                              }
                            },
                            onPanEnd: (_) => _dragLastX = null,
                            onPanCancel: () => _dragLastX = null,
                            onTap: () {
                              if (_started && !_paused && !_ended) {
                                _game.tryFire();
                                setState(() {});
                              }
                            },
                            child: CustomPaint(
                              painter: SpaceInvadersPainter(
                                game: _game,
                                maruOutfit: maruOutfit,
                                ladyOutfit: ladyOutfit,
                                reduceMotion: _reduceMotion,
                              ),
                            ),
                          ),
                          if (!_started)
                            _PilotStartOverlay(
                              leadCat: _game.leadCat,
                              selectedLevel: _selectedLevel,
                              unlockedLevel: _unlockedLevel,
                              campaignCompleted: widget.store
                                  .achievementUnlocked(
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
                            _GameOverOverlay(
                              score: _game.score,
                              level: _game.level,
                              coins: _game.coinsCollected,
                              best: math.max(_best, _game.score),
                              onAgain: () => _startOrRestart(),
                              onChangeLevel: _chooseLevel,
                              onHome: () => Navigator.pop(context),
                            ),
                          if (_game.victory)
                            SpaceVictoryOverlay(
                              score: _game.score,
                              coins: _game.coinsCollected,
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
                ),
              ),
              _ControlsBar(
                enabled: _started && !_paused && !_ended,
                autoFire: _autoFire,
                onLeftChanged: (v) => setState(() => _leftHeld = v),
                onRightChanged: (v) => setState(() => _rightHeld = v),
                onFireTap: () {
                  if (_started && !_paused && !_ended) {
                    _game.tryFire();
                    setState(() {});
                  }
                },
                onToggleAutoFire: () => setState(() => _autoFire = !_autoFire),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HudBar extends StatelessWidget {
  const _HudBar({required this.game, required this.best});
  final SpaceInvadersGame game;
  final int best;

  @override
  Widget build(BuildContext context) {
    final weaponName = switch (game.weaponTimer > 0 ? game.weapon : SpaceWeapon.normal) {
      SpaceWeapon.spread =>
        '${game.weaponLevel >= 2 ? '5V' : '3V'} ${game.weaponTimer.ceil()}s',
      SpaceWeapon.laser =>
        '${game.weaponLevel >= 2 ? 'LZ+' : 'LZ'} ${game.weaponTimer.ceil()}s',
      SpaceWeapon.rapid =>
        '${game.weaponLevel >= 2 ? '+++' : '++'} ${game.weaponTimer.ceil()}s',
      SpaceWeapon.normal => null,
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      color: const Color(0xff131c42),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'Pts ${game.score} · Récord $best',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            'Nv ${game.level}-${game.waveInLevel}',
            style: const TextStyle(
              color: Color(0xffa9f4ff),
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            '🪙 ${game.coinsCollected}',
            semanticsLabel: '${game.coinsCollected} monedas recogidas',
            style: const TextStyle(
              color: Color(0xffffe566),
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            '${'♥' * game.lives}${game.shield ? ' +ES' : ''}',
            semanticsLabel:
                '${game.lives} vidas${game.shield ? ', escudo activo' : ''}',
            style: const TextStyle(
              color: Color(0xffff9ec2),
              fontWeight: FontWeight.w900,
            ),
          ),
          if (game.duoActive)
            _PowerBadge(
              label: 'Dúo ${game.duoTimer.ceil()}s',
              color: const Color(0xffff84c6),
            ),
          if (weaponName != null)
            _PowerBadge(label: weaponName, color: const Color(0xff54e2c2)),
        ],
      ),
    );
  }
}

class _BossBar extends StatelessWidget {
  const _BossBar({required this.boss, required this.levelDef});
  final SpaceEnemy boss;
  final SpaceLevelDef levelDef;

  @override
  Widget build(BuildContext context) {
    final ratio = (boss.hp / boss.maxHp).clamp(0.0, 1.0);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      color: const Color(0xff23143d),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Jefe · ${levelDef.bossName} (${boss.hp}/${boss.maxHp})',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xffffd878),
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 3),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 7,
              backgroundColor: const Color(0xff3c2463),
              valueColor: const AlwaysStoppedAnimation(Color(0xffff638b)),
            ),
          ),
        ],
      ),
    );
  }
}

class _PowerBadge extends StatelessWidget {
  const _PowerBadge({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      label,
      style: const TextStyle(
        color: Color(0xff141c38),
        fontWeight: FontWeight.w900,
        fontSize: 12,
      ),
    ),
  );
}

class _PilotStartOverlay extends StatelessWidget {
  const _PilotStartOverlay({
    required this.leadCat,
    required this.selectedLevel,
    required this.unlockedLevel,
    required this.campaignCompleted,
    required this.onSelectCat,
    required this.onSelectLevel,
    required this.onAudioSettings,
    required this.onStart,
  });

  final SpaceCat leadCat;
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
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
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
                  const Text(
                    '⭐ Campaña completada',
                    semanticsLabel: 'Campaña completada',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xffffe566),
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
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
                    _CatChoiceChip(
                      label: 'Maru',
                      selected: leadCat == SpaceCat.maru,
                      color: const Color(0xff67c9ff),
                      onTap: () => onSelectCat(SpaceCat.maru),
                    ),
                    _CatChoiceChip(
                      label: 'Lady',
                      selected: leadCat == SpaceCat.lady,
                      color: const Color(0xfff584ca),
                      onTap: () => onSelectCat(SpaceCat.lady),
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

class _CatChoiceChip extends StatelessWidget {
  const _CatChoiceChip({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    label: Text(label),
    selected: selected,
    onSelected: (_) => onTap(),
    selectedColor: color,
    backgroundColor: const Color(0xff283875),
    labelStyle: TextStyle(
      color: selected ? const Color(0xff141c38) : Colors.white,
      fontWeight: FontWeight.w800,
    ),
    materialTapTargetSize: MaterialTapTargetSize.padded,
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

class _GameOverOverlay extends StatelessWidget {
  const _GameOverOverlay({
    required this.score,
    required this.level,
    required this.coins,
    required this.best,
    required this.onAgain,
    required this.onChangeLevel,
    required this.onHome,
  });

  final int score, level, coins, best;
  final VoidCallback onAgain, onChangeLevel, onHome;

  @override
  Widget build(BuildContext context) => Container(
    color: const Color(0xd90d1533),
    alignment: Alignment.center,
    padding: const EdgeInsets.all(14),
    child: SingleChildScrollView(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Card(
          color: const Color(0xff1c2859),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xffa9f4ff), width: 1.5),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  '¡Fin de la misión!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$score puntos · Nivel $level\n🪙 $coins monedas recogidas · Récord: $best',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xffd7e6ff)),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      backgroundColor: const Color(0xffa9f4ff),
                      foregroundColor: const Color(0xff141c38),
                    ),
                    onPressed: onAgain,
                    child: const Text('Jugar otra vez'),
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
                    onPressed: onChangeLevel,
                    child: const Text('Elegir nivel'),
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
                    onPressed: onHome,
                    child: const Text('Volver'),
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

class _ControlsBar extends StatelessWidget {
  const _ControlsBar({
    required this.enabled,
    required this.autoFire,
    required this.onLeftChanged,
    required this.onRightChanged,
    required this.onFireTap,
    required this.onToggleAutoFire,
  });

  final bool enabled;
  final bool autoFire;
  final ValueChanged<bool> onLeftChanged;
  final ValueChanged<bool> onRightChanged;
  final VoidCallback onFireTap;
  final VoidCallback onToggleAutoFire;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    color: const Color(0xff141f4a),
    child: Wrap(
      spacing: 8,
      runSpacing: 6,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Wrap(
          spacing: 8,
          children: [
            _HoldButton(
              label: 'Mover a la izquierda',
              icon: Icons.chevron_left_rounded,
              onHoldChanged: onLeftChanged,
              onTapFallback: onLeftChanged,
            ),
            _HoldButton(
              label: 'Mover a la derecha',
              icon: Icons.chevron_right_rounded,
              onHoldChanged: onRightChanged,
              onTapFallback: onRightChanged,
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Tooltip(
              message: autoFire
                  ? 'Disparo automático activado'
                  : 'Disparo automático desactivado',
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor:
                      autoFire ? const Color(0xffa9f4ff) : Colors.white70,
                  side: BorderSide(
                    color: autoFire ? const Color(0xffa9f4ff) : Colors.white30,
                  ),
                ),
                onPressed: onToggleAutoFire,
                child: Text(autoFire ? 'Auto' : 'Manual'),
              ),
            ),
            Tooltip(
              message: 'Disparar',
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  backgroundColor: const Color(0xffff84c6),
                  foregroundColor: const Color(0xff141c38),
                ),
                onPressed: enabled ? onFireTap : null,
                child: const Icon(Icons.bolt_rounded),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _HoldButton extends StatelessWidget {
  const _HoldButton({
    required this.label,
    required this.icon,
    required this.onHoldChanged,
    required this.onTapFallback,
  });

  final String label;
  final IconData icon;
  final ValueChanged<bool> onHoldChanged;
  final ValueChanged<bool> onTapFallback;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: Tooltip(
      message: label,
      child: Listener(
        onPointerDown: (_) => onHoldChanged(true),
        onPointerUp: (_) => onHoldChanged(false),
        onPointerCancel: (_) => onHoldChanged(false),
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(52, 48),
            foregroundColor: Colors.white,
            side: const BorderSide(color: Colors.white30),
          ),
          onPressed: () => onTapFallback(false),
          child: Icon(icon, size: 28),
        ),
      ),
    ),
  );
}
