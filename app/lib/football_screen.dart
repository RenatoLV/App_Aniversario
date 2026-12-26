import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'juice.dart';
import 'christmas_season.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'cat_character.dart';
import 'audio_settings_panel.dart';
import 'cat_selector.dart';
import 'coin_badge.dart';
import 'game_pause_sheet.dart';
import 'game_result.dart';
import 'pc_controls.dart';
import 'football_game.dart';
import 'game_audio.dart';
import 'house_day_cycle.dart';
import 'patio_art.dart';
import 'patio_weather_bar.dart';
import 'patio_weather.dart';
import 'store.dart';
import 'text_cache.dart';

class FootballScreen extends StatefulWidget {
  const FootballScreen({
    super.key,
    required this.store,
    required this.weather,
    this.clock,
  });
  final GameStore store;
  final PatioWeather weather;
  final DateTime Function()? clock;
  @override
  State<FootballScreen> createState() => _FootballScreenState();
}

class _FootballScreenState extends State<FootballScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final FootballGame game;
  late final Ticker ticker;
  late final AnimationController breeze;
  late final AnimationController clouds;
  late final String session;
  Duration _last = Duration.zero, _downAt = Duration.zero;
  int? _pointer;
  Offset _start = Offset.zero, _end = Offset.zero;
  final List<Offset> _path = [];
  CatKind keeper = CatKind.maru;
  CatKind get kicker => keeper == CatKind.maru ? CatKind.lady : CatKind.maru;
  String get _keeperName => CatSelector.nameOf(keeper);
  String get _kickerName => CatSelector.nameOf(kicker);
  bool _manualPaused = false, _backgrounded = false, _window = false;
  bool get _paused => _manualPaused || _backgrounded || _window;
  bool _wasReady = true;

  /// The shots of the running shoot-out; null while playing freely.
  List<bool>? _round;
  static const roundShots = 5, roundWin = 3;
  bool get _roundOver => (_round?.length ?? 0) >= roundShots;
  String _message = 'Desliza la pelota hacia el arco';
  @override
  void initState() {
    super.initState();
    session = FootballGame.newSessionId();
    game = FootballGame(
      onResult: _result,
      onPost: () => GameAudio.instance.play(GameSfx.footballPost),
      memory: widget.store.footballKeeperMemory,
    )..addListener(_readyChanged);
    breeze = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();
    clouds = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 160),
    )..repeat();
    ticker = createTicker((elapsed) {
      final dt = _last == Duration.zero
          ? 0.0
          : (elapsed - _last).inMicroseconds / 1000000;
      _last = elapsed;
      if (!_paused) game.tick(dt.clamp(0.0, .05));
    })..start();
    WidgetsBinding.instance.addObserver(this);
  }

  static const _best = GameStore.footballGoalCoins;

  /// Between shots nothing moves but the sky, which has its own clock.
  void _syncTicker() {
    final still = _paused || !game.flying;
    if (ticker.muted == still) return;
    ticker.muted = still;
    _last = Duration.zero;
  }

  void _readyChanged() {
    _syncTicker();
    if (game.ready == _wasReady) return;
    _wasReady = game.ready;
    if (game.ready && _roundOver) {
      unawaited(_finishRound());
    } else if (game.ready && mounted) {
      setState(
        () => _message =
            'Cambia de esquina o curva tu trazo · hasta +$_best'
            '${game.target == null ? '' : ' · ¡Diana dorada: +${FootballGame.targetCoins}!'}',
      );
    }
  }

  /// A shoot-out already begun is not thrown away by a stray touch.
  bool get _roundRunning => (_round?.isNotEmpty ?? false) && !_roundOver;
  bool get _idle => game.ready && _pointer == null;

  Future<bool> _confirmLeave() async {
    if (!_roundRunning) return true;
    _hold(true);
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('goal-leave-round'),
        scrollable: true,
        title: const Text('¿Dejar la tanda?'),
        content: Text(
          'Van ${_round!.length} de $roundShots tiros. Las monedas de tus goles ya son tuyas, pero esta tanda no contará.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Dejarla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Seguir jugando'),
          ),
        ],
      ),
    );
    if (!mounted) return false;
    _hold(false);
    return leave == true;
  }

  Future<void> _setRound(bool on) async {
    if (!_idle || on == (_round != null)) return;
    if (!on && !await _confirmLeave()) return;
    if (!mounted) return;
    on ? _startRound() : _freeShots();
  }

  void _startRound() {
    game.restartCount();
    setState(() {
      _round = [];
      _message =
          'Tanda de $roundShots: marca $roundWin o más para ganarle a $_keeperName';
    });
  }

  void _freeShots() => setState(() {
    _round = null;
    _message = 'Desliza la pelota hacia el arco';
  });

  Future<void> _exit() async {
    if (await _confirmLeave() && mounted) Navigator.pop(context);
  }

  /// Help, sound and questions stop the game without the pause sheet.
  void _hold(bool on) {
    if (!mounted) return;
    setState(() => _window = on);
    _syncPause();
  }

  bool _showingResult = false;
  Future<void> _finishRound() async {
    if (_showingResult || !mounted) return;
    _showingResult = true;
    final goals = _round!.where((v) => v).length, won = goals >= roundWin;
    if (won) unawaited(widget.store.unlockAchievement('football:shootout'));
    var free = false;
    final again = await showGameResult(
      context,
      game: ResultTheme.football,
      victory: won,
      title: won
          ? '¡$_kickerName ganó la tanda!'
          : '¡$_keeperName ganó la tanda!',
      detail: 'Fútbol de patitas · Duelo de $_kickerName contra $_keeperName',
      stat: '$goals de $roundShots ${goals == 1 ? 'gol' : 'goles'}',
      caption:
          'Récord de racha: ${widget.store.footballBestStreak}\nLas monedas de cada gol ya están guardadas.',
      again: 'Otra tanda',
      onKeep: won
          ? () => widget.store.keepMoment(
              '⚽ $_kickerName ganó la tanda con $goals de $roundShots goles.',
            )
          : null,
      other: 'Tiros libres',
      onOther: () => free = true,
    );
    _showingResult = false;
    if (!mounted) return;
    if (again == true) {
      _startRound();
    } else if (free) {
      _freeShots();
    } else {
      Navigator.pop(context);
    }
  }

  void _togglePause() {
    setState(() => _manualPaused = !_manualPaused);
    _syncPause();
  }

  bool _silent = false;
  void _syncPause() {
    _syncTicker();
    if (_silent != _paused) {
      _silent = _paused;
      GameAudio.instance.pauseGame(_paused);
    }
    _pointer = null;
    game.cancelAim();
    if (_paused || MediaQuery.disableAnimationsOf(context)) {
      breeze.stop();
      clouds.stop();
    } else if (!breeze.isAnimating) {
      breeze.repeat();
      clouds.repeat();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPause();
  }

  void _result(FootballResult result, int streak, int attempt) {
    if (!_roundOver) _round?.add(result == FootballResult.goal);
    if (result == FootballResult.goal) {
      unawaited(
        widget.store.recordFootballGoal(
          'goal:$session:$attempt',
          streak,
          reward: game.reward,
        ),
      );
      HapticFeedback.lightImpact();
      GameAudio.instance.play(GameSfx.footballGoal);
    } else {
      GameAudio.instance.play(
        result == FootballResult.save ? GameSfx.footballSave : GameSfx.jump,
      );
    }
    if (mounted) {
      setState(
        () => _message = switch (result) {
          FootballResult.goal =>
            game.hitTarget
                ? '¡Diana dorada! +${game.reward} monedas'
                : game.surprised
                ? game.goalCoins < GameStore.footballGoalCoins
                      ? '¡Golazo con curva! +${game.goalCoins} por repetir esquina · Cambia y gana +$_best'
                      : '¡Golazo con curva! +${game.goalCoins} monedas'
                : game.goalCoins < GameStore.footballGoalCoins
                ? '¡Gol! +${game.goalCoins} · Cambia de esquina y gana más'
                : '¡Gol! +${game.goalCoins} monedas',
          FootballResult.save when game.anticipated =>
            '¡$_keeperName te leyó! Cambia de esquina o usa curva',
          FootballResult.save => '¡$_keeperName atajó! Intenta a una esquina',
          FootballResult.weak => 'Un poco más de fuerza en el próximo tiro',
          FootballResult.wide =>
            game.touchedPost
                ? '¡Al poste! Prueba otra vez'
                : '¡Por poquito! Tira otra vez',
        },
      );
    }
  }

  Future<void> _help() async {
    _hold(true);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Cómo jugar'),
        content: const Text(
          'Tiro: toca la pelota o cerca de ella, desliza hacia el arco y suelta. La línea muestra hasta dónde llega.\n\n'
          'Curva: dibuja una curva y la línea cambia a naranja. Engaña al arquero si no se la espera.\n\n'
          'Duelo: uno ataja y el otro patea, con la ropa que llevan en la casita. En la tanda de 5, ganas con 3 goles o más.\n\n'
          'Arquero: recuerda tus esquinas y también tus curvas. Un «!» avisa que te leyó y un «?!» que lo sorprendiste.\n\n'
          'Monedas: un gol da 25. Si repites la esquina de tu último gol da 12 y después 6. Los tiros atajados no bajan el premio.\n\n'
          'Diana dorada: aparece cada cuatro tiros. Si la pelota entra por ella, ganas 15 más.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
    _hold(false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _backgrounded = state != AppLifecycleState.resumed;
    _syncPause();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_silent) GameAudio.instance.pauseGame(false);
    ticker.dispose();
    breeze.dispose();
    clouds.dispose();
    game.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HouseDayCycle(
    clock: widget.clock,
    builder: (context, light) => PopScope(
      canPop: !_roundRunning,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) unawaited(_exit());
      },
      child: EscapeShortcut(
        onEscape: _togglePause,
        child: Scaffold(
          appBar: AppBar(
            title: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('Fútbol de patitas'),
            ),
            actions: [
              IconButton(
                tooltip: 'Cómo jugar',
                icon: const Icon(Icons.help_outline_rounded),
                onPressed: _help,
              ),
              AudioSettingsButton(
                onOpen: () => _hold(true),
                onClose: () => _hold(false),
              ),
              IconButton(
                key: const ValueKey('goal-pause'),
                tooltip: _manualPaused ? 'Reanudar' : 'Pausar',
                icon: Icon(
                  _manualPaused
                      ? Icons.play_arrow_rounded
                      : Icons.pause_rounded,
                ),
                onPressed: _togglePause,
              ),
            ],
          ),
          body: Stack(
            children: [
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, bounds) {
                    final lines =
                        MediaQuery.textScalerOf(context).scale(12) > 16 ? 3 : 2;
                    final panels = <Widget>[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: PatioWeatherBar(
                          weather: widget.weather,
                          light: light,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            children: [
                              Text(
                                '${game.goals} ${game.goals == 1 ? 'gol' : 'goles'}',
                                key: const ValueKey('goal-score'),
                                style: const TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              AnimatedBuilder(
                                animation: widget.store,
                                builder: (context, _) => CoinBadge(
                                  widget.store.coins,
                                  framed: false,
                                  size: 15,
                                  textKey: const ValueKey('goal-coins'),
                                ),
                              ),
                              if (_round case final List<bool> shots)
                                Semantics(
                                  label:
                                      'Tanda: ${shots.where((v) => v).length} goles en ${shots.length} de $roundShots tiros',
                                  child: Row(
                                    key: const ValueKey('goal-round'),
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      for (var i = 0; i < roundShots; i++)
                                        Icon(
                                          i >= shots.length
                                              ? Icons.circle_outlined
                                              : shots[i]
                                              ? Icons.sports_soccer_rounded
                                              : Icons.cancel_rounded,
                                          size: 18,
                                          color: i >= shots.length
                                              ? const Color(0xff63776c)
                                              : shots[i]
                                              ? const Color(0xff2f7a4f)
                                              : const Color(0xffb3492c),
                                        ),
                                    ],
                                  ),
                                )
                              else
                                Text(
                                  'Racha: ${game.streak} · Récord: ${widget.store.footballBestStreak}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Text(
                              'Arquero: ',
                              style: TextStyle(fontSize: 12),
                            ),
                            CatSelector(
                              selected: keeper,
                              keyPrefix: 'goal-keeper-',
                              // In a shoot-out the duel is already set.
                              onSelected: _idle && (_round?.isEmpty ?? true)
                                  ? (cat) => setState(() => keeper = cat)
                                  : null,
                            ),
                            const SizedBox(width: 8),
                            ChoiceChip(
                              key: const ValueKey('goal-round-toggle'),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.padded,
                              label: const Text('Tanda de 5'),
                              selected: _round != null,
                              onSelected: _idle ? _setRound : null,
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, bounds) {
                            final width = math.min(
                              bounds.maxWidth - 24,
                              bounds.maxHeight *
                                  FootballGame.width /
                                  FootballGame.height,
                            );
                            final height =
                                width *
                                FootballGame.height /
                                FootballGame.width;
                            Offset position(Offset local) => Offset(
                              local.dx * FootballGame.width / width,
                              local.dy * FootballGame.height / height,
                            );
                            return Center(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(24),
                                child: SizedBox(
                                  width: width,
                                  height: height,
                                  child: Semantics(
                                    label:
                                        'Pelota de fútbol: tócala, desliza hacia el arco y suelta para tirar. Dibuja una curva para darle efecto',
                                    child: Listener(
                                      key: const ValueKey('goal-field'),
                                      behavior: HitTestBehavior.opaque,
                                      onPointerDown: (event) {
                                        if (_paused ||
                                            _roundOver ||
                                            _pointer != null ||
                                            (position(event.localPosition) -
                                                        FootballGame.origin)
                                                    .distance >
                                                math.max(
                                                  64,
                                                  48 *
                                                      FootballGame.width /
                                                      width,
                                                ) ||
                                            !game.rearm()) {
                                          return;
                                        }
                                        _pointer = event.pointer;
                                        _start = _end = position(
                                          event.localPosition,
                                        );
                                        _path
                                          ..clear()
                                          ..add(_start);
                                        _downAt = event.timeStamp;
                                        game.point(game.ball);
                                      },
                                      onPointerMove: (event) {
                                        if (_pointer != event.pointer) return;
                                        _end = position(event.localPosition);
                                        _path.add(_end);
                                        game.point(
                                          game.ball + _end - _start,
                                          curve: FootballGame.curveOf(_path),
                                        );
                                      },
                                      onPointerCancel: (event) {
                                        if (_pointer == event.pointer) {
                                          _pointer = null;
                                          game.cancelAim();
                                        }
                                      },
                                      onPointerUp: (event) {
                                        if (_pointer != event.pointer) return;
                                        _pointer = null;
                                        if (_paused) {
                                          game.cancelAim();
                                          return;
                                        }
                                        _end = position(event.localPosition);
                                        if (game.shoot(
                                          _start,
                                          _end,
                                          (event.timeStamp - _downAt)
                                                  .inMicroseconds /
                                              1000000,
                                          curve: FootballGame.curveOf([
                                            ..._path,
                                            _end,
                                          ]),
                                        )) {
                                          GameAudio.instance.play(
                                            GameSfx.footballKick,
                                          );
                                          setState(() => _message = '');
                                        } else {
                                          setState(
                                            () => _message =
                                                'Desliza hacia arriba y suelta para tirar',
                                          );
                                        }
                                      },
                                      child: RepaintBoundary(
                                        child: CustomPaint(
                                          painter: FootballPainter(
                                            game: game,
                                            light: light,
                                            weather: widget.weather,
                                            breeze: breeze,
                                            clouds: clouds,
                                            keeper: keeper,
                                            outfit: widget.store.catCare.outfit(
                                              keeper,
                                            ),
                                            kickerOutfit: widget.store.catCare
                                                .outfit(kicker),
                                            reducedMotion:
                                                MediaQuery.disableAnimationsOf(
                                                  context,
                                                ),
                                          ),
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
                      SizedBox(
                        // Reserved up front so a longer message never moves the pitch.
                        height: math.max(
                          40,
                          MediaQuery.textScalerOf(context).scale(12) *
                                  1.4 *
                                  lines +
                              4,
                        ),
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              _paused ? 'En pausa' : _message,
                              maxLines: lines,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: game.result == FootballResult.goal
                                    ? const Color(0xff44865d)
                                    : const Color(0xff63776c),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ];
                    if (bounds.maxWidth > bounds.maxHeight &&
                        bounds.maxWidth >= 600) {
                      // On a wide window, the pitch and its score stay together.
                      return Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: math.max(
                              600,
                              bounds.maxHeight * .7 + 340,
                            ),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: bounds.maxWidth >= 900 ? 300 : 220,
                                child: SingleChildScrollView(
                                  child: Column(
                                    children: [
                                      panels[0],
                                      panels[1],
                                      panels[2],
                                      panels[4],
                                    ],
                                  ),
                                ),
                              ),
                              panels[3],
                            ],
                          ),
                        ),
                      );
                    }
                    if (lines == 3) {
                      // Large text: the pitch keeps a playable size and the details
                      // scroll below it, outside the area used for swiping.
                      return Column(
                        children: [
                          SizedBox(
                            height: bounds.maxHeight * .6,
                            child: Column(children: [panels[3]]),
                          ),
                          panels[4],
                          Expanded(
                            child: SingleChildScrollView(
                              child: Column(
                                children: [panels[1], panels[2], panels[0]],
                              ),
                            ),
                          ),
                        ],
                      );
                    }
                    return Column(children: panels);
                  },
                ),
              ),
              if (_manualPaused)
                Positioned.fill(
                  child: GamePauseSheet(
                    message: 'Tus monedas y tu récord ya están guardados.',
                    hint: 'Arrastra la pelota con el mouse · Esc: pausa',
                    actions: GamePauseActions(
                      onResume: _togglePause,
                      onRestart: _round == null
                          ? null
                          : () {
                              _togglePause();
                              _startRound();
                            },
                      restartLabel: 'Reiniciar tanda',
                      onExit: _exit,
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

class FootballPainter extends CustomPainter {
  FootballPainter({
    required this.game,
    required this.light,
    required this.weather,
    required this.breeze,
    required this.clouds,
    required this.keeper,
    required this.outfit,
    this.kickerOutfit = const CatOutfit(),
    this.reducedMotion = false,
  }) : super(repaint: Listenable.merge([game, weather, breeze, clouds]));
  final FootballGame game;
  final HouseLight light;
  final PatioWeather weather;
  final Animation<double> breeze;
  final Animation<double> clouds;
  final CatKind keeper;
  final CatOutfit outfit, kickerOutfit;
  final bool reducedMotion;
  @override
  void paint(Canvas c, Size size) {
    PatioBackdrop(
      light: light,
      conditions: weather.conditions,
      phase: breeze.value,
      cloudPhase: clouds.value,
      field: true,
    ).paint(c, size);
    c.save();
    c.scale(size.width / FootballGame.width, size.height / FootballGame.height);
    final goal = Path()
      ..moveTo(64, 140)
      ..lineTo(83, 70)
      ..lineTo(317, 70)
      ..lineTo(336, 140)
      ..close();
    c.drawPath(
      goal,
      Paint()
        ..color = light
            .tint(const Color(0xffcde3c5), const Color(0xff345f58))
            .withValues(alpha: .8),
    );
    c.save();
    c.clipPath(goal);
    final net = Paint()
      ..color = light
          .tint(const Color(0xff699c73), const Color(0xff75a18a))
          .withValues(alpha: .65)
      ..strokeWidth = 1;
    // The ball stretches the net where it went in, and it swings back.
    final hitNet =
        !reducedMotion &&
        game.result == FootballResult.goal &&
        game.resultAge < .9;
    final push = hitNet
        ? math.exp(-game.resultAge * 4) * math.cos(game.resultAge * 18) * 13
        : 0.0;
    final center = Offset(
      game.ball.dx.clamp(FootballGame.leftPost, FootballGame.rightPost),
      105,
    );
    Offset knot(double x, double y) {
      if (push == 0) return Offset(x, y);
      final gap = Offset(x, y) - center;
      return Offset(x, y) +
          Offset(gap.dx * .06, -1) *
              (push * math.exp(-gap.distanceSquared / 2600));
    }

    void thread(Offset Function(double t) at, int steps) {
      if (push == 0) {
        c.drawLine(at(0), at(1), net);
        return;
      }
      for (var i = 0; i < steps; i++) {
        c.drawLine(at(i / steps), at((i + 1) / steps), net);
      }
    }

    for (var x = 64.0; x < 338; x += 14) {
      thread((t) => knot(x, 65 + 80 * t), 6);
    }
    for (var y = 76.0; y < 144; y += 13) {
      thread((t) => knot(55 + 290 * t, y), 20);
    }
    c.restore();
    c.drawPath(
      goal,
      Paint()
        ..color = light.tint(const Color(0xfffcf8df), const Color(0xffd7dfdd))
        ..strokeWidth = 7
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
    if (game.target case final double x) {
      final beat = reducedMotion ? 0.0 : math.sin(breeze.value * math.pi * 16);
      final hit = game.hitTarget && game.result != null;
      for (final (radius, color) in [
        (FootballGame.targetReach, const Color(0xffb06f10)),
        (FootballGame.targetReach - 3, const Color(0xffffd451)),
        (13.0, const Color(0xfffff6cf)),
        (6.0, const Color(0xffe9535c)),
      ]) {
        c.drawCircle(
          // Where the ball ends up when it scores.
          Offset(x, FootballGame.goalY - 14),
          radius + beat + (hit ? 5 : 0),
          Paint()..color = color,
        );
      }
      if (hit && !reducedMotion && game.resultAge < .6) {
        final t = game.resultAge / .6;
        final spark = Paint()
          ..color = const Color(0xfffff3b0).withValues(alpha: 1 - t);
        for (var i = 0; i < 8; i++) {
          paintSpark(
            c,
            Offset(x, FootballGame.goalY - 14) +
                Offset.fromDirection(i * math.pi / 4, 20 + 34 * t),
            9 * (1 - t * .6),
            spark,
          );
        }
      }
    }
    if (isChristmasSeason) {
      // Christmas pine garland and twinkling lights draped across the goalpost crossbar.
      const garlandPts = 11;
      const festiveBulbs = [
        Color(0xffffe278),
        Color(0xffe9535c),
        Color(0xff77dcff),
        Color(0xff8fe69a),
      ];
      for (var i = 0; i < garlandPts; i++) {
        final bx = 88.0 + (224.0 * i / (garlandPts - 1));
        final by = 71.0 + math.sin(i * math.pi / 2).abs() * 3.0;
        final twinkle =
            0.55 + 0.45 * math.sin(breeze.value * math.pi * 6 + i * 1.1).abs();
        final color = festiveBulbs[i % festiveBulbs.length];
        c.drawCircle(
          Offset(bx, by),
          5.5,
          Paint()..color = color.withValues(alpha: .35 * twinkle),
        );
        c.drawCircle(
          Offset(bx, by),
          2.3,
          Paint()
            ..color = color.withValues(
              alpha: (.75 + .25 * twinkle).clamp(0, 1),
            ),
        );
      }
      for (final corner in [const Offset(83, 70), const Offset(317, 70)]) {
        c.drawCircle(corner, 6.2, Paint()..color = const Color(0xff236647));
        c.drawCircle(corner, 2.7, Paint()..color = const Color(0xffd63a42));
        c.drawCircle(
          corner + const Offset(2.2, 2.0),
          2.0,
          Paint()..color = const Color(0xfff7cf63),
        );
      }
    }
    c.drawOval(
      Rect.fromCenter(center: Offset(game.keeperX, 230), width: 72, height: 13),
      Paint()..color = const Color(0x24324135),
    );
    c.save();
    // A committed dive leans and hops; the hit box stays the same.
    final dive = reducedMotion || !game.flying || game.result != null
        ? 0.0
        : math.sin((game.age / .5).clamp(0.0, 1.0) * math.pi) * game.diveSide;
    c.translate(game.keeperX, FootballGame.keeperY + 24 - dive.abs() * 9);
    c.rotate(dive * .42);
    c.translate(-55, -100);
    final CatPainter painter = keeper == CatKind.maru
        ? MaruPainter(
            turn: game.glance * .4,
            phase: breeze.value,
            joy: game.result == FootballResult.save ? 1 : 0,
            outfit: outfit,
          )
        : LadyPainter(
            turn: game.glance * .4,
            phase: breeze.value,
            joy: game.result == FootballResult.save ? 1 : 0,
            outfit: outfit,
          );
    painter.paint(c, const Size(110, 110));
    _reach(c, dive * .42, dive.abs() * 9);
    c.restore();
    _kicker(c);
    // What he makes of the shot, for as long as it flies.
    final thought = !game.flying || game.result != null
        ? null
        : game.surprised
        ? '?!'
        : game.anticipated
        ? '!'
        : null;
    if (thought != null) {
      final at = Offset(game.keeperX + 34, 112);
      c.drawCircle(at, 15, Paint()..color = const Color(0xfffffbea));
      final label = textCache.get(
        'goal-thought$thought',
        () => TextSpan(
          text: thought,
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w900,
            color: game.surprised
                ? const Color(0xffb3492c)
                : const Color(0xff2d6b4a),
          ),
        ),
      );
      label.paint(c, at - Offset(label.width / 2, label.height / 2));
    }
    if (game.canRearm) {
      // The next ball is already there to be taken.
      c.drawCircle(
        FootballGame.origin,
        FootballGame.radius,
        Paint()..color = const Color(0x99ffffff),
      );
    }
    if (game.aim != null && (game.aim! - game.ball).distance > 5) {
      final delta = game.aim! - game.ball;
      final power = game.aimPower;
      final bent = game.aimCurve != 0;
      final strength = bent
          ? const Color(0xffff9d4d)
          : Color.lerp(
              const Color(0xffffd96f),
              const Color(0xff94efb1),
              power,
            )!;
      c.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(140, 551, 120, 9),
          const Radius.circular(5),
        ),
        Paint()..color = const Color(0x66324135),
      );
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(140, 551, 120 * power, 9),
          const Radius.circular(5),
        ),
        Paint()..color = strength,
      );
      final length = game.aimLength;
      final dir = delta / delta.distance;
      final p = Paint()
        ..color = strength.withValues(alpha: .9)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      final side = Offset(-dir.dy, dir.dx);
      // Parabola matching the launch angle of the curved shot.
      Offset along(double n) =>
          game.ball +
          dir * n +
          side * (math.tan(game.aimCurve) * n * (1 - n / length));
      if (bent) {
        final label = textCache.get(
          'goal-bend',
          () => const TextSpan(
            text: 'Con curva',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              shadows: [Shadow(blurRadius: 4, color: Color(0xff1d3527))],
            ),
          ),
        );
        label.paint(c, Offset(268, 555 - label.height / 2));
      }
      for (var n = 28.0; n < length; n += 17) {
        // The last dash stops where the ball does.
        c.drawLine(along(n), along(math.min(n + 7, length)), p);
      }
      final end = game.ball + dir * length;
      c.drawLine(end, end - dir * 12 + side * 8, p);
      c.drawLine(end, end - dir * 12 - side * 8, p);
    }
    if (!reducedMotion && game.curve != 0 && game.result == null) {
      // Short spin trail behind a curved shot.
      final speed = game.velocity.distance;
      if (speed > 1) {
        final back = -game.velocity / speed;
        final lateral = Offset(-back.dy, back.dx) * game.curve.sign;
        for (var i = 1; i <= 6; i++) {
          c.drawCircle(
            game.ball + back * (i * 11.0) + lateral * (i * i * .55),
            13 - i * 1.6,
            Paint()
              ..color = const Color(
                0xffffe08a,
              ).withValues(alpha: .42 * (1 - i / 7)),
          );
        }
      }
    }
    c.drawOval(
      Rect.fromCenter(
        center: game.ball + Offset(2, 19 * game.ballScale),
        width: (33 - game.ballLift * .5) * game.ballScale,
        height: (10 - game.ballLift * .16) * game.ballScale,
      ),
      Paint()..color = const Color(0x30304636),
    );
    c.save();
    c.translate(game.ball.dx, game.ball.dy - game.ballLift);
    c.scale(game.ballScale);
    c.rotate(game.rotation);
    const ballRect = Rect.fromLTWH(-18, -18, 36, 36);
    c.drawCircle(
      Offset.zero,
      18,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.4, -.5),
          colors: [Color(0xffffffff), Color(0xffccd8d5)],
        ).createShader(ballRect),
    );
    c.save();
    c.clipPath(Path()..addOval(ballRect));
    void patch(Offset center, double radius) {
      final path = Path();
      for (var i = 0; i < 5; i++) {
        final a = -math.pi / 2 + i * math.pi * 2 / 5;
        final p = center + Offset(math.cos(a), math.sin(a)) * radius;
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      path.close();
      c.drawPath(path, Paint()..color = const Color(0xff34443e));
    }

    patch(const Offset(-2, -1), 6.8);
    for (var i = 0; i < 5; i++) {
      final a = i * math.pi * 2 / 5;
      patch(Offset(math.cos(a), math.sin(a)) * 18, 6);
      c.drawLine(
        Offset(math.cos(a), math.sin(a)) * 6,
        Offset(math.cos(a), math.sin(a)) * 17,
        Paint()
          ..color = const Color(0xff6b7b74)
          ..strokeWidth = .8,
      );
    }
    c.restore();
    c.drawCircle(
      Offset.zero,
      18,
      Paint()
        ..color = const Color(0xffdae7da)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    c.restore();
    if (game.result == FootballResult.goal) {
      final p = Paint();
      for (var i = 0; i < 16; i++) {
        final angle = i * math.pi * 2 / 16;
        final distance = 28 + ((game.age * 100 + i * 17) % 70);
        final at =
            const Offset(200, 115) +
            Offset(math.cos(angle), math.sin(angle)) * distance;
        p.color = [
          const Color(0xffffdf87),
          const Color(0xfff2a9b5),
          const Color(0xffb4e5cd),
        ][i % 3];
        c.drawCircle(at, 3, p);
      }
    }
    if (game.result == FootballResult.goal && !reducedMotion) {
      paintConfetti(
        c,
        const Rect.fromLTWH(
          0,
          0,
          FootballGame.width,
          FootballGame.height * .75,
        ),
        game.resultAge / 1.25,
        seed: game.goals,
      );
    }
    final settle = ((game.resultAge - .09) / .63).clamp(0.0, 1.0);
    if (!reducedMotion &&
        settle > 0 &&
        settle < 1 &&
        (game.result == FootballResult.goal ||
            game.result == FootballResult.save)) {
      final scored = game.result == FootballResult.goal;
      final at = scored
          ? Offset(
              game.ball.dx.clamp(FootballGame.leftPost, FootballGame.rightPost),
              FootballGame.goalY,
            )
          : Offset(game.keeperX, FootballGame.keeperY);
      final tint = scored && game.goals.isOdd
          ? const Color(0xffffd890)
          : const Color(0xffb4f2de);
      final ink = Paint()
        ..color = tint.withValues(alpha: math.sin(settle * math.pi) * .72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      final radius = 15 + settle * 40;
      c.drawArc(
        Rect.fromCircle(center: at, radius: radius),
        scored ? math.pi * 1.08 : math.pi * .13,
        math.pi * .78,
        false,
        ink,
      );
      c.drawArc(
        Rect.fromCircle(center: at, radius: radius * .72),
        scored ? math.pi * 1.18 : math.pi * .23,
        math.pi * .58,
        false,
        ink,
      );
    }
    c.restore();
  }

  /// Both paws go for the ball while it can still be stopped. The canvas is
  /// already in the 110 × 110 box of the keeper, leaning with him.
  void _reach(Canvas c, double lean, double hop) {
    if (!game.flying || game.result != null || game.age < .08) return;
    final gap = game.ball.dy - FootballGame.keeperFeet;
    final near = (1 - gap / 170).clamp(0.0, 1.0);
    if (near <= 0) return;
    final from =
        game.ball -
        Offset(0, game.ballLift) -
        Offset(game.keeperX, FootballGame.keeperY + 24 - hop);
    final ball =
        Offset(
          from.dx * math.cos(-lean) - from.dy * math.sin(-lean),
          from.dx * math.sin(-lean) + from.dy * math.cos(-lean),
        ) +
        const Offset(55, 100);
    for (final side in [-1.0, 1.0]) {
      final shoulder = Offset(55 + side * 15, 70);
      final way = ball + Offset(side * 9, 0) - shoulder;
      final length = math.min(way.distance, 20 + 30 * near);
      if (way.distance < 1) continue;
      paintCatForeleg(
        c,
        cat: keeper,
        shoulder: shoulder,
        paw: shoulder + way / way.distance * length,
        size: 88,
        pads: true,
      );
    }
  }

  /// The other cat of the couple takes the shot, seen from behind.
  void _kicker(Canvas c) {
    final cat = keeper == CatKind.maru ? CatKind.lady : CatKind.maru;
    // It steps back as the shot gathers strength, reaches the ball with the
    // kick and goes back to its place.
    final aiming = reducedMotion || game.aim == null ? 0.0 : game.aimPower;
    final run = reducedMotion || !game.flying || game.age > .6
        ? -aiming * .5
        : game.age < .06
        ? game.age / .06
        : 1 - Curves.easeInOut.transform((game.age - .06) / .54);
    final scored = game.result == FootballResult.goal;
    final missed = game.result != null && !scored;
    // Head down for a moment when it does not go in.
    final slump = missed && !reducedMotion
        ? math.sin((game.resultAge / 1.25).clamp(0.0, 1.0) * math.pi)
        : 0.0;
    final hop = scored && !reducedMotion
        ? math.sin(game.resultAge * math.pi * 3).abs() *
              14 *
              (1 - (game.resultAge / 1.25).clamp(0.0, 1.0))
        : 0.0;
    // At full run its paw is on the ball.
    final feet = Offset(88 + run * 78, 556 - run * 14 - hop);
    c.drawOval(
      Rect.fromCenter(center: feet.translate(0, hop), width: 66, height: 12),
      Paint()..color = const Color(0x2e304636),
    );
    c.save();
    c.translate(feet.dx, feet.dy);
    if (slump > 0) {
      c.rotate(math.sin(game.resultAge * 14) * .05 * slump);
      c.scale(1 + slump * .05, 1 - slump * .1);
    }
    c.translate(-50, -94);
    WalkingCatPainter(
      cat: cat,
      outfit: kickerOutfit,
      phase: breeze.value,
      // After the shot it turns round to share the result.
      turn: game.result == null ? .86 : 0,
      step: run > 0
          ? math.sin(game.age * 26)
          : math.sin(aiming * math.pi * 3) * .5,
      joy: scored && !reducedMotion ? 1 : 0,
    ).paint(c, const Size(100, 100));
    c.restore();
  }

  @override
  bool shouldRepaint(covariant FootballPainter old) =>
      old.game != game ||
      old.weather != weather ||
      old.light != light ||
      old.keeper != keeper ||
      old.outfit != outfit ||
      old.kickerOutfit != kickerOutfit ||
      old.reducedMotion != reducedMotion;
}
