import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../game_audio.dart';
import '../game_pause_sheet.dart';
import '../house_day_cycle.dart';
import '../patio_weather.dart';
import '../pc_controls.dart';
import '../store.dart';
import 'mz_catalog.dart';
import 'mz_levels.dart';
import 'mz_painter.dart';
import 'mz_progress.dart';
import 'mz_simulation.dart';
import 'mz_widgets.dart';
import 'mz_scenery.dart';
import 'mz_visual_feedback.dart';
import 'mz_combat_audio.dart';
import 'mz_threat_feedback.dart';
import 'mz_result.dart';
import 'mz_card_reveal.dart';
import 'mz_almanac.dart';
import 'mz_world_transition.dart';
import 'mz_field_guide.dart';

/// Coins for the worlds finished and not yet paid. Each one pays only once.
Future<void> mzRewardWorlds(GameStore store, MzProgress progress) async {
  for (final w in progress.pendingWorlds.toList()) {
    await store.rewardGameCoins('mz:world:$w:first-clear', mzWorldCoins(w));
    await store.save();
    if (store.saveError != null) throw StateError(store.saveError!);
    await progress.acknowledgeWorld(w);
  }
}

int mzWorldCoins(int world) =>
    world == MzWorld.cemetery.index ? 200 : 150 + world * 50;

class MzGameScreen extends StatefulWidget {
  const MzGameScreen({
    super.key,
    required this.sim,
    required this.progress,
    this.store,
    this.weather,
  });
  final MzSimulation sim;
  final MzProgress progress;
  final GameStore? store;
  final PatioWeather? weather;
  @override
  State<MzGameScreen> createState() => _MzGameScreenState();
}

class _MzGameScreenState extends State<MzGameScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late MzSimulation sim;
  late final Ticker ticker;
  final focus = FocusNode();
  final stageKey = GlobalKey(),
      boardKey = GlobalKey(),
      counterKey = GlobalKey(),
      powersKey = GlobalKey();
  final flights = <_MzFlight>[];
  final scenery = MzSceneryCache();
  final visuals = MzVisualFeedback();
  final combatAudio = MzCombatAudio();
  final threats = MzThreatFeedback(allWorlds: true);
  MzCat? dragging;
  double speed = 1;
  Duration? last;
  MzCat? selected;
  MzPower? power;
  String tool = '';
  bool expandedPowers = false;
  (int, int) cursor = (2, 0);

  /// The cursor of the arrows shows once someone uses them.
  bool _arrows = false;
  (int, int)? preview;
  bool _inspectCell = false;
  int? cartRow;

  /// The cart was picked up straight from the board, without its tool.
  bool _quickCart = false;
  bool saving = false, completed = false, leaving = false;
  String? saveError;
  MzResultReceipt? receipt;
  bool revealsHandled = false;
  bool transitionShown = false, transitioning = false;
  double nextSave = 10;
  bool get wide =>
      MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

  String get guidance {
    final target = preview ?? (_inspectCell ? cursor : null);
    final cat = dragging ?? selected;
    if (target != null && cat != null) {
      final reason = sim.placementProblem(cat, target.$1, target.$2);
      final where = 'Fila ${target.$1 + 1} · casilla ${target.$2 + 1}';
      if (reason != null) return '$where. $reason';
      if (dragging != null) return '$where. Suelta para colocar.';
    }
    if (sim.noticeUntil > sim.time &&
        sim.notice != 'Selecciona un gato y toca una casilla.') {
      return sim.notice.replaceAll('Dr. Cat-trófico', MzEnemy.boss.label);
    }
    if (dragging != null) return 'Suelta el gato en la casilla iluminada.';
    if (tool == 'shovel') {
      return 'Pala: toca un gato. Desactiva la pala para recoger hierba.';
    }
    if (tool == 'tuna') {
      return 'Atún: toca un gato. Desactiva el atún para recoger hierba.';
    }
    if (tool == 'human') return '${power!.label}: ${power!.hint}';
    if (selected != null) {
      return '${mzCats[selected]!.name}: toca una casilla libre.';
    }
    return 'Arrastra un gato o toca carta y casilla. +${sim.kills * MzProgress.coinsPerKill} monedas por derrotas.';
  }

  @override
  void initState() {
    super.initState();
    sim = widget.sim;
    _reportedKills = sim.kills;
    _selectMusic();
    visuals.observe(sim);
    threats.observe(sim);
    ticker = createTicker(_frame)..start();
    WidgetsBinding.instance.addObserver(this);
  }

  /// The game's own setting or the one of the phone.
  bool get _still =>
      widget.progress.reducedMotion || MediaQuery.disableAnimationsOf(context);

  final _boardFrame = ValueNotifier(0);
  Duration _lastPanels = Duration.zero;

  void _selectMusic() {
    GameAudio.instance.enter(
      sim.level.world == MzWorld.patio
          ? 'marus-zombies-patio'
          : 'marus-zombies',
    );
  }

  void _frame(Duration elapsed) {
    final previous = last;
    last = elapsed;
    if (previous == null || saving || sim.paused || sim.ended) return;
    final dt = (elapsed - previous).inMicroseconds / 1000000;
    if (dt > .25) {
      _pause();
      return;
    }
    final lives = sim.roombas.where((v) => v).length;
    final previousKills = sim.kills;
    final beforeEffects = sim.effects.toSet();
    final before = sim.time;
    combatAudio.capture(sim);
    sim.advance(math.min(dt, 5 * MzSimulation.step) * speed);
    // The garden thinks 60 times a second. A 120 Hz screen has frames in
    // between where nothing happened: looking again would drop the flashes.
    if (sim.time == before && !sim.ended && flights.isEmpty) return;
    final audioEvents = combatAudio.events(sim);
    visuals.observe(sim);
    final warnings = threats.observe(sim);
    GameAudio.instance.updateCombatLaser(combatAudio.laserActive);
    GameAudio.instance.playCombat([
      ...audioEvents,
      if (warnings.contains(MzThreatKind.boss)) GameSfx.marusLaserStart,
    ]);
    if (!_still && warnings.isNotEmpty) {
      HapticFeedback.lightImpact();
    }
    if (sim.effects.any(
      (f) => f.type == 'boom' && !beforeEffects.contains(f),
    )) {
      HapticFeedback.lightImpact();
    }
    final flying = flights.isNotEmpty;
    for (final flight in flights) {
      flight.age += dt;
    }
    flights.removeWhere((f) => f.age >= .6);
    if (sim.roombas.where((v) => v).length < lives) {
      GameAudio.instance.play(GameSfx.rocket);
    }
    if (sim.ended) {
      unawaited(_finish());
    } else if (sim.time >= nextSave) {
      nextSave = sim.time + 10;
      unawaited(_autosave());
    }
    if (!mounted) return;
    _boardFrame.value++;
    // The garden paints on every frame; the panels around it do not need to.
    if (sim.ended ||
        flying ||
        sim.kills != previousKills ||
        audioEvents.isNotEmpty ||
        warnings.isNotEmpty ||
        elapsed - _lastPanels >= const Duration(milliseconds: 100)) {
      _lastPanels = elapsed;
      setState(() {});
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _pause();
    last = null;
  }

  @override
  void dispose() {
    GameAudio.instance.stopCombat();
    ticker.dispose();
    _boardFrame.dispose();
    scenery.dispose();
    focus.dispose();
    WidgetsBinding.instance.removeObserver(this);
    GameAudio.instance.pauseGame(false);
    GameAudio.instance.enter('marus-zombies');
    super.dispose();
  }

  /// Defeats of this run already told to the wallet.
  int _reportedKills = 0;
  Future<void> _transferCoins() async {
    // The fight goes on while this travels: count now, not on the way back.
    final fresh = sim.kills - _reportedKills;
    _reportedKills += fresh;
    try {
      await widget.store?.rewardMarusCoins(
        widget.progress.coinsEarned,
        defeats: fresh,
      );
    } catch (_) {
      _reportedKills -= fresh;
      rethrow;
    }
  }

  /// Every ten seconds, without stopping the fight: the progress copies the
  /// garden at once and writes one save after another by itself.
  Future<void> _autosave() async {
    try {
      await widget.progress.checkpoint(sim);
      await _transferCoins();
    } catch (e) {
      if (!mounted || completed || sim.ended) return;
      saveError = '$e';
      _pause();
    }
  }

  Future<bool> _save({int spent = 0}) async {
    if (saving) return false;
    setState(() => saving = true);
    try {
      await widget.progress.checkpoint(sim, spent: spent);
      try {
        await _transferCoins();
      } catch (e) {
        // Combat and its debit are already committed. Do not roll them back
        // merely because the separate wallet transfer needs to be retried.
        sim.paused = true;
        saveError = 'Monedas pendientes de abonar: $e';
        return true;
      }
      saveError = null;
      return true;
    } catch (e) {
      sim.paused = true;
      saveError = '$e';
      return false;
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _finish() async {
    if (completed || saving) return;
    setState(() => saving = true);
    try {
      receipt ??= MzResultReceipt(widget.progress, sim);
      await widget.progress.complete(sim);
      await _transferCoins();
      // Here and not on the map: "Siguiente nivel" never goes back to it.
      if (widget.store case final store?) {
        receipt!.worldCoins = widget.progress.pendingWorlds.fold(
          receipt!.worldCoins,
          (sum, w) => sum + mzWorldCoins(w),
        );
        await mzRewardWorlds(store, widget.progress);
      }
      receipt!.resolve(widget.progress, sim);
      receipt!.coins =
          sim.kills * MzProgress.coinsPerKill +
          (sim.won
              ? (receipt!.starsBefore == 0 && sim.level.mode == MzMode.campaign
                    ? MzProgress.firstVictoryCoins
                    : MzProgress.replayVictoryCoins)
              : 0);
      completed = true;
      saveError = null;
      if (!sim.won || receipt!.newCards.isEmpty) {
        GameAudio.instance.play(sim.won ? GameSfx.reveal : GameSfx.paper);
      }
    } catch (e) {
      saveError = '$e';
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  void _pause() {
    if (!mounted || leaving || sim.ended) return;
    setState(() => sim.paused = true);
    GameAudio.instance.pauseGame(true);
    if (!saving) unawaited(_save());
  }

  void _resume() {
    if (saving) return;
    setState(() => sim.paused = false);
    last = null;
    GameAudio.instance.pauseGame(false);
  }

  /// With [changeTeam] the map opens the preparation of the same mission.
  Future<void> _leave([bool changeTeam = false]) async {
    if (saving || leaving || transitioning) return;
    if (sim.ended) {
      if (!completed) {
        await _finish();
        if (!completed) return;
      }
    } else {
      sim.paused = true;
      if (!await _save()) return;
    }
    if (!mounted) return;
    await _worldTransition();
    if (!mounted) return;
    setState(() => leaving = true);
    Navigator.pop(context, changeTeam);
  }

  /// The same as leaving for the map and opening the level again.
  Future<void> _askRestart() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('¿Reiniciar este nivel?'),
        content: const Text(
          'Pierdes el avance de esta partida y las galletitas que gastaste en ella no vuelven.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Seguir jugando'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Reiniciar'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    // Pay what this run earned and close it, as leaving for the map does.
    if (!await _save() || !mounted) return;
    try {
      await widget.progress.abandon();
    } catch (e) {
      if (mounted) setState(() => saveError = '$e');
      return;
    }
    if (!mounted) return;
    await _restart(midway: true);
    if (mounted && !sim.paused) GameAudio.instance.pauseGame(false);
  }

  Future<void> _restart({bool next = false, bool midway = false}) async {
    if (saving || transitioning || !(completed || midway)) return;
    if (next) await _worldTransition();
    if (!mounted) return;
    final level = next ? mzNextLevel(sim.level)! : sim.level;
    final cards = level.choices(widget.progress.highest);
    final deck = sim.deck.where(cards.contains).toList();
    // A full team stays as it was chosen; the new card is announced instead.
    MzCat? left;
    if (next) {
      final newest = receipt?.newCards.lastOrNull;
      if (newest != null && !deck.contains(newest)) {
        deck.length < 6 ? deck.add(newest) : left = newest;
      }
    }
    setState(() {
      sim = MzSimulation(level, deck: deck)
        ..autoCollect = widget.progress.autoCollect;
      if (left != null) {
        sim.say(
          'Tu equipo está completo: suma a ${mzCats[left]!.name} desde el mapa.',
          10,
        );
      }
      _selectMusic();
      completed = false;
      _reportedKills = 0;
      GameAudio.instance.stopCombat();
      combatAudio.reset();
      receipt = null;
      revealsHandled = false;
      transitionShown = false;
      selected = null;
      power = null;
      tool = '';
      preview = null;
      cartRow = null;
      nextSave = 10;
      visuals.reset();
      visuals.observe(sim);
      threats.reset();
      threats.observe(sim);
    });
    last = null;
    await _save();
  }

  Future<void> Function()? _keep(String text) => switch (widget.store) {
    final store? => () => store.keepMoment(text),
    _ => null,
  };

  Future<void> _worldTransition() async {
    if (transitionShown ||
        !completed ||
        !sim.won ||
        sim.level.mode != MzMode.campaign ||
        !sim.level.finale ||
        receipt?.starsBefore != 0) {
      return;
    }
    transitionShown = true;
    transitioning = true;
    try {
      await showDialog<void>(
        context: context,
        builder: (context) => MzWorldTransition(
          from: sim.level.world,
          to: mzNextLevel(sim.level)?.world,
          reducedMotion: widget.progress.reducedMotion,
          onContinue: () => Navigator.pop(context),
          onKeep: _keep(
            '🧟 Salvamos ${sim.level.world.title}: mundo completo.',
          ),
        ),
      );
    } finally {
      transitioning = false;
    }
  }

  void _choose(MzCat cat) {
    if (saving || sim.paused || sim.ended) return;
    setState(() {
      selected = cat;
      _inspectCell = false;
      tool = '';
      power = null;
      preview = null;
      cartRow = null;
    });
    focus.requestFocus();
  }

  void _chooseTool(String value, [MzPower? p]) {
    if (saving || sim.paused || sim.ended) return;
    setState(() {
      _quickCart = false;
      // Its place on the garden comes next: uncover it.
      if (value == 'human') expandedPowers = false;
      tool = tool == value && power == p ? '' : value;
      power = p;
      selected = null;
      preview = null;
      cartRow = null;
    });
    focus.requestFocus();
  }

  Future<void> _paid(bool Function() action, int price) async {
    if (saving ||
        widget.progress.cookies < price ||
        sim.level.mode == MzMode.challenge) {
      sim.say('No tienes suficientes galletitas.');
      setState(() {});
      return;
    }
    final before = sim.toJson();
    if (!action()) {
      setState(() {});
      return;
    }
    if (!await _save(spent: price)) {
      sim = MzSimulation.fromJson(before)..paused = true;
      visuals.reset();
      visuals.observe(sim);
      if (mounted) setState(() {});
    } else {
      GameAudio.instance.play(GameSfx.reveal);
      setState(() {
        tool = '';
        power = null;
      });
    }
  }

  void _cell(int row, int col, {bool confirm = false}) {
    if (saving || sim.paused || sim.ended) return;
    cursor = (row, col);
    if (tool == 'human' && power != null) {
      final p = power!;
      final free = sim.freePowers[p.index] > 0;
      unawaited(
        _paid(
          () => free
              ? sim.useDroppedPower(p, row, col + .5)
              : sim.human(p, row, col + .5),
          free ? 0 : p.cost,
        ),
      );
      return;
    }
    // The rule of this world: touch a cart, then where it goes.
    if (tool.isEmpty && selected == null && sim.carts.contains(row * 9 + col)) {
      sim.say('Toca otra casilla de la vía.');
      setState(() {
        tool = 'cart';
        cartRow = row;
        _quickCart = true;
      });
      return;
    }
    if (tool == 'cart') {
      if (cartRow == null) {
        if (sim.carts.contains(row * 9 + col)) {
          setState(() => cartRow = row);
          sim.say('Toca otra casilla de la vía.');
        }
      } else {
        sim.moveCart(cartRow!, row);
        setState(() {
          cartRow = null;
          if (_quickCart) tool = '';
          _quickCart = false;
        });
      }
      return;
    }
    final narrow = MediaQuery.sizeOf(context).width < 600;
    if (tool.isEmpty && selected == null) return;
    if (tool == 'tuna' &&
        (sim.at(row, col) == null || sim.at(row, col)!.kind == MzCat.bomb)) {
      sim.say(
        sim.at(row, col) == null
            ? 'Toca un gato para darle atún.'
            : 'Gatitos bomba explota solo; no necesita atún.',
      );
      setState(() => preview = null);
      return;
    }
    if (selected case final cat?
        when sim.placementProblem(cat, row, col) != null) {
      setState(() {
        _inspectCell = true;
        preview = null;
      });
      return;
    }
    _inspectCell = false;
    if (tool == 'shovel' && sim.at(row, col) == null) {
      sim.say('Elige un gato para retirarlo con la pala.');
      setState(() => preview = null);
      return;
    }
    if (narrow && !confirm) {
      setState(() => preview = (row, col));
      return;
    }
    var success = false;
    var specificTunaSound = false;
    if (tool == 'shovel') {
      success = sim.remove(row, col);
    } else if (tool == 'tuna') {
      combatAudio.capture(sim);
      visuals.capturePower(sim);
      success = sim.feed(row, col);
      final cues = combatAudio.events(sim);
      specificTunaSound = cues.isNotEmpty;
      GameAudio.instance.playCombat(cues);
      visuals.observe(sim);
    } else if (selected != null) {
      success = sim.place(selected!, row, col);
    }
    if (success) {
      HapticFeedback.lightImpact();
      if (tool != 'tuna') {
        GameAudio.instance.play(GameSfx.place);
      } else if (!specificTunaSound) {
        GameAudio.instance.play(GameSfx.reveal);
      }
    }
    setState(() {
      preview = null;
      // One use each: the next touch must not remove or feed another cat.
      if (success && (tool == 'shovel' || tool == 'tuna')) tool = '';
    });
  }

  void _tap(Offset position, Size size) {
    if (saving || sim.paused || sim.ended) return;
    final g = MzBoardGeometry(size);
    // An explicitly selected tool targets the board. Enlarged pickup targets
    // must not silently intercept a tuna, shovel or cart action.
    final p = tool.isEmpty ? mzPickupAt(sim, size, position) : null;
    if (p != null) {
      final center = g.point(p.row, p.x).translate(0, -g.ch * .14);
      if (sim.collect(p.id)) {
        if (!p.tuna && p.power == null) {
          GameAudio.instance.playCombat([GameSfx.marusHarvest]);
        } else {
          GameAudio.instance.play(GameSfx.coin);
        }
        if (!p.tuna && !_still) _fly(center, power: p.power != null);
      }
      setState(() {});
      return;
    }
    final cell = g.cell(position);
    if (cell != null) _cell(cell.$1, cell.$2);
    focus.requestFocus();
  }

  void _fly(Offset local, {bool power = false}) {
    final board = boardKey.currentContext?.findRenderObject() as RenderBox?;
    final stage = stageKey.currentContext?.findRenderObject() as RenderBox?;
    final counter =
        (power ? powersKey : counterKey).currentContext?.findRenderObject()
            as RenderBox?;
    if (board == null || stage == null || counter == null) return;
    flights.add(
      _MzFlight(
        stage.globalToLocal(board.localToGlobal(local)),
        stage.globalToLocal(
          counter.localToGlobal(counter.size.center(Offset.zero)),
        ),
        power: power,
      ),
    );
  }

  /// A finger covers what it touches: the cat floats above it and lands where
  /// it is seen. A pointer hides nothing.
  static final _lift = Offset(0, hasKeyboard ? 0 : -40);

  void _dragMove(Offset global) {
    final box = boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final cell = MzBoardGeometry(
      box.size,
    ).cell(box.globalToLocal(global + _lift));
    if (cell != preview) setState(() => preview = cell);
  }

  void _drop(MzCat cat, Offset global) {
    final box = boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || saving || sim.paused || sim.ended) return;
    final cell = MzBoardGeometry(
      box.size,
    ).cell(box.globalToLocal(global + _lift));
    if (cell != null) cursor = cell;
    _inspectCell =
        cell != null && sim.placementProblem(cat, cell.$1, cell.$2) != null;
    if (cell != null && sim.place(cat, cell.$1, cell.$2)) {
      HapticFeedback.lightImpact();
      GameAudio.instance.play(GameSfx.place);
      selected = null;
    }
    setState(() {
      preview = null;
      dragging = null;
    });
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      if (sim.paused) {
        _resume();
      } else if (selected != null || tool.isNotEmpty || preview != null) {
        setState(() {
          selected = null;
          tool = '';
          preview = null;
          power = null;
        });
      } else {
        _pause();
      }
      return KeyEventResult.handled;
    }
    if (saving || sim.paused || sim.ended) return KeyEventResult.ignored;
    final number = [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.digit5,
      LogicalKeyboardKey.digit6,
    ].indexOf(key);
    if (number >= 0 && number < sim.deck.length) {
      _choose(sim.deck[number]);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter) {
      _cell(cursor.$1, cursor.$2, confirm: true);
      return KeyEventResult.handled;
    }
    if ([
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowDown,
    ].contains(key)) {
      preview = null;
      _inspectCell = true;
      setState(() {
        _arrows = true;
        cursor = (
          (cursor.$1 +
                  (key == LogicalKeyboardKey.arrowDown
                      ? 1
                      : key == LogicalKeyboardKey.arrowUp
                      ? -1
                      : 0))
              .clamp(0, 4),
          (cursor.$2 +
                  (key == LogicalKeyboardKey.arrowRight
                      ? 1
                      : key == LogicalKeyboardKey.arrowLeft
                      ? -1
                      : 0))
              .clamp(0, 8),
        );
      });
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    // Nothing moves on a paused garden: let the screen rest.
    ticker.muted = sim.paused || sim.ended;
    // The clock goes on while muted; without this, resuming looks like a hang.
    if (ticker.muted) last = null;
    return _screen(context);
  }

  Widget _screen(BuildContext context) => PopScope(
    canPop: leaving,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) _pause();
    },
    child: Scaffold(
      backgroundColor: const Color(0xff273f32),
      body: SafeArea(
        // Wide margins protect the thumbs in landscape; upright they would
        // leave a small phone without a garden.
        minimum: EdgeInsets.symmetric(
          horizontal: MediaQuery.sizeOf(context).width < 600 ? 10 : 44,
          vertical: 8,
        ),
        child: Focus(
          focusNode: focus,
          autofocus: true,
          onKeyEvent: _key,
          child: Stack(
            key: stageKey,
            children: [
              Row(
                children: [
                  if (wide) SizedBox(width: 76, child: _cards()),
                  Expanded(
                    child: Column(
                      children: [
                        if (wide)
                          SizedBox(
                            height: 54,
                            child: Row(
                              children: [
                                _compactResourceCounter(),
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        _invasion(),
                                        Flexible(
                                          child: Semantics(
                                            liveRegion:
                                                _inspectCell &&
                                                selected != null &&
                                                dragging == null,
                                            child: Text(
                                              guidance,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontFamily: 'Nunito',
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xffe4efce),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                _systemButtons(),
                              ],
                            ),
                          )
                        else ...[
                          Row(
                            children: [
                              Expanded(child: _resourceCounter()),
                              _systemButtons(),
                            ],
                          ),
                          SizedBox(height: 96, child: _cards()),
                        ],
                        if (!wide) _invasion(),
                        Expanded(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final size = Size(
                                    constraints.maxWidth,
                                    constraints.maxHeight,
                                  );
                                  return DragTarget<MzCat>(
                                    onWillAcceptWithDetails: (_) =>
                                        !saving && !sim.paused && !sim.ended,
                                    onMove: (details) =>
                                        _dragMove(details.offset),
                                    onLeave: (_) =>
                                        setState(() => preview = null),
                                    onAcceptWithDetails: (details) =>
                                        _drop(details.data, details.offset),
                                    builder: (context, candidates, rejected) =>
                                        GestureDetector(
                                          key: const ValueKey('mz-board'),
                                          onTapUp: (details) =>
                                              _tap(details.localPosition, size),
                                          onSecondaryTap: () => setState(() {
                                            selected = null;
                                            tool = '';
                                            preview = null;
                                            power = null;
                                          }),
                                          child: RepaintBoundary(
                                            key: boardKey,
                                            child: Semantics(
                                              label:
                                                  'Jardín de cinco filas y nueve columnas. Arrastra un gato hasta una casilla.',
                                              child: CustomPaint(
                                                size: size,
                                                painter: MzBoardPainter(
                                                  sim,
                                                  scenery: scenery,
                                                  visuals: visuals,
                                                  threats: threats,
                                                  selected:
                                                      dragging ?? selected,
                                                  focusCell:
                                                      preview ??
                                                      (_arrows ? cursor : null),
                                                  light: mzPatioLight(
                                                    sim.level.world,
                                                    HouseLight.at(
                                                      DateTime.now(),
                                                    ),
                                                    widget
                                                        .weather
                                                        ?.conditions
                                                        ?.sky,
                                                  ),
                                                  reducedMotion: _still,
                                                  repaint: _boardFrame,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                  );
                                },
                              ),
                              if (preview != null &&
                                  dragging == null &&
                                  !sim.paused &&
                                  !sim.ended)
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  top: preview!.$1 > 2 ? 4 : null,
                                  bottom: preview!.$1 > 2 ? null : 4,
                                  child: Center(child: _confirm()),
                                ),
                              if (expandedPowers &&
                                  sim.level.mode != MzMode.challenge &&
                                  !sim.paused &&
                                  !sim.ended)
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  top: 4,
                                  bottom: 4,
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: _powers(),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (!wide)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Semantics(
                              liveRegion:
                                  _inspectCell &&
                                  selected != null &&
                                  dragging == null,
                              child: Text(
                                guidance,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xffd6e8bd),
                                ),
                              ),
                            ),
                          ),
                        if (!wide)
                          SizedBox(height: _toolHeight, child: _tools()),
                      ],
                    ),
                  ),
                  if (wide) SizedBox(width: 78, child: _tools()),
                ],
              ),
              for (final flight in flights)
                Positioned(
                  left: flight.position.dx - 12,
                  top: flight.position.dy - 12,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: (1 - flight.age / .6).clamp(0, 1),
                      child: MzToolIcon(
                        flight.power ? Icons.auto_awesome : Icons.grass,
                      ),
                    ),
                  ),
                ),
              if (sim.paused || sim.ended) Positioned.fill(child: _overlay()),
            ],
          ),
        ),
      ),
    ),
  );

  /// Where the invasion stands: garden, wave and flags.
  Widget _invasion() {
    final survival = sim.level.mode == MzMode.survival;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              survival
                  ? 'Supervivencia · oleada ${sim.wave}'
                  : '${sim.level.title} · ${sim.currentWave > sim.level.waveCount ? 'jefe final' : 'oleada ${sim.currentWave}/${sim.level.waveCount}'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 12,
                color: Color(0xfff9e4b3),
              ),
            ),
          ),
          if (!survival) ...[
            const SizedBox(width: 6),
            MzStarGoals(
              roombas: sim.roombasStar,
              objective: sim.objectiveOpen,
              goal: sim.level.objective,
            ),
          ],
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: MzWaveBar(
              progress: sim.progress,
              flags: survival ? const [] : sim.flags,
            ),
          ),
        ],
      ),
    );
  }

  /// Over the garden, away from the chosen tile: the board used to jump when
  /// this opened below it.
  Widget _confirm() => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xe6273f32),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        children: [
          Text(
            'Fila ${preview!.$1 + 1} · casilla ${preview!.$2 + 1}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: Color(0xfffff6df),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xffffe39c),
              minimumSize: const Size(48, 48),
            ),
            onPressed: () => setState(() => preview = null),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xffffcd6a),
              foregroundColor: const Color(0xff302e22),
              minimumSize: const Size(48, 48),
            ),
            onPressed: () => _cell(preview!.$1, preview!.$2, confirm: true),
            child: Text(
              tool == 'shovel'
                  ? 'Retirar'
                  : tool == 'tuna'
                  ? 'Potenciar'
                  : 'Colocar',
            ),
          ),
        ],
      ),
    ),
  );

  Widget _tools() => ListView(
    scrollDirection: wide ? Axis.vertical : Axis.horizontal,
    reverse: !wide,
    padding: EdgeInsets.zero,
    children: [
      _tool(
        'Atún ${sim.tuna}/3',
        Icons.set_meal_outlined,
        tool == 'tuna',
        sim.tuna > 0 || tool == 'tuna' ? () => _chooseTool('tuna') : null,
      ),
      _tool(
        'Pala',
        Icons.yard_outlined,
        tool == 'shovel',
        () => _chooseTool('shovel'),
      ),
      if (sim.level.world == MzWorld.west)
        _tool(
          'Carrito',
          Icons.shopping_cart_outlined,
          tool == 'cart',
          () => _chooseTool('cart'),
        ),

      if (sim.level.mode != MzMode.challenge)
        KeyedSubtree(
          key: powersKey,
          child: _tool(
            'Poderes',
            Icons.auto_awesome,
            expandedPowers || tool == 'human',
            () => setState(() => expandedPowers = !expandedPowers),
          ),
        ),
      if (widget.progress.lion && sim.level.mode != MzMode.challenge)
        _tool(
          'Gran León',
          Icons.auto_awesome,
          false,
          !sim.lionUsed
              ? () {
                  sim.summonLion();
                  HapticFeedback.lightImpact();
                  setState(() {});
                }
              : null,
        ),
    ],
  );

  /// All the powers at once: in the row of tools half of them stayed hidden.
  Widget _powers() => Container(
    key: const ValueKey('mz-powers'),
    margin: const EdgeInsets.symmetric(horizontal: 4),
    padding: const EdgeInsets.fromLTRB(2, 6, 8, 2),
    decoration: BoxDecoration(
      color: const Color(0xf0273f32),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xff8a6a34), width: 2),
    ),
    child: SingleChildScrollView(
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(height: _toolHeight - 2, child: _cookies()),
          for (final p in MzPower.values)
            SizedBox(
              height: _toolHeight - 2,
              child: _tool(
                sim.time < sim.powerReady[p.index]
                    ? '${p.label} · ${(sim.powerReady[p.index] - sim.time).ceil()} s'
                    : sim.freePowers[p.index] > 0
                    ? '${p.label} ×${sim.freePowers[p.index]} · Gratis'
                    : '${p.label} ${p.cost}',
                switch (p) {
                  MzPower.spray => Icons.water_drop_outlined,
                  MzPower.pointer => Icons.ads_click,
                  MzPower.toss => Icons.swipe_right_alt,
                  MzPower.mower => Icons.cleaning_services_outlined,
                  _ => Icons.back_hand_outlined,
                },
                power == p && tool == 'human',
                (sim.freePowers[p.index] > 0 ||
                            widget.progress.cookies >= p.cost) &&
                        sim.time >= sim.powerReady[p.index]
                    ? () => _chooseTool('human', p)
                    : null,
              ),
            ),
          SizedBox(
            height: _toolHeight - 2,
            child: _tool(
              'Atún +1 · 75',
              Icons.add_circle_outline,
              false,
              !sim.boughtTuna && sim.tuna < 3 && widget.progress.cookies >= 75
                  ? () => _paid(sim.buyTuna, 75)
                  : null,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _compactResourceCounter() => Container(
    key: counterKey,
    width: 116,
    height: 44,
    margin: const EdgeInsets.only(left: 8, bottom: 5),
    padding: const EdgeInsets.symmetric(horizontal: 8),
    decoration: mzHudDecoration(badge: true),
    child: Row(
      children: [
        const MzToolIcon(Icons.grass),
        const SizedBox(width: 6),
        Expanded(
          child: MzOutlinedText(
            '${sim.catnip}',
            color: const Color(0xffffe38c),
            textKey: const ValueKey('mz-catnip'),
          ),
        ),
      ],
    ),
  );
  Widget _resourceCounter() => SizedBox(
    key: counterKey,
    width: 90,
    child: Center(child: MzResourceBadge(value: sim.catnip)),
  );
  Widget _systemButtons() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _systemAction(
        'Pausar',
        const MzToolIcon(Icons.pause_circle_outline),
        saving ? null : _pause,
      ),
      _systemAction(
        'Velocidad x${speed.toInt()}',
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'x${speed.toInt()}',
            style: const TextStyle(fontFamily: 'Fredoka', fontSize: 18),
          ),
        ),
        saving || sim.paused || sim.ended
            ? null
            : () => setState(() => speed = speed % 3 + 1),
        key: const ValueKey('mz-speed'),
      ),
    ],
  );
  Widget _systemAction(
    String label,
    Widget child,
    VoidCallback? onTap, {
    Key? key,
  }) => Padding(
    padding: const EdgeInsets.only(left: 3, bottom: 5),
    child: SizedBox(
      width: 48,
      height: 48,
      child: MzActionButton(
        key: key,
        label: label,
        onTap: onTap,
        dimension: 48,
        child: Center(child: child),
      ),
    ),
  );
  Widget _cards() => Container(
    decoration: BoxDecoration(
      gradient: mzHudDecoration().gradient,
      border: mzHudDecoration().border,
      boxShadow: mzHudDecoration().boxShadow,
      borderRadius: BorderRadius.circular(14),
    ),
    child: ListView(
      scrollDirection: wide ? Axis.vertical : Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      children: [for (final cat in sim.deck) _card(cat)],
    ),
  );
  Widget _card(MzCat cat) {
    final spec = mzCats[cat]!;
    final remaining = math.max(0.0, (sim.cooldowns[cat] ?? 0) - sim.time);
    final card = MzSeedCard(
      cat: cat,
      remaining: remaining,
      selected: selected == cat,
      affordable: sim.catnip >= spec.cost,
      reducedMotion: _still,
    );
    return Draggable<MzCat>(
      affinity: wide ? Axis.horizontal : Axis.vertical,
      data: cat,
      maxSimultaneousDrags:
          saving || sim.paused || sim.ended || dragging != null ? 0 : 1,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: Transform.translate(
        offset: const Offset(-28, -28) + _lift,
        child: Material(
          color: Colors.transparent,
          child: Opacity(opacity: .85, child: MzCatPortrait(cat, size: 56)),
        ),
      ),
      childWhenDragging: Opacity(opacity: .35, child: card),
      onDragStarted: () => setState(() {
        dragging = cat;
        _inspectCell = false;
        selected = cat;
        tool = '';
        power = null;
      }),
      onDragEnd: (_) {
        if (mounted) {
          setState(() {
            dragging = null;
            preview = null;
          });
        }
      },
      child: Tooltip(
        message: '${spec.name}: ${spec.cost} de hierba. ${spec.description}',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: ValueKey('mz-card-${cat.name}'),
            onTap: () => _choose(cat),
            child: card,
          ),
        ),
      ),
    );
  }

  /// What the powers are paid with.
  Widget _cookies() => Padding(
    padding: const EdgeInsets.only(left: 6, bottom: 5),
    child: Semantics(
      label: 'Tienes ${widget.progress.cookies} galletitas',
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minWidth: 64),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: mzHudDecoration(badge: true),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Flexible(
              child: FittedBox(
                child: Icon(Icons.cookie_rounded, color: Color(0xffffe38c)),
              ),
            ),
            Text(
              'Tienes ${widget.progress.cookies}',
              style: const TextStyle(
                fontFamily: 'Nunito',
                fontSize: 10,
                fontWeight: FontWeight.w900,
                color: Color(0xffffe38c),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  /// Room for the name under the icon, also with large text.
  double get _toolHeight =>
      72 + math.max(0.0, MediaQuery.textScalerOf(context).scale(12) - 12) * 1.5;
  Widget _tool(String label, IconData icon, bool active, VoidCallback? onTap) =>
      Padding(
        padding: const EdgeInsets.only(left: 6, bottom: 5),
        child: MzActionButton(
          label: label,
          active: active,
          onTap: saving || sim.paused || sim.ended ? null : onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: MzToolIcon(icon),
                ),
              ),
              Text(label),
            ],
          ),
        ),
      );
  Widget _overlay() =>
      sim.ended &&
          sim.won &&
          completed &&
          !revealsHandled &&
          (receipt?.newCards.isNotEmpty ?? false)
      ? MzCardReveal(
          receipt: receipt!,
          progress: widget.progress,
          onContinue: () => setState(() => revealsHandled = true),
          onAlmanac: (cat) {
            setState(() => revealsHandled = true);
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    MzAlmanacScreen(progress: widget.progress, initialCat: cat),
              ),
            );
          },
        )
      : sim.ended
      ? MzResultPanel(
          sim: sim,
          receipt: receipt,
          showNewCards: false,
          reducedMotion: widget.progress.reducedMotion,
          saving: saving,
          completed: completed,
          error: saveError,
          onRetry: _restart,
          onKeep: sim.won || sim.level.mode == MzMode.survival
              ? _keep(
                  sim.level.mode == MzMode.survival
                      ? '🧟 Resistimos hasta la oleada ${sim.wave} en Marus vs Zombies.'
                      : '🧟 Ganamos ${sim.level.title} con ${sim.stars} de 3 estrellas.',
                )
              : null,
          onLeave: _leave,
          onTeam: sim.level.mode == MzMode.challenge
              ? null
              : () => _leave(true),
          onSave: _finish,
          onNext:
              completed &&
                  sim.won &&
                  sim.level.mode == MzMode.campaign &&
                  mzNextLevel(sim.level) != null
              ? () => _restart(next: true)
              : null,
          onAlmanac: (cat) => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  MzAlmanacScreen(progress: widget.progress, initialCat: cat),
            ),
          ),
        )
      : GamePauseSheet(
          message: 'La partida se guarda para continuar después.',
          hint: '1 a 6: elegir carta · Flechas y Enter: colocar · Esc: pausa',
          actions: GamePauseActions(
            onResume: saving
                ? null
                : saveError == null
                ? _resume
                : () async {
                    if (await _save()) _resume();
                  },
            onRestart: saving ? null : _askRestart,
            restartLabel: 'Reiniciar nivel',
            onExit: saving ? null : _leave,
            exitLabel: 'Guardar y volver al mapa',
          ),
          children: [
            if (saving) const LinearProgressIndicator(),
            if (saveError != null)
              Text(
                saveError!,
                style: const TextStyle(color: Color(0xffb3261e)),
              ),
            MzFieldGuide(level: sim.level),
          ],
        );
}

class _MzFlight {
  _MzFlight(this.start, this.end, {this.power = false});
  final bool power;
  final Offset start, end;
  double age = 0;
  Offset get position {
    final t = (age / .6).clamp(0.0, 1.0);
    return Offset.lerp(start, end, Curves.easeInOutCubic.transform(t))! +
        Offset(0, -40 * 4 * t * (1 - t));
  }
}
