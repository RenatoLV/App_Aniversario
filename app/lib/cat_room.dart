import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'app_state.dart';
import 'cat_character.dart';
import 'christmas_decor.dart';
import 'christmas_season.dart';
import 'house_day_cycle.dart';
import 'house_decor_art.dart';
import 'house_decor_tray.dart';
import 'house_items.dart';
import 'house_items_layer.dart';
import 'maruversary.dart';
import 'patio_art.dart';
import 'patio_weather.dart';
import 'motion_accents.dart';

enum _RoomMoment { cuddle, churu, litter, thoughts, yarn, window, food, cards }

enum WindowScene {
  hills('Colinas y pinos'),
  bay('Bahía y faro'),
  rooftops('Techos al horizonte'),
  lake('Lago y montañas');

  const WindowScene(this.label);
  final String label;
}

/// A small autonomous room. All props and movements share its coordinates.
class CatRoom extends StatefulWidget {
  final List<int> ownedCards;
  final CatKind? hungryCat;
  final ValueChanged<CatKind>? onFeedCat;
  final Widget Function(int)? cardBuilder;
  final VoidCallback? onOpenCare;
  final VoidCallback? onOpenPatio;
  final DateTime Function()? clock;
  final PatioWeather? weather;
  final int initialWindowScene;
  final ValueChanged<int>? onWindowSceneChanged;

  /// Opens the house with the decorating tray ready.
  final VoidCallback? onDecorate;

  /// While decorating, each object shows a button that opens its options.
  final DecorSlot? decorSlot;
  final ValueChanged<DecorSlot>? onDecorSlot;

  /// Lets the objects be dragged; it receives where the picture and the corner
  /// are.
  final Widget Function(Map<DecorSlot, Rect> fixed)? itemsEditor;
  const CatRoom({
    super.key,
    this.ownedCards = const [],
    this.cardBuilder,
    this.onOpenCare,
    this.hungryCat,
    this.onFeedCat,
    this.onOpenPatio,
    this.clock,
    this.weather,
    this.initialWindowScene = 0,
    this.onWindowSceneChanged,
    this.onDecorate,
    this.decorSlot,
    this.onDecorSlot,
    this.itemsEditor,
  });
  @override
  State<CatRoom> createState() => _CatRoomState();
}

class _CatRoomState extends State<CatRoom> with TickerProviderStateMixin {
  late final AnimationController _life;
  late final AnimationController _clouds;
  late final AnimationController _purr;
  late int _windowSceneIndex =
      widget.initialWindowScene % WindowScene.values.length;
  bool _doorPressed = false;
  CatKind? _purring;
  bool? _reducedMotion;
  Timer? _clearPurr;
  final _random = math.Random();
  final List<_RoomMoment> _queue = [];
  Timer? _sceneTimer, _detailTimer;
  _RoomMoment _moment = _RoomMoment.cuddle;
  bool _maruTurn = true;
  int _thought = 0;
  final Map<CatKind, int> _heldCards = {};
  late final AnimationController _drawCards;
  late final AnimationController _hop;
  Timer? _hopTimer;
  CatKind? _hopping, _dragging;
  double _hopHeight = 24;
  final Map<CatKind, Offset> _positions = {};
  Offset _dragStart = Offset.zero;

  /// A game or another tab over the house stops its clock; so do its plans.
  bool get _seen => appOnScreen && TickerMode.getNotifier(context).value;

  void _scheduleHop() {
    _hopTimer = Timer(Duration(seconds: 7 + _random.nextInt(12)), () {
      if (!mounted) return;
      if (_seen &&
          _dragging == null &&
          _moment != _RoomMoment.litter &&
          _moment != _RoomMoment.food) {
        setState(() {
          _hopping = CatKind.values[_random.nextInt(CatKind.values.length)];
          _hopHeight = 18 + _random.nextDouble() * 24;
        });
        _hop.forward(from: 0);
      }
      _scheduleHop();
    });
  }

  void _pickCards() {
    _heldCards.clear();
    final pool = widget.ownedCards.toList()..shuffle(_random);
    if (pool.isEmpty) return;
    for (final cat in CatKind.values) {
      _heldCards[cat] = pool[cat.index % pool.length];
    }
    if (_reducedMotion == true) {
      _drawCards.value = 1;
    } else {
      _drawCards.forward(from: 0);
    }
  }

  final _maruThoughts = const [
    '🐟 ¿Y si aparece un atún?',
    '💛 Lady es mi lugar feliz',
    '📦 Esa caja es mi castillo',
    '☁️ La nube parece un pez',
    '😴 Cinco minutitos más…',
    '🥢 ¿Quedará otro churú?',
    '🐾 Hoy cuido a mi Lady',
    '🧶 Ese ovillo me desafía',
    '🌙 Soñé con mil premios',
    '🏡 Aquí estoy calentito',
    '🎵 Miau es mi canción',
    '✨ Soy un tigre chiquito',
  ];
  final _ladyThoughts = const [
    '🌸 Hoy me siento bonita',
    '💞 Maru, ven a mi ladito',
    '🦋 ¿A dónde irá esa mariposa?',
    '🛋️ Este sillón es mío',
    '☀️ Me encanta el solcito',
    '🍗 Un premio y una caricia',
    '🌿 Los árboles están bailando',
    '💤 Una siesta con Maru',
    '🎀 Tengo mis bigotes listos',
    '🌈 Quiero atrapar el arcoíris',
    '🐾 Hagamos travesuras juntos',
    '💛 Qué rico estar en casa',
  ];

  @override
  void initState() {
    super.initState();
    _hop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    _drawCards = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    if (widget.ownedCards.isNotEmpty) {
      _moment = _RoomMoment.cards;
      _pickCards();
    }
    _purr = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    _life = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );
    _clouds = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 72),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (_reducedMotion == reduced) return;
    _reducedMotion = reduced;
    if (reduced) {
      _sceneTimer?.cancel();
      _detailTimer?.cancel();
      _hopTimer?.cancel();
      _life.value = 0;
      _clouds.value = 0;
      _hop.value = 0;
      _purr.value = 0;
      _purring = null;
      _drawCards.value = 1;
      return;
    }
    _life.repeat();
    _clouds.repeat();
    _scheduleHop();
    _schedule();
    _detailTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted || !_seen) return;
      setState(() {
        if (_dragging == null) _maruTurn = _random.nextBool();
        _thought = (_thought + 1 + _random.nextInt(11)) % 12;
      });
    });
  }

  void _schedule() {
    _sceneTimer?.cancel();
    _sceneTimer = Timer(Duration(seconds: 13 + _random.nextInt(5)), () {
      if (!mounted) return;
      if (_dragging != null || !_seen) {
        _schedule();
        return;
      }
      if (_queue.isEmpty) {
        _queue.addAll(
          _RoomMoment.values
              .where(
                (m) =>
                    m != _moment &&
                    (m != _RoomMoment.cards || widget.ownedCards.isNotEmpty),
              )
              .toList()
            ..shuffle(_random),
        );
      }
      setState(() {
        _queue.removeWhere((m) => m == _moment);
        _moment = _queue.removeAt(0);
        _maruTurn = _random.nextBool();
        if (_moment == _RoomMoment.cards) _pickCards();
      });
      _schedule();
    });
  }

  @override
  void didUpdateWidget(covariant CatRoom oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ownedCards.isEmpty && widget.ownedCards.isNotEmpty) {
      _moment = _RoomMoment.cards;
      _pickCards();
    }
  }

  @override
  void dispose() {
    _tapWindow?.cancel();
    _sceneTimer?.cancel();
    _detailTimer?.cancel();
    _life.dispose();
    _clouds.dispose();
    _clearPurr?.cancel();
    _purr.dispose();
    _drawCards.dispose();
    _hopTimer?.cancel();
    _hop.dispose();
    super.dispose();
  }

  RoomDecor get _decor =>
      CatCareScope.maybeOf(context)?.decor(HouseRoom.living) ??
      RoomDecor.defaults(HouseRoom.living);

  int _sceneIndex(RoomDecor decor) {
    final saved = WindowScene.values.indexWhere((w) => w.name == decor.window);
    return saved < 0 ? _windowSceneIndex : saved;
  }

  void _cycleWindowScene() {
    final decor = _decor;
    final next = (_sceneIndex(decor) + 1) % WindowScene.values.length;
    setState(() => _windowSceneIndex = next);
    widget.onWindowSceneChanged?.call(next);
    CatCareScope.maybeOf(context)?.decorate(
      HouseRoom.living,
      decor.withSlot(DecorSlot.window, WindowScene.values[next].name),
    );
  }

  void _pet(CatKind cat) {
    CatCareScope.maybeOf(context)?.pet(cat); // CatActor already meows.
    setState(() => _purring = cat);
    _clearPurr?.cancel();
    if (_reducedMotion == true) {
      _clearPurr = Timer(const Duration(milliseconds: 1800), () {
        if (mounted) setState(() => _purring = null);
      });
    } else {
      _purr.forward(from: 0);
    }
  }

  Offset? _tapAt;
  Timer? _tapWindow;

  Offset? _tapDown;
  bool _tapTaken = false;

  /// Cats, window, door and header answer their own quick taps: petting twice
  /// must not leave the menu. Children hear the pointer before the room does.
  Widget _ownTaps(Widget child) =>
      Listener(onPointerDown: (_) => _tapTaken = true, child: child);

  /// A double tap on the room itself opens the house. It listens without
  /// competing for the gesture: `onDoubleTap` held every button back 300 ms.
  Widget _openable(Widget child) {
    if (widget.onOpenCare == null) return child;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        _tapDown = _tapTaken ? null : event.position;
        if (_tapTaken) _tapWindow?.cancel();
        _tapTaken = false;
      },
      onPointerCancel: (_) => _tapDown = null,
      onPointerUp: (event) {
        final down = _tapDown;
        _tapDown = null;
        if (down == null) return;
        final again =
            (_tapWindow?.isActive ?? false) &&
            (event.position - _tapAt!).distance < kDoubleTapSlop;
        _tapWindow?.cancel();
        if ((event.position - down).distance >= kTouchSlop) return;
        if (again) {
          // A first tap may have already opened something else.
          if (ModalRoute.of(context)?.isCurrent ?? true) widget.onOpenCare!();
          return;
        }
        _tapAt = event.position;
        _tapWindow = Timer(kDoubleTapTimeout, () {});
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) => MaruversaryDay(
    clock: widget.clock,
    builder: (context, celebrating) => HouseDayCycle(
      clock: widget.clock,
      builder: (context, light) => _room(light, celebrating),
    ),
  );

  Widget _room(HouseLight light, bool celebrating) => _openable(
    Container(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
      decoration: BoxDecoration(
        color: const Color(0xfffffdf8),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xffe7dfcf)),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final width = c.maxWidth;
          final doorWidth = math.min(88.0, width * .24);
          // Leave room for the active cat in the middle and its companion at the side.
          final catSize = math.min(148.0, width * .30);
          final height = (width * .4 + 165).clamp(285.0, 380.0);
          final windowWidth = width * .27;
          final windowHeight = width * .24;
          final doorTop = (height * .23).clamp(56.0, 88.0);
          final centerGap = math.max(
            40.0,
            width - 32 - windowWidth - doorWidth,
          );
          final pictureSize = math.min(
            width * .20,
            math.min(centerGap * .62, (height - 96) * .36),
          );
          final pictureRight =
              14 + doorWidth + math.max(8.0, (centerGap - pictureSize) / 2);
          final decor = _decor;
          final accent = decorAccent(decor.palette);
          final windowScene = WindowScene.values[_sceneIndex(decor)];
          final hasWindow = decor.window != 'none';
          final hasDoor = widget.onOpenPatio != null;
          final decorating = widget.onDecorSlot != null;
          final cornerWidth = (height * .30).clamp(62.0, 92.0);
          final cornerHeight = (height * .42).clamp(88.0, 128.0);
          final scene = Size(width, height);
          final pictureAt = shifted(
            Rect.fromLTWH(
              width - (hasDoor ? pictureRight : 16) - pictureSize,
              34,
              pictureSize,
              pictureSize,
            ),
            decor.moved[DecorSlot.wall],
            scene,
          );
          final cornerAt = shifted(
            Rect.fromLTWH(
              width * .34,
              height - 38 - cornerHeight,
              cornerWidth,
              cornerHeight,
            ),
            decor.moved[DecorSlot.corner],
            scene,
          );
          final care = CatCareScope.maybeOf(context);
          bool asleep(CatKind cat) => care?.resting(cat) ?? false;
          final waiting = widget.onFeedCat == null ? null : widget.hungryCat;
          final hungry = waiting == null || asleep(waiting) ? null : waiting;
          var moment = hungry == null ? _moment : _RoomMoment.food;
          var maruTurn = hungry == null ? _maruTurn : hungry == CatKind.maru;
          // Whoever sleeps stays put: the other one takes the turn.
          final bothAsleep = CatKind.values.every(asleep);
          if (bothAsleep ||
              moment == _RoomMoment.yarn && asleep(CatKind.lady)) {
            moment = _RoomMoment.cuddle;
          } else if (asleep(maruTurn ? CatKind.maru : CatKind.lady)) {
            maruTurn = !maruTurn;
          }
          final hungryName = hungry == CatKind.lady ? 'Lady' : 'Maru';
          final reduced = MediaQuery.disableAnimationsOf(context);
          final litter = moment == _RoomMoment.litter;
          final meal = moment == _RoomMoment.food;
          final churu = moment == _RoomMoment.churu;
          final thoughts = moment == _RoomMoment.thoughts;
          final yarn = moment == _RoomMoment.yarn;
          final cards = moment == _RoomMoment.cards;
          final caption = switch (moment) {
            _RoomMoment.cards => '¡Mira los tesoros que encontramos!',
            _RoomMoment.cuddle =>
              bothAsleep
                  ? 'Maru y Lady duermen calentitos'
                  : 'Maru y Lady, juntitos en casa',
            _RoomMoment.churu =>
              maruTurn
                  ? 'Maru saborea su churú'
                  : 'Un poquito de churú para Lady',
            _RoomMoment.litter =>
              maruTurn ? 'Maru acomoda la arena' : 'Lady deja todo ordenadito',
            _RoomMoment.thoughts => 'Dos bigotitos, mil pensamientos',
            _RoomMoment.yarn => '¡Atrapa el ovillo, Lady!',
            _RoomMoment.window =>
              light.daylight < .5
                  ? 'Un ratito mirando las estrellas'
                  : 'Un ratito mirando las nubes',
            _RoomMoment.food =>
              maruTurn
                  ? 'Maru disfruta su comidita'
                  : 'Lady disfruta su comidita',
          };
          // On a narrow phone Lady would stand in front of the door: she waits
          // beside it, or in Maru's place while he is busy in the middle.
          final centred = (litter || meal) && maruTurn;
          final ladyX = !hasDoor || width >= 300
              ? width - catSize - 5
              : centred
              ? 5.0
              : width - 14 - doorWidth - catSize + 4;
          return Column(
            children: [
              if (widget.onOpenCare != null)
                _ownTaps(
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      children: [
                        const Text(
                          'La casita',
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            color: Color(0xff31594c),
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.onDecorate != null)
                              IconButton(
                                key: const ValueKey('home-decorate'),
                                tooltip: 'Decorar la casita',
                                constraints: const BoxConstraints(
                                  minWidth: 48,
                                  minHeight: 48,
                                ),
                                color: const Color(0xff31594c),
                                onPressed: widget.onDecorate,
                                icon: const Icon(Icons.format_paint_rounded),
                              ),
                            FilledButton.tonalIcon(
                              onPressed: widget.onOpenCare,
                              icon: const Icon(Icons.pets, size: 18),
                              label: const Text('Cuidar'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              if (hungry != null)
                _ownTaps(
                  TextButton.icon(
                    key: const ValueKey('room-hungry-cat'),
                    onPressed: () => widget.onFeedCat!(hungry),
                    icon: const Icon(Icons.restaurant_rounded, size: 17),
                    label: Text('$hungryName tiene hambre · Dar comida'),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 32),
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: reduced
                          ? Duration.zero
                          : const Duration(milliseconds: 450),
                      child: Text(
                        celebrating
                            ? '¡${togetherLabel(monthsTogether(DateTime.now()))} juntitos con Maru y Lady!'
                            : caption,
                        key: ValueKey(celebrating ? 'first-year' : caption),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Color(0xff31594c),
                        ),
                      ),
                    ),
                  ),
                ),
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: SizedBox(
                  height: height,
                  width: width,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _RoomBackdrop(
                            light,
                            windowWidth: windowWidth,
                            windowHeight: windowHeight,
                            doorWidth: doorWidth,
                            doorTop: doorTop,
                            hasDoor: hasDoor,
                            hasWindow: hasWindow,
                            decor: decor,
                            catSize: catSize,
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: HouseLampPainter(light, fixture: false),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: 15,
                        child: IgnorePointer(
                          child: ExcludeSemantics(
                            child: AnimatedBuilder(
                              animation: _life,
                              builder: (context, _) => RepaintBoundary(
                                child: CustomPaint(
                                  painter: ChristmasGarlandPainter(
                                    phase: _life.value,
                                    swags: 4,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (hasWindow)
                        Positioned(
                          top: 16,
                          left: 14,
                          child: _ownTaps(
                            Tooltip(
                              message:
                                  'Ventana: ${windowScene.label} · toca para cambiar paisaje',
                              child: Semantics(
                                button: true,
                                label:
                                    'Cambiar paisaje de la ventana, actual: ${windowScene.label}',
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    key: const ValueKey('home-window-view'),
                                    onTap: _cycleWindowScene,
                                    borderRadius: BorderRadius.circular(10),
                                    child: Container(
                                      width: windowWidth,
                                      height: windowHeight,
                                      padding: const EdgeInsets.all(4.5),
                                      decoration: BoxDecoration(
                                        color: light.tint(
                                          const Color(0xffb59273),
                                          const Color(0xff675349),
                                          const Color(0xffb68768),
                                        ),
                                        borderRadius: BorderRadius.circular(9),
                                        border: Border.all(
                                          color: light.tint(
                                            const Color(0xff987458),
                                            const Color(0xff4a3b37),
                                          ),
                                          width: 1.4,
                                        ),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color(0x1f000000),
                                            blurRadius: 6,
                                            offset: Offset(0, 3),
                                          ),
                                        ],
                                      ),
                                      child: AnimatedBuilder(
                                        animation: Listenable.merge([
                                          _life,
                                          _clouds,
                                          if (widget.weather != null)
                                            widget.weather!,
                                        ]),
                                        builder: (context, _) =>
                                            RepaintBoundary(
                                              child: CustomPaint(
                                                painter: WindowLandscape(
                                                  _life.value,
                                                  _clouds.value,
                                                  light,
                                                  reduced: reduced,
                                                  scene: windowScene,
                                                  conditions: widget
                                                      .weather
                                                      ?.conditions,
                                                ),
                                              ),
                                            ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      Positioned.fromRect(
                        rect: pictureAt,
                        child: HouseWallArt(
                          kind: decor.wall,
                          poster: decor.poster,
                          ownsPoster: widget.ownedCards.contains(decor.poster),
                          accent: accent,
                        ),
                      ),
                      if (widget.onOpenPatio != null)
                        Positioned(
                          top: doorTop,
                          bottom: 38, // Same wall/floor seam as _RoomBackdrop.
                          right: 14,
                          width: doorWidth,
                          child: _ownTaps(
                            Semantics(
                              button: true,
                              label: 'Abrir la puerta al patio',
                              tooltip: 'Salir al patio',
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  key: const ValueKey('home-patio-door'),
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: widget.onOpenPatio,
                                  onHighlightChanged: (pressed) =>
                                      setState(() => _doorPressed = pressed),
                                  child: TweenAnimationBuilder<double>(
                                    tween: Tween(end: _doorPressed ? 1 : 0),
                                    duration: reduced
                                        ? Duration.zero
                                        : const Duration(milliseconds: 220),
                                    curve: Curves.easeOut,
                                    builder: (context, ajar, _) =>
                                        AnimatedBuilder(
                                          animation: Listenable.merge([
                                            _life,
                                            _clouds,
                                            if (widget.weather != null)
                                              widget.weather!,
                                          ]),
                                          builder: (context, _) => CustomPaint(
                                            key: const ValueKey(
                                              'home-patio-door-art',
                                            ),
                                            size: Size.infinite,
                                            painter: PatioDoorPainter(
                                              light: light,
                                              conditions:
                                                  widget.weather?.conditions,
                                              phase: _life.value,
                                              cloudPhase: _clouds.value,
                                              accent: accent,
                                              ajar: ajar,
                                            ),
                                          ),
                                        ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        const SizedBox.shrink(),
                      Positioned(
                        top: 20,
                        left: hasDoor ? width - pictureRight + 6 : null,
                        right: 12,
                        child: Align(
                          alignment: Alignment.centerRight,
                          widthFactor: hasDoor ? null : 1,
                          child: HouseTimeBadge(light: light),
                        ),
                      ),
                      Positioned.fromRect(
                        rect: cornerAt,
                        child: AnimatedBuilder(
                          animation: _life,
                          builder: (context, _) => HouseCorner(
                            kind: decor.corner,
                            accent: accent,
                            width: cornerWidth,
                            height: cornerHeight,
                            light: light,
                            phase: _life.value,
                            treeKey: const ValueKey('christmas-room-tree'),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: HouseItemsView(
                          decor.items,
                          accent: accent,
                          night: light.night,
                        ),
                      ),
                      if (celebrating)
                        Positioned(
                          bottom: 6,
                          left: (width - math.min(136.0, width * .36)) / 2,
                          width: math.min(136.0, width * .36),
                          height: math.min(136.0, width * .36),
                          child: const IgnorePointer(
                            child: MaruversaryCake(
                              key: ValueKey('maruversary-room-cake'),
                            ),
                          ),
                        ),
                      if (thoughts) ...[
                        Positioned(
                          top: width * .24 + 35,
                          left: 8,
                          child: _RoomThought(
                            text: _maruThoughts[_thought],
                            width: width * .47,
                            color: const Color(0xffe8f2ff),
                          ),
                        ),
                        Positioned(
                          top: width * .24 + 60,
                          right: 8,
                          child: _RoomThought(
                            text: _ladyThoughts[(_thought + 3) % 12],
                            width: width * .47,
                            color: const Color(0xffffe6ef),
                          ),
                        ),
                      ],
                      if (litter)
                        Positioned(
                          bottom: 9,
                          left: width / 2 - catSize * .39,
                          child: CustomPaint(
                            size: Size(catSize * .78, 54),
                            painter: _LitterTray(false),
                          ),
                        ),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: AnimatedBuilder(
                            animation: _life,
                            builder: (context, _) => CustomPaint(
                              painter: _FloorShadows(
                                catSize,
                                moment,
                                maruTurn,
                                _life.value,
                                ladyX,
                              ),
                            ),
                          ),
                        ),
                      ),
                      for (final cat in CatKind.values)
                        AnimatedPositioned(
                          key: ValueKey(cat),
                          duration: reduced
                              ? Duration.zero
                              : const Duration(milliseconds: 1100),
                          curve: Curves.easeInOutCubic,
                          left:
                              (litter || meal) &&
                                  (cat == CatKind.maru) == maruTurn
                              ? width / 2 - catSize * .44
                              : cat == CatKind.maru
                              ? 5
                              : ladyX,
                          bottom:
                              (litter || meal) &&
                                  (cat == CatKind.maru) == maruTurn
                              ? 14
                              : 16 - (thoughts ? catSize * .82 : catSize) * .06,
                          child: AnimatedBuilder(
                            animation: Listenable.merge([_life, _hop]),
                            builder: (context, _) {
                              final resting = asleep(cat);
                              final t = _life.value;
                              final side = cat == CatKind.maru ? 1.0 : -1.0;
                              final digs =
                                  litter && (cat == CatKind.maru) == maruTurn;
                              final eats =
                                  churu && (cat == CatKind.maru) == maruTurn;
                              final munches =
                                  meal &&
                                  hungry == null &&
                                  (cat == CatKind.maru) == maruTurn;
                              final jump = yarn && !resting
                                  ? math.sin(t * math.pi * 4).abs() * 9
                                  : 0.0;
                              final cuddle =
                                  !resting && moment == _RoomMoment.cuddle
                                  ? math.sin(t * math.pi) * 8 * side
                                  : 0.0;
                              final baseX =
                                  (litter || meal) &&
                                      (cat == CatKind.maru) == maruTurn
                                  ? width / 2 - catSize * .44
                                  : cat == CatKind.maru
                                  ? 5.0
                                  : ladyX;
                              final position = _positions[cat] ?? Offset.zero;
                              final hop =
                                  !resting &&
                                      _hopping == cat &&
                                      _dragging != cat
                                  ? math.sin(_hop.value * math.pi) * _hopHeight
                                  : 0.0;
                              // Moved together with its touch area, or a cat
                              // could not be picked up where it was left.
                              return Transform.translate(
                                offset:
                                    position +
                                    Offset(
                                      cuddle,
                                      -jump - hop - (_dragging == cat ? 5 : 0),
                                    ),
                                child: GestureDetector(
                                  onLongPressStart: resting
                                      ? null
                                      : (_) {
                                          _dragStart = position;
                                          setState(() => _dragging = cat);
                                        },
                                  onLongPressMoveUpdate: (details) =>
                                      setState(() {
                                        _positions[cat] = Offset(
                                          (_dragStart.dx +
                                                  details.offsetFromOrigin.dx)
                                              .clamp(
                                                -baseX,
                                                width - catSize - baseX,
                                              ),
                                          (_dragStart.dy +
                                                  details.offsetFromOrigin.dy)
                                              .clamp(
                                                -(height - catSize - 24),
                                                0.0,
                                              ),
                                        );
                                      }),
                                  onLongPressEnd: (_) =>
                                      setState(() => _dragging = null),
                                  onLongPressCancel: () =>
                                      setState(() => _dragging = null),
                                  child: SizedBox(
                                    child: Transform.rotate(
                                      angle: eats
                                          ? math.sin(t * math.pi * 8) * .025
                                          : digs
                                          ? math.sin(t * math.pi * 12) * .035
                                          : 0,
                                      child: Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          TickerMode(
                                            enabled: !reduced,
                                            child: _ownTaps(
                                              CatActor(
                                                respectRest: true,
                                                tapLabel: cat == hungry
                                                    ? 'Dar comida a $hungryName'
                                                    : null,
                                                cat: cat,
                                                size: digs || munches
                                                    ? catSize * .88
                                                    : thoughts
                                                    ? catSize * .82
                                                    : catSize,
                                                action: cards
                                                    ? CatAction.collection
                                                    : digs ||
                                                          eats ||
                                                          munches ||
                                                          yarn
                                                    ? CatAction.blocks
                                                    : CatAction.idle,
                                                active:
                                                    cards ||
                                                    digs ||
                                                    eats ||
                                                    munches ||
                                                    yarn,
                                                munching: munches,
                                                feeding: eats,
                                                digging: digs,
                                                focus:
                                                    moment == _RoomMoment.window
                                                    ? -.6
                                                    : side * .4,
                                                movable: false,
                                                showLabel: false,
                                                showShadow: false,
                                                petWhenAngry: cat == hungry,
                                                onPet: cat == hungry
                                                    ? () =>
                                                          widget.onFeedCat!(cat)
                                                    : () => _pet(cat),
                                              ),
                                            ),
                                          ),
                                          if (cards &&
                                              !resting &&
                                              _heldCards.containsKey(cat))
                                            Positioned(
                                              left:
                                                  catSize *
                                                  (cat == CatKind.maru
                                                      ? .54
                                                      : .17),
                                              top: catSize * .52,
                                              child: IgnorePointer(
                                                child: AnimatedBuilder(
                                                  animation: _drawCards,
                                                  builder: (context, child) {
                                                    final progress = Curves
                                                        .easeOutCubic
                                                        .transform(
                                                          ((_drawCards.value -
                                                                      cat.index *
                                                                          .2) /
                                                                  .8)
                                                              .clamp(0.0, 1.0),
                                                        );
                                                    return Opacity(
                                                      opacity: progress,
                                                      child: Transform.translate(
                                                        offset: Offset(
                                                          side *
                                                              (1 - progress) *
                                                              25,
                                                          (1 - progress) *
                                                              catSize *
                                                              .4,
                                                        ),
                                                        child: Transform.rotate(
                                                          angle:
                                                              side *
                                                              (-.15 +
                                                                  (1 - progress) *
                                                                      .65),
                                                          child: child,
                                                        ),
                                                      ),
                                                    );
                                                  },
                                                  child: Stack(
                                                    children: [
                                                      Container(
                                                        width: catSize * .3,
                                                        height: catSize * .4,
                                                        padding:
                                                            const EdgeInsets.all(
                                                              3,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          gradient:
                                                              const LinearGradient(
                                                                colors: [
                                                                  Color(
                                                                    0xffdca6ff,
                                                                  ),
                                                                  Color(
                                                                    0xff6940a6,
                                                                  ),
                                                                ],
                                                              ),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                6,
                                                              ),
                                                          border: Border.all(
                                                            color: Colors.white,
                                                            width: 1.5,
                                                          ),
                                                          boxShadow: const [
                                                            BoxShadow(
                                                              color: Color(
                                                                0x33000000,
                                                              ),
                                                              blurRadius: 5,
                                                              offset: Offset(
                                                                0,
                                                                3,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                        child: ClipRRect(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                3,
                                                              ),
                                                          child:
                                                              widget.cardBuilder
                                                                  ?.call(
                                                                    _heldCards[cat]!,
                                                                  ) ??
                                                              const Icon(
                                                                Icons.pets,
                                                              ),
                                                        ),
                                                      ),
                                                      Positioned(
                                                        right:
                                                            cat == CatKind.maru
                                                            ? null
                                                            : 0,
                                                        left:
                                                            cat == CatKind.maru
                                                            ? 0
                                                            : null,
                                                        bottom: 8,
                                                        child: Container(
                                                          width: catSize * .1,
                                                          height: catSize * .08,
                                                          decoration: BoxDecoration(
                                                            color:
                                                                cat ==
                                                                    CatKind.maru
                                                                ? const Color(
                                                                    0xff777269,
                                                                  )
                                                                : const Color(
                                                                    0xfffff9ef,
                                                                  ),
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  10,
                                                                ),
                                                            border: Border.all(
                                                              color:
                                                                  const Color(
                                                                    0xff887d73,
                                                                  ),
                                                              width: .8,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          if (_purring == cat && !reduced)
                                            Positioned.fill(
                                              child: AnimatedBuilder(
                                                animation: _purr,
                                                builder: (context, _) =>
                                                    MotionAccent(
                                                      progress: _purr.value,
                                                      motif: cat == CatKind.maru
                                                          ? MotionMotif.paw
                                                          : MotionMotif.glint,
                                                      color: const Color(
                                                        0xffc97596,
                                                      ),
                                                      origin: const Alignment(
                                                        .54,
                                                        -.36,
                                                      ),
                                                      variant: cat.index,
                                                    ),
                                              ),
                                            ),
                                          if (_purring == cat)
                                            Positioned(
                                              top: -6,
                                              right: 5,
                                              child: IgnorePointer(
                                                child: AnimatedBuilder(
                                                  animation: _purr,
                                                  builder: (context, _) => Opacity(
                                                    opacity: (1 - _purr.value)
                                                        .clamp(0.0, 1.0),
                                                    child: Transform.translate(
                                                      offset: Offset(
                                                        0,
                                                        -_purr.value * 30,
                                                      ),
                                                      child: Transform.scale(
                                                        scale:
                                                            1 +
                                                            math.sin(
                                                                  _purr.value *
                                                                      math.pi *
                                                                      4,
                                                                ) *
                                                                .12,
                                                        child: const Text(
                                                          '♥\nprrr…',
                                                          textAlign:
                                                              TextAlign.center,
                                                          style: TextStyle(
                                                            fontSize: 22,
                                                            height: 1.1,
                                                            color: Color(
                                                              0xffdb759b,
                                                            ),
                                                            fontWeight:
                                                                FontWeight.w800,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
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
                            },
                          ),
                        ),
                      if (litter) ...[
                        Positioned(
                          bottom: 9,
                          left: width / 2 - catSize * .39,
                          child: IgnorePointer(
                            child: CustomPaint(
                              size: Size(catSize * .78, 54),
                              painter: _LitterTray(true),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 40,
                          left: width / 2 - catSize * .35,
                          child: IgnorePointer(
                            child: AnimatedBuilder(
                              animation: _life,
                              builder: (context, _) => CustomPaint(
                                size: Size(catSize * .7, 50),
                                painter: _SandSparkles(_life.value),
                              ),
                            ),
                          ),
                        ),
                      ],
                      if (meal) ...[
                        Positioned(
                          bottom: 9,
                          left: width / 2 - catSize * .33,
                          child: IgnorePointer(
                            child: CustomPaint(
                              size: Size(catSize * .66, 44),
                              painter: _FoodBowl(),
                            ),
                          ),
                        ),
                        if (hungry == null)
                          Positioned(
                            bottom: catSize * .87,
                            left: width * .25,
                            width: width * .5,
                            child: IgnorePointer(
                              child: AnimatedBuilder(
                                animation: _life,
                                builder: (context, _) => Transform.translate(
                                  offset: Offset(
                                    0,
                                    math.sin(_life.value * math.pi * 6) * 3,
                                  ),
                                  child: const Text(
                                    'ñam ñam ñam',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 16,
                                      color: Color(0xff785442),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                      if (churu)
                        Positioned(
                          bottom: catSize * .9,
                          left: width * .4,
                          child: IgnorePointer(
                            child: AnimatedBuilder(
                              animation: _life,
                              builder: (context, _) => Opacity(
                                opacity: math.sin(_life.value * math.pi).abs(),
                                child: Transform.translate(
                                  offset: Offset(
                                    maruTurn ? -width * .15 : width * .15,
                                    -_life.value * 20,
                                  ),
                                  child: const Text(
                                    '♡  ♡',
                                    style: TextStyle(
                                      color: Color(0xffdb8eaa),
                                      fontSize: 22,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (yarn)
                        Positioned(
                          bottom: 21,
                          left: width * .4,
                          child: AnimatedBuilder(
                            animation: _life,
                            builder: (context, _) => Transform.translate(
                              offset: Offset(
                                math.sin(_life.value * math.pi * 2) *
                                    width *
                                    .14,
                                0,
                              ),
                              child: Transform.rotate(
                                angle: _life.value * math.pi * 4,
                                child: const Text(
                                  '🧶',
                                  style: TextStyle(fontSize: 29),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (widget.itemsEditor != null)
                        Positioned.fill(
                          child: widget.itemsEditor!({
                            if (decor.wall != 'none') DecorSlot.wall: pictureAt,
                            if (decor.corner != 'none')
                              DecorSlot.corner: cornerAt,
                          }),
                        )
                      else if (decorating)
                        for (final (slot, at) in [
                          (
                            DecorSlot.window,
                            Offset(14 + windowWidth / 2, 16 + windowHeight / 2),
                          ),
                          (DecorSlot.wall, pictureAt.center),
                          (DecorSlot.corner, cornerAt.center),
                          (DecorSlot.palette, Offset(34, height * .55)),
                          (
                            DecorSlot.seat,
                            Offset(5 + catSize / 2, height - 30),
                          ),
                          (DecorSlot.rug, Offset(width / 2, height - 26)),
                        ])
                          Positioned(
                            left: at.dx - DecorHotspot.size / 2,
                            top: at.dy - DecorHotspot.size / 2,
                            child: DecorHotspot(
                              slot: slot,
                              selected: slot == widget.decorSlot,
                              onTap: widget.onDecorSlot!,
                            ),
                          ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 7),
              Text(
                widget.itemsEditor != null
                    ? 'Arrastra los objetos para ordenarlos'
                    : decorating
                    ? 'Toca un objeto de la sala para cambiarlo'
                    : hungry == null
                    ? 'Tócalos para darles cariño · mantén presionado y arrastra para moverlos'
                    : 'Toca a $hungryName para abrir su bandeja de comida',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Color(0xff495c52)),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _RoomThought extends StatelessWidget {
  final String text;
  final double width;
  final Color color;
  const _RoomThought({
    required this.text,
    required this.width,
    required this.color,
  });
  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: AnimatedSwitcher(
      duration: const Duration(milliseconds: 600),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: .9, end: 1).animate(animation),
          child: child,
        ),
      ),
      child: Column(
        key: ValueKey(text),
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x15000000),
                  blurRadius: 8,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                height: 1.3,
                fontWeight: FontWeight.w600,
                color: Color(0xff48574c),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 20),
              child: Text('●  •', style: TextStyle(color: color, fontSize: 13)),
            ),
          ),
        ],
      ),
    ),
  );
}

class _RoomBackdrop extends CustomPainter {
  final HouseLight light;
  final double windowWidth;
  final double windowHeight;
  final double doorWidth;
  final double doorTop;
  final bool hasDoor, hasWindow;
  final RoomDecor decor;
  final double catSize;

  _RoomBackdrop(
    this.light, {
    required this.windowWidth,
    required this.windowHeight,
    required this.doorWidth,
    required this.doorTop,
    required this.hasDoor,
    required this.hasWindow,
    required this.decor,
    required this.catSize,
  });

  @override
  void paint(Canvas c, Size s) {
    c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            decorWall(light.wallTop, decor.palette),
            decorWall(light.wallBottom, decor.palette),
          ],
        ).createShader(Offset.zero & s),
    );

    paintWallpaper(
      c,
      Rect.fromLTWH(0, 0, s.width, s.height * .62),
      decor.paper,
      decorAccent(decor.palette),
      night: light.night,
    );

    // Subtle dado rail / wall wainscoting shadow line so walls feel cozy.
    final railY = s.height * .62;
    c.drawLine(
      Offset(0, railY),
      Offset(hasDoor ? s.width - doorWidth - 14 : s.width, railY),
      Paint()
        ..color = light
            .tint(const Color(0xffd7c2aa), const Color(0xff544f68))
            .withValues(alpha: .42)
        ..strokeWidth = 1.5,
    );

    // Floor surface + planks + rug.
    final floorTop = s.height - 38;
    final p = Paint()..color = light.floor;
    c.drawRect(Rect.fromLTWH(0, floorTop, s.width, 38), p);
    p
      ..color = const Color(0xffcda984).withValues(alpha: .35)
      ..strokeWidth = 1;
    for (var x = 0.0; x < s.width; x += 60) {
      c.drawLine(Offset(x, floorTop), Offset(x - 15, s.height), p);
    }
    paintHouseFloor(
      c,
      Rect.fromLTRB(0, floorTop, s.width, s.height),
      decor.floor,
      decorAccent(decor.palette),
      night: light.night,
    );

    // Architectural baseboard (zócalo) along the wall-floor seam.
    final baseboardColor = light.tint(
      const Color(0xffcfb393),
      const Color(0xff5a4946),
      const Color(0xffcca383),
    );
    final baseboardTop = floorTop - 9;
    final leftStop = hasDoor ? s.width - doorWidth - 14 : s.width;
    // Panelled lower wall: the door's frame, window and baseboard share it.
    final panel = Paint()
      ..color = baseboardColor.withValues(alpha: .4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    final count = math.max(2, (leftStop / 78).round());
    final step = leftStop / count;
    for (var i = 0; i < count; i++) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            i * step + 8,
            railY + 9,
            (i + 1) * step - 8,
            baseboardTop - 8,
          ),
          const Radius.circular(4),
        ),
        panel,
      );
    }
    c.drawRect(
      Rect.fromLTWH(0, baseboardTop, leftStop, 9),
      Paint()..color = baseboardColor,
    );
    c.drawLine(
      Offset(0, baseboardTop),
      Offset(leftStop, baseboardTop),
      Paint()
        ..color = Colors.white.withValues(alpha: .22 * light.daylight + .05)
        ..strokeWidth = 1.2,
    );
    if (hasDoor && s.width - 14 < s.width) {
      c.drawRect(
        Rect.fromLTWH(s.width - 14, baseboardTop, 14, 9),
        Paint()..color = baseboardColor,
      );
    }

    final accent = decorAccent(decor.palette);
    if (hasDoor) {
      // Doormat, in perspective, so the door stands on this floor.
      final left = s.width - 14 - doorWidth;
      final mat = Path()
        ..moveTo(left + 6, floorTop + 3)
        ..lineTo(left + doorWidth - 6, floorTop + 3)
        ..lineTo(left + doorWidth, floorTop + 15)
        ..lineTo(left, floorTop + 15)
        ..close();
      final matColor = Color.lerp(
        accent ?? const Color(0xffa9825f),
        const Color(0xff4a3a34),
        light.night * .35,
      )!;
      c.drawPath(mat, Paint()..color = matColor);
      c.drawLine(
        Offset(left + 8, floorTop + 9),
        Offset(left + doorWidth - 8, floorTop + 9),
        Paint()
          ..color = const Color(0x66fff4df)
          ..strokeWidth = 1.4,
      );
    }

    // Rug in front of the cats.
    paintRug(
      c,
      Rect.fromCenter(
        center: Offset(s.width / 2, s.height - 21),
        width: s.width * .75,
        height: 28,
      ),
      decor.rug,
      accent,
    );
    // The second seat goes where Lady waits (see ladyX in the room).
    for (final x in [
      5.0,
      hasDoor && s.width < 300
          ? s.width - 14 - doorWidth - catSize + 4
          : s.width - catSize - 5,
    ]) {
      paintSeat(
        c,
        Rect.fromLTWH(x, s.height - 10 - catSize * .3, catSize, catSize * .3),
        decor.seat,
        accent,
      );
    }

    // Gentle sunlight / moonlight beam cast onto wall & floor from window and door.
    final beamAlpha =
        light.daylight * .12 + light.warmth * .08 + light.night * .06;
    final beamColor = light
        .tint(
          const Color(0xfffff2c6),
          const Color(0xffb7cdf7),
          const Color(0xffffcca0),
        )
        .withValues(alpha: beamAlpha);
    final winBeam = Path()
      ..moveTo(14, 16 + windowHeight)
      ..lineTo(14 + windowWidth, 16 + windowHeight)
      ..lineTo(14 + windowWidth + 28, s.height - 16)
      ..lineTo(4, s.height - 16)
      ..close();
    if (hasWindow) c.drawPath(winBeam, Paint()..color = beamColor);

    if (hasDoor) {
      final doorLeft = s.width - 14 - doorWidth;
      final doorBeam = Path()
        ..moveTo(doorLeft + 10, floorTop)
        ..lineTo(doorLeft + doorWidth - 10, floorTop)
        ..lineTo(doorLeft + doorWidth + 8, s.height)
        ..lineTo(doorLeft - 24, s.height)
        ..close();
      c.drawPath(doorBeam, Paint()..color = beamColor);
    }
  }

  @override
  bool shouldRepaint(covariant _RoomBackdrop oldDelegate) =>
      oldDelegate.light != light ||
      oldDelegate.windowWidth != windowWidth ||
      oldDelegate.windowHeight != windowHeight ||
      oldDelegate.doorWidth != doorWidth ||
      oldDelegate.doorTop != doorTop ||
      oldDelegate.hasDoor != hasDoor ||
      oldDelegate.hasWindow != hasWindow ||
      oldDelegate.decor != decor ||
      oldDelegate.catSize != catSize;
}

/// The window of any room of the house: the same sky, hour and landscape that
/// the living room shows. Its glass only moves while it is on screen.
class HouseWindowView extends StatefulWidget {
  const HouseWindowView({
    super.key,
    required this.light,
    this.weather,
    this.scene = 0,
  });
  final HouseLight light;
  final PatioWeather? weather;
  final int scene;
  @override
  State<HouseWindowView> createState() => _HouseWindowViewState();
}

class _HouseWindowViewState extends State<HouseWindowView>
    with TickerProviderStateMixin {
  late final _life = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 6200),
  );
  late final _clouds = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 90),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _life.stop();
      _clouds.stop();
    } else if (!_life.isAnimating) {
      _life.repeat();
      _clouds.repeat();
    }
  }

  @override
  void dispose() {
    _life.dispose();
    _clouds.dispose();
    super.dispose();
  }

  /// The landscape chosen in the living room, also when it was picked there
  /// as a decoration.
  WindowScene get scene {
    final chosen = CatCareScope.maybeOf(
      context,
    )?.decor(HouseRoom.living).window;
    return WindowScene.values.where((s) => s.name == chosen).firstOrNull ??
        WindowScene.values[widget.scene % WindowScene.values.length];
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: Listenable.merge([_life, _clouds, ?widget.weather]),
          builder: (context, _) => CustomPaint(
            size: Size.infinite,
            painter: WindowLandscape(
              _life.value,
              _clouds.value,
              widget.light,
              reduced: MediaQuery.disableAnimationsOf(context),
              scene: scene,
              conditions: widget.weather?.conditions,
            ),
          ),
        ),
      ),
    ),
  );
}

class WindowLandscape extends CustomPainter {
  final double t;
  final double cloudPhase;
  final HouseLight light;
  final bool reduced;
  final WindowScene scene;
  final PatioConditions? conditions;

  WindowLandscape(
    this.t,
    this.cloudPhase,
    this.light, {
    required this.reduced,
    required this.scene,
    this.conditions,
  });

  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.clipRect(Offset.zero & s);
    final sky = conditions?.sky ?? PatioSky.clear;
    final wet = sky == PatioSky.rain || sky == PatioSky.storm;
    final storm = sky == PatioSky.storm;
    final cloudy = sky != PatioSky.clear;
    final haze = conditions?.code == 1
        ? .15
        : conditions?.code == 2
        ? .25
        : storm
        ? .55
        : .38;
    final top = cloudy
        ? Color.lerp(
            light.skyTop,
            storm ? const Color(0xff384657) : const Color(0xff6c7f8b),
            haze,
          )!
        : light.skyTop;
    final bottom = cloudy
        ? Color.lerp(
            light.skyBottom,
            storm ? const Color(0xff5b6a7a) : const Color(0xffa7b9c2),
            haze * .7,
          )!
        : light.skyBottom;

    c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ).createShader(Offset.zero & s),
    );

    if (storm && !reduced) {
      final flash = math.max(0.0, (math.sin(t * math.pi * 4 - .4) - .90) / .10);
      if (flash > 0) {
        c.drawRect(
          Offset.zero & s,
          Paint()
            ..color = const Color(0xffdbe9ff).withValues(alpha: flash * .32),
        );
      }
    }

    // Night stars + occasional shooting star.
    if (light.night > .03) {
      for (var n = 0; n < 13; n++) {
        final star = Offset(
          s.width * (.08 + ((n * 37) % 86) / 100),
          s.height * (.07 + ((n * 19) % 44) / 100),
        );
        final phase = n * 2.399;
        final shimmer =
            .5 +
            .5 *
                (.65 * math.sin(t * math.pi * 2 * (1 + n % 3) + phase) +
                    .35 *
                        math.sin(t * math.pi * 2 * (3 + n % 2) + phase * 1.7));
        final brightness = n % 3 == 0 ? .72 : .3 + .7 * shimmer;
        final alpha = light.night * brightness * (cloudy ? .2 : 1.0);
        final radius = (n.isEven ? 1.1 : .7) * (.85 + brightness * .3);
        c.drawCircle(
          star,
          radius * 2.8,
          Paint()
            ..color = const Color(0xffc7dcff).withValues(alpha: alpha * .1),
        );
        c.drawCircle(
          star,
          radius,
          Paint()..color = const Color(0xfffff0ce).withValues(alpha: alpha),
        );
        if (n % 3 != 0 && n.isEven && !cloudy) {
          final ray = radius * 2;
          final sparkle = Paint()
            ..color = const Color(0xffeef5ff).withValues(
              alpha: light.night * ((brightness - .65) / .35).clamp(0.0, 1.0),
            )
            ..strokeWidth = .6;
          c.drawLine(star - Offset(ray, 0), star + Offset(ray, 0), sparkle);
          c.drawLine(star - Offset(0, ray), star + Offset(0, ray), sparkle);
        }
      }
      if (!reduced && !cloudy && t > .22 && t < .50) {
        final sp = (t - .22) / .28;
        final sx = s.width * (.16 + sp * .44);
        final sy = s.height * (.10 + sp * .18);
        final fade = math.sin(sp * math.pi);
        c.drawLine(
          Offset(sx - s.width * .12, sy - s.height * .05),
          Offset(sx, sy),
          Paint()
            ..color = const Color(
              0xfffff4cf,
            ).withValues(alpha: light.night * fade * .85)
            ..strokeWidth = 1.2
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    // Sun + Crescent Moon.
    final orb = Offset(s.width * .74, s.height * (.21 + light.warmth * .12));
    if (light.daylight > .02) {
      c.drawCircle(
        orb,
        s.width * .17,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(
                0xffffdf8c,
              ).withValues(alpha: light.daylight * (cloudy ? .14 : .32)),
              Colors.transparent,
            ],
          ).createShader(Rect.fromCircle(center: orb, radius: s.width * .17)),
      );
      c.drawCircle(
        orb,
        s.width * .085,
        Paint()
          ..color = Color.lerp(
            const Color(0xffffd783),
            const Color(0xffffb16c),
            light.warmth * .65,
          )!.withValues(alpha: light.daylight * (cloudy ? .42 : 1)),
      );
    }
    if (light.night > .02) {
      final moonOrb = Offset(s.width * .74, s.height * .23);
      c.drawPath(
        Path.combine(
          PathOperation.difference,
          Path()
            ..addOval(Rect.fromCircle(center: moonOrb, radius: s.width * .09)),
          Path()..addOval(
            Rect.fromCircle(
              center: moonOrb + Offset(s.width * .035, -s.width * .026),
              radius: s.width * .085,
            ),
          ),
        ),
        Paint()
          ..color = const Color(
            0xfff9eed6,
          ).withValues(alpha: light.night * (cloudy ? .5 : 1)),
      );
    }

    // Drifting clouds modulated by day/night/cloudy weather.
    final cloudAlphaBase = cloudy ? .86 : .78;
    final cloudTint = Color.lerp(
      light.tint(Colors.white, const Color(0xff778099)),
      const Color(0xffffccb2),
      light.warmth * .35,
    )!;
    final cloudCount = cloudy ? 6 : 4;
    for (var n = 0; n < cloudCount; n++) {
      final phase = ((reduced ? 0.3 : cloudPhase * 2.5) + n / cloudCount) % 1;
      final fadeIn = (phase / .16).clamp(0.0, 1.0);
      final fadeOut = ((1 - phase) / .22).clamp(0.0, 1.0);
      final cloud = Paint()
        ..color = cloudTint.withValues(
          alpha:
              cloudAlphaBase *
              fadeIn *
              fadeOut *
              (cloudy ? .85 : (light.daylight * .88 + .15)),
        );
      final x = s.width * (-.24 + phase * 1.48);
      final y = s.height * (.14 + (n % 3) * .12);
      final radius = s.width * (n.isEven ? .068 : .088);
      c.drawOval(
        Rect.fromCenter(
          center: Offset(x, y),
          width: radius * 4.3,
          height: radius * 1.6,
        ),
        cloud,
      );
      c.drawCircle(
        Offset(x - radius * .7, y - radius * .35),
        radius * .8,
        cloud,
      );
      c.drawCircle(Offset(x + radius * .35, y - radius * .55), radius, cloud);
    }

    // Scene-specific foreground landscape so the window is never static.
    switch (scene) {
      case WindowScene.hills:
        _paintHillsScene(c, s);
      case WindowScene.bay:
        _paintBayScene(c, s);
      case WindowScene.rooftops:
        _paintRooftopsScene(c, s);
      case WindowScene.lake:
        _paintLakeScene(c, s);
    }

    // Fog banks inside the window.
    if (sky == PatioSky.fog) {
      for (var band = 0; band < 2; band++) {
        final drift = ((cloudPhase * 4 + t * .25 + band * .5) % 1.4) - .2;
        c.drawOval(
          Rect.fromCenter(
            center: Offset(s.width * drift, s.height * (.52 + band * .2)),
            width: s.width * 1.15,
            height: s.height * .24,
          ),
          Paint()
            ..color = light
                .tint(const Color(0xffdce9ec), const Color(0xff72828d))
                .withValues(alpha: .46),
        );
      }
    }

    // Distant Santa sleigh silhouette gliding across night/dusk skies.
    if (isChristmasSeason && light.night > .18 && !storm) {
      final glide = reduced ? .52 : ((cloudPhase * 3.5 + .15) % 1.3 - .15);
      final sx = s.width * glide;
      final sy = s.height * (.24 + math.sin(glide * math.pi * 2) * .04);
      final alpha = (light.night * .85).clamp(0.0, 0.88);
      final trailPaint = Paint()
        ..color = const Color(0xffffe999).withValues(alpha: alpha * .42);
      for (var d = 1; d <= 3; d++) {
        c.drawCircle(Offset(sx - 6 - d * 4.5, sy + d * 0.6), 1.0, trailPaint);
      }
      final sleighColor = light
          .tint(const Color(0xff4a3958), const Color(0xff1e2438))
          .withValues(alpha: alpha);
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(sx, sy), width: 11, height: 4.5),
          const Radius.circular(1.5),
        ),
        Paint()..color = sleighColor,
      );
      c.drawLine(
        Offset(sx + 5, sy),
        Offset(sx + 13, sy - 1.5),
        Paint()
          ..color = const Color(0xfff5d77f).withValues(alpha: alpha * .65)
          ..strokeWidth = .7,
      );
      c.drawCircle(
        Offset(sx + 13, sy - 1.5),
        1.6,
        Paint()..color = sleighColor,
      );
      // Rudolph's warm red beacon nose.
      c.drawCircle(
        Offset(sx + 15.2, sy - 1.8),
        1.25,
        Paint()..color = const Color(0xffff585e).withValues(alpha: alpha),
      );
    }

    // Subtle festive winter snow sparkles outside the window + heavy snow/rain.
    if (isChristmasSeason && !wet && sky != PatioSky.snow) {
      for (var i = 0; i < 8; i++) {
        final fx =
            s.width * (((i * 23 / 100) + (reduced ? 0 : t * .18)) % 1.04 - .02);
        final fy =
            s.height * (((i * 31 / 100) + (reduced ? 0 : t * .42)) % 1.0);
        c.drawCircle(
          Offset(fx, fy),
          i.isEven ? 1.15 : .85,
          Paint()
            ..color = Colors.white.withValues(alpha: .42 + light.night * .22),
        );
      }
    }

    // Rain / snow streaks + sliding raindrops on the window glass.
    if (wet || sky == PatioSky.snow) {
      final count = wet ? (storm ? 22 : 16) : 14;
      for (var i = 0; i < count; i++) {
        final x =
            s.width * (((i * 29 / 100) + (reduced ? 0 : t * .35)) % 1.1 - .05);
        final y =
            s.height *
            (((i * 37 / 100) + (reduced ? 0 : t * (wet ? 2 : .65))) % 1.0);
        final p = Paint()
          ..color = const Color(0xffdcf2f7).withValues(alpha: wet ? .6 : .85)
          ..strokeWidth = wet ? 1.1 : 1.0;
        if (wet) {
          c.drawLine(Offset(x, y), Offset(x - 2.5, y + 6), p);
        } else {
          c.drawCircle(Offset(x, y), 1.4, p);
        }
      }
      if (wet && !reduced) {
        for (var d = 0; d < 4; d++) {
          final dy = s.height * (((t + d * .27) % 1) * .9);
          final dx = s.width * (.18 + d * .22);
          c.drawCircle(
            Offset(dx, dy),
            1.4,
            Paint()..color = Colors.white.withValues(alpha: .55),
          );
        }
      }
    }

    // Ambient floating fireflies at night or birds during bright day.
    if (!reduced) {
      if (light.daylight > .55 && !wet && sky != PatioSky.snow) {
        final bx = s.width * (((cloudPhase * 5) % 1.3) - .15);
        final by = s.height * (.34 + math.sin(t * math.pi * 2) * .04);
        final flap = math.sin(t * math.pi * 6) * 2.2;
        final bird = Paint()
          ..color = light.tint(const Color(0xff425d56), const Color(0xff233349))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1;
        c.drawPath(
          Path()
            ..moveTo(bx - 4, by - flap)
            ..quadraticBezierTo(bx - 2, by - 3, bx, by)
            ..quadraticBezierTo(bx + 2, by - 3, bx + 4, by - flap),
          bird,
        );
      }
      final mote = Paint();
      for (var i = 0; i < 5; i++) {
        final phase = (t + i * .19) % 1;
        final sway = math.sin(phase * math.pi * 2 + i);
        final at = Offset(
          s.width * (.16 + i * .16) + sway * 3,
          s.height * (.88 - phase * .32),
        );
        mote.color = light
            .tint(const Color(0xfffcf1bb), const Color(0xffc8f2af))
            .withValues(
              alpha: math.sin(phase * math.pi) * (.35 + light.night * .38),
            );
        c.drawCircle(at, i.isEven ? 1.4 : .9, mote);
      }
    }

    final frame = Paint()
      ..color = const Color(0xfff6eee2)
      ..strokeWidth = 3;
    // Frosty corner highlights & delicate pine garland along the window top frame.
    if (isChristmasSeason) {
      for (final cx in [0.0, s.width]) {
        c.drawCircle(
          Offset(cx, 0),
          s.width * .11,
          Paint()..color = Colors.white.withValues(alpha: .22),
        );
      }
      final panePine = Paint()
        ..color = const Color(0xff266647).withValues(alpha: .85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round;
      c.drawPath(
        Path()
          ..moveTo(0, 2)
          ..quadraticBezierTo(s.width * .25, 11, s.width * .5, 2)
          ..quadraticBezierTo(s.width * .75, 11, s.width, 2),
        panePine,
      );
      const paneBulbs = [
        Color(0xffffe278),
        Color(0xffe9535c),
        Color(0xff77dcff),
        Color(0xff8fe69a),
      ];
      for (var i = 0; i < 6; i++) {
        final bx = s.width * (.12 + i * .152);
        final by = 5.5 + (i % 2) * 2.5;
        c.drawCircle(Offset(bx, by), 1.5, Paint()..color = paneBulbs[i % 4]);
      }
    }
    c.drawLine(Offset(s.width / 2, 0), Offset(s.width / 2, s.height), frame);
    c.drawLine(
      Offset(0, s.height * .48),
      Offset(s.width, s.height * .48),
      frame,
    );
    c.restore();
  }

  void _paintHillsScene(Canvas c, Size s) {
    c.drawPath(
      Path()
        ..moveTo(0, s.height * .65)
        ..quadraticBezierTo(
          s.width * .4,
          s.height * .25,
          s.width,
          s.height * .7,
        )
        ..lineTo(s.width, s.height)
        ..lineTo(0, s.height)
        ..close(),
      Paint()
        ..color = light.tint(const Color(0xff81b99a), const Color(0xff35465e)),
    );
    for (var n = 0; n < 5; n++) {
      final dx = s.width * n / 4;
      c.drawPath(
        Path()
          ..moveTo(dx, s.height * .43)
          ..lineTo(dx - 9, s.height * .83)
          ..lineTo(dx + 9, s.height * .83)
          ..close(),
        Paint()
          ..color = light.tint(
            const Color(0xff39765b),
            const Color(0xff253349),
          ),
      );
      if (isChristmasSeason || conditions?.sky == PatioSky.snow) {
        // Frosty snow tip on each pine.
        c.drawPath(
          Path()
            ..moveTo(dx, s.height * .43)
            ..lineTo(dx - 3.6, s.height * .57)
            ..lineTo(dx + 3.6, s.height * .57)
            ..close(),
          Paint()
            ..color = light.tint(
              const Color(0xfff5fbff),
              const Color(0xff9bb3cc),
            ),
        );
      }
      if (n == 2 && isChristmasSeason) {
        // Lit Christmas pine tree in the center of the hill!
        c.drawCircle(
          Offset(dx, s.height * .41),
          1.8,
          Paint()..color = const Color(0xffffe278),
        );
        for (var b = 0; b < 3; b++) {
          final color = b == 0
              ? const Color(0xffff6f78)
              : b == 1
              ? const Color(0xffffe278)
              : const Color(0xff88e6ff);
          c.drawCircle(
            Offset(dx + (b - 1) * 2.8, s.height * (.56 + b * .07)),
            1.2,
            Paint()..color = color,
          );
        }
      }
    }
  }

  void _paintBayScene(Canvas c, Size s) {
    final seaTop = s.height * .60;
    c.drawRect(
      Rect.fromLTWH(0, seaTop, s.width, s.height - seaTop),
      Paint()
        ..color = light.tint(
          const Color(0xff4c97b8),
          const Color(0xff1e3554),
          const Color(0xff806d8c),
        ),
    );
    // Shimmering water ripples.
    for (var i = 0; i < 4; i++) {
      final rx = s.width * (.68 + math.sin(t * math.pi * 2 + i) * .04);
      final ry = s.height * (.67 + i * .07);
      c.drawLine(
        Offset(rx - 7 + i, ry),
        Offset(rx + 7 - i, ry),
        Paint()
          ..color =
              (light.night > .5
                      ? const Color(0xffffefd0)
                      : const Color(0xffffe6a6))
                  .withValues(alpha: .45)
          ..strokeWidth = 1.2,
      );
    }
    // Peninsula & lighthouse on left.
    c.drawPath(
      Path()
        ..moveTo(0, s.height * .68)
        ..quadraticBezierTo(
          s.width * .24,
          s.height * .56,
          s.width * .36,
          s.height * .76,
        )
        ..lineTo(0, s.height * .76)
        ..close(),
      Paint()
        ..color = light.tint(const Color(0xff6da37b), const Color(0xff283c47)),
    );
    c.drawRect(
      Rect.fromLTWH(s.width * .18, s.height * .39, 5, s.height * .23),
      Paint()..color = const Color(0xfff5ede2),
    );
    c.drawRect(
      Rect.fromLTWH(s.width * .18, s.height * .46, 5, s.height * .05),
      Paint()..color = const Color(0xffd66863),
    );
    if (light.night > .25) {
      final sweep = reduced ? 0.0 : math.sin(t * math.pi * 2) * .12;
      c.drawPath(
        Path()
          ..moveTo(s.width * .21, s.height * .40)
          ..lineTo(s.width * .85, s.height * (.32 + sweep))
          ..lineTo(s.width * .85, s.height * (.48 + sweep))
          ..close(),
        Paint()
          ..color = const Color(
            0xfffff2b3,
          ).withValues(alpha: light.night * .22),
      );
    }
    // Tiny sailboat gliding on the bay.
    final boatX =
        s.width * (reduced ? .52 : ((cloudPhase * 4 + .3) % 1.2 - .1));
    final boatY = s.height * .69;
    c.drawPath(
      Path()
        ..moveTo(boatX - 7, boatY)
        ..lineTo(boatX + 7, boatY)
        ..lineTo(boatX + 4, boatY + 4)
        ..lineTo(boatX - 4, boatY + 4)
        ..close(),
      Paint()..color = const Color(0xff8e5a3e),
    );
    c.drawPath(
      Path()
        ..moveTo(boatX, boatY - 9)
        ..lineTo(boatX + 6, boatY - 1)
        ..lineTo(boatX, boatY - 1)
        ..close(),
      Paint()..color = Colors.white.withValues(alpha: .9),
    );
  }

  void _paintRooftopsScene(Canvas c, Size s) {
    c.drawPath(
      Path()
        ..moveTo(0, s.height * .66)
        ..quadraticBezierTo(
          s.width * .5,
          s.height * .50,
          s.width,
          s.height * .64,
        )
        ..lineTo(s.width, s.height)
        ..lineTo(0, s.height)
        ..close(),
      Paint()
        ..color = light.tint(const Color(0xff92b99f), const Color(0xff2c384e)),
    );
    final houses = [
      (0.06, 0.28, 0.54, const Color(0xffcf7f72)),
      (0.32, 0.34, 0.48, const Color(0xff84a59d)),
      (0.64, 0.30, 0.52, const Color(0xffd7a86e)),
    ];
    for (final (hx, hw, hy, roof) in houses) {
      final left = s.width * hx;
      final w = s.width * hw;
      final top = s.height * hy;
      c.drawRect(
        Rect.fromLTWH(left + 2, top + 10, w - 4, s.height - top),
        Paint()
          ..color = light.tint(
            const Color(0xffe9dfd2),
            const Color(0xff384056),
          ),
      );
      c.drawPath(
        Path()
          ..moveTo(left, top + 11)
          ..lineTo(left + w / 2, top)
          ..lineTo(left + w, top + 11)
          ..close(),
        Paint()..color = light.tint(roof, const Color(0xff4e4359)),
      );
      if (isChristmasSeason) {
        // Fresh Christmas snow trim along rooftops.
        c.drawPath(
          Path()
            ..moveTo(left - .5, top + 11)
            ..lineTo(left + w / 2, top)
            ..lineTo(left + w + .5, top + 11)
            ..quadraticBezierTo(left + w / 2, top + 6, left - .5, top + 11)
            ..close(),
          Paint()
            ..color = light.tint(
              const Color(0xfff5fbff),
              const Color(0xffa7bdd4),
            ),
        );
      }
      // Warm attic window glows at night.
      c.drawRect(
        Rect.fromCenter(
          center: Offset(left + w / 2, top + 20),
          width: w * .26,
          height: w * .26,
        ),
        Paint()
          ..color = light.night > .3
              ? const Color(0xffffdf85)
              : light.tint(const Color(0xff9fc4d1), const Color(0xff52607a)),
      );
    }
  }

  void _paintLakeScene(Canvas c, Size s) {
    // Snow-capped twin mountain peaks.
    for (final (px, py) in [
      (s.width * .30, s.height * .32),
      (s.width * .72, s.height * .28),
    ]) {
      c.drawPath(
        Path()
          ..moveTo(px - s.width * .32, s.height * .66)
          ..lineTo(px, py)
          ..lineTo(px + s.width * .32, s.height * .66)
          ..close(),
        Paint()
          ..color = light.tint(
            const Color(0xff7293a6),
            const Color(0xff2c3a54),
          ),
      );
      c.drawPath(
        Path()
          ..moveTo(px - s.width * .09, py + s.height * .10)
          ..lineTo(px, py)
          ..lineTo(px + s.width * .09, py + s.height * .10)
          ..close(),
        Paint()
          ..color = light.tint(
            const Color(0xfff7faff),
            const Color(0xff99afc7),
          ),
      );
    }
    // Calm alpine lake below.
    c.drawRect(
      Rect.fromLTWH(0, s.height * .65, s.width, s.height * .35),
      Paint()
        ..color = light.tint(const Color(0xff67b4c9), const Color(0xff223d59)),
    );
    c.drawPath(
      Path()
        ..moveTo(0, s.height * .82)
        ..quadraticBezierTo(
          s.width * .3,
          s.height * .76,
          s.width * .55,
          s.height * .88,
        )
        ..lineTo(0, s.height)
        ..close(),
      Paint()
        ..color = light.tint(const Color(0xff6ba478), const Color(0xff25453d)),
    );
  }

  @override
  bool shouldRepaint(covariant WindowLandscape old) =>
      old.t != t ||
      old.cloudPhase != cloudPhase ||
      old.light != light ||
      old.reduced != reduced ||
      old.scene != scene ||
      old.conditions != conditions;
}

class _LitterTray extends CustomPainter {
  final bool front;
  _LitterTray(this.front);
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = front ? const Color(0xffa78abc) : const Color(0xffbea5cc);
    final rect = front
        ? Rect.fromLTWH(0, 29, s.width, 25)
        : Rect.fromLTWH(0, 8, s.width, 43);
    c.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(12)), p);
    if (!front) {
      c.drawOval(
        Rect.fromLTWH(5, 5, s.width - 10, 30),
        Paint()..color = const Color(0xffe3ca9c),
      );
      for (var n = 0; n < 12; n++) {
        c.drawCircle(
          Offset(10 + n * (s.width - 20) / 12, 17 + (n % 3) * 4),
          1,
          Paint()..color = const Color(0xffb79970),
        );
      }
    } else {
      c.drawLine(
        Offset(8, 31),
        Offset(s.width - 8, 31),
        Paint()
          ..color = const Color(0xffdac3e4)
          ..strokeWidth = 3,
      );
      c.drawOval(
        Rect.fromCenter(center: Offset(s.width / 2, 42), width: 13, height: 7),
        Paint()..color = const Color(0xffe4d1ed),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LitterTray old) => old.front != front;
}

class _FloorShadows extends CustomPainter {
  final double catSize, t;
  final _RoomMoment moment;
  final bool maruTurn;
  final double ladyX;
  _FloorShadows(this.catSize, this.moment, this.maruTurn, this.t, this.ladyX);
  @override
  void paint(Canvas canvas, Size size) {
    for (final cat in CatKind.values) {
      if ((moment == _RoomMoment.litter || moment == _RoomMoment.food) &&
          (cat == CatKind.maru) == maruTurn) {
        continue;
      }
      final actor = moment == _RoomMoment.thoughts ? catSize * .82 : catSize;
      final side = cat == CatKind.maru ? 1.0 : -1.0;
      final cuddle = moment == _RoomMoment.cuddle
          ? math.sin(t * math.pi) * 8 * side
          : 0.0;
      final x = (cat == CatKind.maru ? 5 : ladyX) + actor / 2 + cuddle;
      final jumping = moment == _RoomMoment.yarn
          ? math.sin(t * math.pi * 4).abs()
          : 0.0;
      final shadow = Paint()
        ..color = const Color(
          0xff72543e,
        ).withValues(alpha: .16 - jumping * .05);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, size.height - 15),
          width: actor * (.64 - jumping * .08),
          height: actor * .035,
        ),
        shadow,
      );
      if (jumping < .2) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(x - actor * .13, size.height - 16),
            width: actor * .2,
            height: 2,
          ),
          Paint()..color = const Color(0xff72543e).withValues(alpha: .12),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FloorShadows old) => true;
}

class _FoodBowl extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final bowl = Path()
      ..moveTo(3, 16)
      ..lineTo(size.width - 3, 16)
      ..quadraticBezierTo(size.width - 8, 42, size.width - 20, 42)
      ..lineTo(20, 42)
      ..quadraticBezierTo(8, 42, 3, 16)
      ..close();
    canvas.drawPath(bowl, Paint()..color = const Color(0xffdc999a));
    canvas.drawOval(
      Rect.fromLTWH(3, 6, size.width - 6, 22),
      Paint()..color = const Color(0xfff5d6bd),
    );
    canvas.drawOval(
      Rect.fromLTWH(9, 10, size.width - 18, 13),
      Paint()..color = const Color(0xffa77a52),
    );
    for (var n = 0; n < 14; n++) {
      canvas.drawCircle(
        Offset(13 + (n % 7) * (size.width - 26) / 7, 14 + (n ~/ 7) * 5),
        2.2,
        Paint()
          ..color = n.isEven
              ? const Color(0xffd9a969)
              : const Color(0xff795137),
      );
    }
    canvas.drawOval(
      Rect.fromCenter(center: Offset(size.width / 2, 34), width: 12, height: 6),
      Paint()..color = const Color(0xffffe3dc),
    );
  }

  @override
  bool shouldRepaint(covariant _FoodBowl oldDelegate) => false;
}

class _SandSparkles extends CustomPainter {
  final double t;
  _SandSparkles(this.t);
  @override
  void paint(Canvas c, Size s) {
    for (var n = 0; n < 8; n++) {
      final phase = (t * 4 + n / 8) % 1;
      c.drawCircle(
        Offset(
          s.width / 2 + (n.isEven ? -1 : 1) * phase * (15 + n * 3),
          s.height - phase * 35,
        ),
        1.4,
        Paint()..color = const Color(0xffb79970).withValues(alpha: 1 - phase),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SandSparkles old) => old.t != t;
}
