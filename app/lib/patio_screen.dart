import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'app_state.dart';
import 'cat_character.dart';
import 'cat_mover.dart';
import 'coin_badge.dart';
import 'football_screen.dart';
import 'house_day_cycle.dart';
import 'patio_art.dart';
import 'patio_garden.dart';
import 'patio_weather.dart';
import 'patio_weather_bar.dart';
import 'sleeping_cat_notice.dart';
import 'store.dart';
import 'marus_zombies/mz_screen.dart';
import 'uncanny_golf/ucg_screen.dart';

class PatioScreen extends StatefulWidget {
  const PatioScreen({super.key, required this.store, this.weather, this.clock});
  final GameStore store;
  final PatioWeather? weather;
  final DateTime Function()? clock;
  @override
  State<PatioScreen> createState() => _PatioScreenState();
}

class _PatioScreenState extends State<PatioScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final PatioWeather weather;
  late final AnimationController breeze;
  late final AnimationController clouds;
  bool _opening = false;
  String? _lastActivity;
  _PatioPreview _preview = _PatioPreview.real;
  final _hops = <CatKind, int>{};

  void _say(String text) => setState(() => _lastActivity = text);

  Widget _place(
    String id,
    String label,
    String short,
    IconData icon,
    Future<void> Function() open,
  ) => Tooltip(
    message: label,
    child: FilledButton.tonalIcon(
      key: ValueKey('patio-$id'),
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xfffffae9),
        foregroundColor: const Color(0xff31594c),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        minimumSize: const Size(48, 48),
      ),
      onPressed: open,
      icon: Icon(icon, size: 18),
      label: Text(short),
    ),
  );
  @override
  void initState() {
    super.initState();
    weather = widget.weather ?? PatioWeather(widget.store.prefs);
    weather.addListener(_weatherChanged);
    weather.start();
    WidgetsBinding.instance.addObserver(this);
    breeze = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    );
    clouds = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 160),
    );
  }

  /// The sky, the butterflies and the bar change together.
  void _weatherChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _syncSky();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncSky();
  }

  void _syncSky() {
    for (final controller in [breeze, clouds]) {
      if (!appOnScreen || MediaQuery.disableAnimationsOf(context)) {
        controller.stop();
      } else if (!controller.isAnimating) {
        controller.repeat();
      }
    }
  }

  /// Leaves the same trail as a game opened from the menu: it can be resumed
  /// there and its progress goes to the account on the way back.
  Future<void> _play(
    String id,
    String title,
    String route,
    WidgetBuilder screen,
  ) async {
    if (_opening) return;
    _opening = true;
    final cloud = widget.store.cloud;
    final restore = cloud.allowRestore;
    cloud.allowRestore = false;
    setState(() => _lastActivity = title);
    try {
      // The browser cannot run the golf, so it is nothing to go back to.
      if (!kIsWeb || id != 'uncanny-cat-golf') {
        try {
          await widget.store.prefs.setString('home.lastGame', id);
        } catch (_) {
          // A full browser storage must not keep the game from opening.
        }
      }
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          settings: RouteSettings(name: route),
          builder: screen,
        ),
      );
    } finally {
      _opening = false;
      cloud.allowRestore = restore;
      await cloud.sync();
    }
  }

  Future<void> _football() => _play(
    'football',
    'Fútbol de patitas',
    '/goal',
    (_) => FootballScreen(
      store: widget.store,
      weather: weather,
      clock: widget.clock,
    ),
  );

  Future<void> _marusZombies() => _play(
    'marus-zombies',
    'Marus vs Zombies',
    '/marus-zombies',
    (_) => MarusZombiesScreen(store: widget.store, weather: weather),
  );

  Future<void> _uncannyGolf() => _play(
    'uncanny-cat-golf',
    'Uncanny Cat Golf',
    '/uncanny-golf',
    (_) => UncannyGolfScreen(store: widget.store),
  );

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    weather.removeListener(_weatherChanged);
    breeze.dispose();
    clouds.dispose();
    if (widget.weather == null) weather.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HouseDayCycle(
    clock: widget.clock,
    builder: (context, realLight) {
      final light = _preview.light ?? realLight;
      final conditions = _preview.conditions ?? weather.conditions;
      return Scaffold(
        appBar: AppBar(
          title: const Text('El patio de Maru y Lady'),
          actions: [
            AnimatedBuilder(
              animation: widget.store,
              builder: (context, _) => Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(child: CoinBadge(widget.store.coins)),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            // Wider than this, the garden would only look flattened.
            padding: EdgeInsets.fromLTRB(
              math.max(16, (MediaQuery.sizeOf(context).width - 760) / 2),
              0,
              math.max(16, (MediaQuery.sizeOf(context).width - 760) / 2),
              24,
            ),
            children: [
              PatioWeatherBar(
                weather: weather,
                light: light,
                preview: _preview == _PatioPreview.real ? null : _preview.label,
              ),
              AnimatedBuilder(
                animation: widget.store.catCare,
                builder: (context, _) => Column(
                  children: [
                    for (final cat in CatKind.values)
                      if (widget.store.catCare.resting(cat))
                        SleepingCatNotice(cat: cat, care: widget.store.catCare),
                  ],
                ),
              ),
              LayoutBuilder(
                builder: (context, bounds) {
                  final width = bounds.maxWidth,
                          // Larger text stacks the buttons: the cats keep their lawn.
                          height =
                          math.max(
                            (width * 1.04).clamp(330.0, 430.0),
                            width * .72,
                          ) +
                          (MediaQuery.textScalerOf(context).scale(1) - 1).clamp(
                                0.0,
                                1.0,
                              ) *
                              130;
                  final catSize = math.min(156.0, width * .42);
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: SizedBox(
                      height: height,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: RepaintBoundary(
                              child: AnimatedBuilder(
                                animation: Listenable.merge([
                                  breeze,
                                  clouds,
                                  weather,
                                ]),
                                builder: (context, _) => CustomPaint(
                                  painter: PatioBackdrop(
                                    light: light,
                                    conditions: conditions,
                                    phase: breeze.value,
                                    cloudPhase: clouds.value,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (_calm(conditions))
                            for (var i = 0; i < 3; i++)
                              PatioFlyer(
                                key: ValueKey('flyer-slot-$i'),
                                index: i,
                                size: Size(width, height),
                                night: light.period == HousePeriod.night,
                                phase: breeze,
                                onCaught: () => _say(
                                  light.period == HousePeriod.night
                                      ? 'Una luciérnaga te saludó'
                                      : '¡Una mariposa te saludó!',
                                ),
                              ),
                          for (final cat in CatKind.values)
                            Positioned(
                              left: cat == CatKind.maru
                                  ? width * .05
                                  : width * .53,
                              bottom: cat == CatKind.maru ? 22 : 52,
                              child: CatMover(
                                left: width * (cat == CatKind.maru ? .05 : .53),
                                right:
                                    width * (cat == CatKind.maru ? .95 : .47) -
                                    catSize,
                                up:
                                    height -
                                    catSize -
                                    (cat == CatKind.maru ? 22 : 52),
                                shadow: catSize * .68,
                                builder: (context, held, airborne) =>
                                    TweenAnimationBuilder<double>(
                                      tween: Tween(begin: 0, end: 1),
                                      duration:
                                          MediaQuery.disableAnimationsOf(
                                            context,
                                          )
                                          ? Duration.zero
                                          : const Duration(milliseconds: 1100),
                                      curve: Curves.easeOutCubic,
                                      builder: (context, t, child) =>
                                          Transform.translate(
                                            offset: Offset(
                                              (1 - t) *
                                                  (cat == CatKind.maru
                                                      ? -55
                                                      : 55),
                                              (1 - t) * -65,
                                            ),
                                            child: Opacity(
                                              opacity: t,
                                              child: child,
                                            ),
                                          ),
                                      child: AnimatedBuilder(
                                        animation: widget.store.catCare,
                                        // A sleeping cat stays in its bedroom.
                                        builder: (context, _) =>
                                            widget.store.catCare.resting(cat)
                                            ? const SizedBox.shrink()
                                            : _Hop(
                                                count: _hops[cat] ?? 0,
                                                child: _Sheltered(
                                                  cat: cat,
                                                  size: catSize,
                                                  phase: breeze,
                                                  raining: _raining(conditions),
                                                  child: CatActor(
                                                    cat: cat,
                                                    size: catSize,
                                                    showLabel: false,
                                                    active:
                                                        !MediaQuery.disableAnimationsOf(
                                                          context,
                                                        ),
                                                    sleeping: false,
                                                    movable: true,
                                                    held: held,
                                                    showShadow: !airborne,
                                                    outfit: widget.store.catCare
                                                        .outfit(cat),
                                                    onPet: () => widget
                                                        .store
                                                        .catCare
                                                        .pet(cat),
                                                  ),
                                                ),
                                              ),
                                      ),
                                    ),
                              ),
                            ),
                          Positioned(
                            right: 6,
                            bottom: 4,
                            child: CatnipPot(
                              store: widget.store,
                              onMessage: _say,
                            ),
                          ),
                          PatioBall(
                            width: width,
                            awake: (cat) => !widget.store.catCare.resting(cat),
                            onPass: (cat, passes) {
                              _hops.update(
                                cat,
                                (n) => n + 1,
                                ifAbsent: () => 1,
                              );
                              _say(
                                '¡La tiene ${cat == CatKind.maru ? 'Maru' : 'Lady'}! Pases: $passes',
                              );
                            },
                          ),
                          // Last, so nothing that moves covers a way out.
                          Positioned(
                            left: 14,
                            right: 14,
                            top: 14,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minHeight: height * .26 - 14,
                                  ),
                                  child: Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 7,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(
                                            alpha: .88,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                        ),
                                        child: Text(
                                          _lastActivity ??
                                              'Un ratito al aire libre',
                                          style: const TextStyle(
                                            color: Color(0xff31594c),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      PopupMenuButton<_PatioPreview>(
                                        key: const ValueKey(
                                          'patio-atmosphere-menu',
                                        ),
                                        tooltip: 'Probar ambiente del patio',
                                        initialValue: _preview,
                                        onSelected: (next) =>
                                            setState(() => _preview = next),
                                        itemBuilder: (_) => [
                                          for (final mode
                                              in _PatioPreview.values)
                                            PopupMenuItem(
                                              value: mode,
                                              child: Text(mode.label),
                                            ),
                                        ],
                                        child: Container(
                                          constraints: const BoxConstraints(
                                            minHeight: 48,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(
                                              alpha: .88,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                _preview.icon,
                                                size: 16,
                                                color: const Color(0xff31594c),
                                              ),
                                              const SizedBox(width: 5),
                                              Flexible(
                                                child: Text(
                                                  _preview == _PatioPreview.real
                                                      ? 'Ambiente'
                                                      : _preview.label,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w800,
                                                    color: Color(0xff31594c),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Wrap(
                                  alignment: WrapAlignment.spaceEvenly,
                                  spacing: 3,
                                  children: [
                                    _place(
                                      'football',
                                      'Fútbol de patitas',
                                      'Fútbol',
                                      Icons.sports_soccer,
                                      _football,
                                    ),
                                    _place(
                                      'marus-zombies',
                                      'Marus vs Zombies',
                                      'Jardín',
                                      Icons.local_florist,
                                      _marusZombies,
                                    ),
                                    _place(
                                      'uncanny-golf',
                                      kIsWeb
                                          ? 'Uncanny Cat Golf · solo en Android'
                                          : 'Uncanny Cat Golf',
                                      'Golf',
                                      Icons.sports_golf,
                                      _uncannyGolf,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              const Text(
                'Toca la pelotita para que se la pasen, las mariposas para saludarlas y el macetero para regar la hierba gatera: con 3 riegos, uno por día, da ${GameStore.catnipCoins} monedas.',
                style: TextStyle(fontSize: 13, color: Color(0xff495c52)),
              ),
              const SizedBox(height: 12),
              const Text(
                'Datos del clima: Open-Meteo',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Color(0xff495c52)),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// No butterflies in the rain, the snow or the fog.
bool _calm(PatioConditions? now) => now == null || now.code < 45;

/// A jump each time [count] grows.
class _Hop extends StatelessWidget {
  const _Hop({required this.count, required this.child});
  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (count == 0 || MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: count.toDouble()),
      duration: const Duration(milliseconds: 420),
      builder: (context, t, child) => Transform.translate(
        offset: Offset(0, -math.sin((t - t.floorToDouble()) * math.pi) * 26),
        child: child,
      ),
      child: child,
    );
  }
}

bool _raining(PatioConditions? c) =>
    c != null && (c.sky == PatioSky.rain || c.sky == PatioSky.storm);

/// In the rain each cat brings its umbrella.
class _Sheltered extends StatelessWidget {
  const _Sheltered({
    required this.cat,
    required this.size,
    required this.phase,
    required this.raining,
    required this.child,
  });
  final CatKind cat;
  final double size;
  final Animation<double> phase;
  final bool raining;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    alignment: Alignment.topCenter,
    children: [
      child,
      if (raining)
        Positioned(
          top: -size * .3,
          child: RainUmbrella(
            key: ValueKey('patio-umbrella-${cat.name}'),
            color: cat == CatKind.maru
                ? const Color(0xff5fb0d8)
                : const Color(0xfff08aae),
            size: size * .9,
            phase: phase,
          ),
        ),
    ],
  );
}

enum _PatioPreview {
  real('Clima real', Icons.auto_awesome_outlined),
  day('Día despejado', Icons.wb_sunny_rounded),
  dusk('Atardecer', Icons.wb_twilight_rounded),
  night('Noche estrellada', Icons.nightlight_round),
  cloudy('Nublado', Icons.cloud_rounded),
  rain('Lluvia', Icons.grain_rounded),
  storm('Tormenta', Icons.thunderstorm_rounded),
  fog('Niebla', Icons.blur_on_rounded),
  snow('Nieve', Icons.ac_unit_rounded);

  const _PatioPreview(this.label, this.icon);
  final String label;
  final IconData icon;

  HouseLight? get light => switch (this) {
    day => const HouseLight(1, 0, HousePeriod.day),
    dusk => const HouseLight(.45, .9, HousePeriod.dusk),
    night => const HouseLight(0, 0, HousePeriod.night),
    _ => null,
  };

  PatioConditions? get conditions => switch (this) {
    real => null,
    day || dusk || night => PatioConditions(0, 20, 6, DateTime(2026)),
    cloudy => PatioConditions(3, 16, 10, DateTime(2026)),
    rain => PatioConditions(63, 13, 14, DateTime(2026)),
    storm => PatioConditions(95, 12, 22, DateTime(2026)),
    fog => PatioConditions(45, 12, 5, DateTime(2026)),
    snow => PatioConditions(73, 1, 8, DateTime(2026)),
  };
}
