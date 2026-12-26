import 'paw_background.dart';
import 'dart:math' as math;
import 'dart:async';
import 'package:flutter/material.dart';
import 'app_state.dart';
import 'cat_character.dart';
import 'store.dart';
import 'game_audio.dart';
import 'audio_settings_panel.dart';
import 'cat_selector.dart';
import 'coin_badge.dart';
import 'cat_care_art.dart';
import 'bath_foam.dart';
import 'house_day_cycle.dart';
import 'card_media.dart';
import 'cat_bedroom.dart';
import 'care_space_art.dart';
import 'app_theme.dart';
import 'cat_room.dart';
import 'christmas_decor.dart';
import 'house_decor_art.dart';
import 'house_decor_tray.dart';
import 'house_items.dart';
import 'house_items_layer.dart';
import 'patio_screen.dart';
import 'sleeping_cat_notice.dart';
import 'patio_weather.dart';
import 'motion_accents.dart';
import 'wardrobe_studio.dart';

class CatCareScreen extends StatefulWidget {
  final GameStore store;
  final DateTime Function()? clock;
  final CatKind initialCat;
  final HouseRoom initialRoom;
  final bool startDecorating;
  final PatioWeather? weather;
  const CatCareScreen({
    super.key,
    required this.store,
    this.clock,
    this.initialCat = CatKind.maru,
    this.initialRoom = HouseRoom.food,
    this.startDecorating = false,
    this.weather,
  });
  @override
  State<CatCareScreen> createState() => _CatCareScreenState();
}

class _CatCareScreenState extends State<CatCareScreen>
    with TickerProviderStateMixin {
  late CatKind _cat = widget.initialCat;
  late HouseRoom _room = widget.initialRoom;
  late DecorSlot? _slot = widget.startDecorating ? DecorSlot.palette : null;
  final _tabsKey = GlobalKey();
  bool get _decorating => _slot != null;

  /// The object being arranged. Each room and each cat starts with none.
  final _pick = ValueNotifier<HousePick?>(null);
  HouseArranger get _arranger => HouseArranger(care, _room, _cat);
  Widget Function(Map<DecorSlot, Rect>)? get _itemsEditor =>
      _slot != DecorSlot.items
      ? null
      : (fixed) => HouseItemsEditor(
          key: ValueKey('arrange-${_room.name}-${_cat.name}'),
          arranger: _arranger,
          pick: _pick,
          fixed: fixed,
        );
  CatFood _food = CatFood.kibble;
  FeedingStyle _feedingStyle = FeedingStyle.bowl;
  bool _busy = false;
  late String _message = _roomMessage(widget.initialRoom);
  final _sceneKey = GlobalKey();
  late final AnimationController _action, _dress, _bathGlow;
  final _stageKey = GlobalKey();
  final _wardrobeStageKey = GlobalKey();
  CatOutfit? _previousOutfit;
  double _scrub = 0;
  double _rinse = 0;
  BathTool _tool = BathTool.soap;
  Offset? _hand;
  double _soapAngle = 0;
  final _foam = BathFoam();
  double _bathSize = 200;
  Duration? _lastWaterTick;
  bool _fridgeOpen = false;
  bool _bathFinishedDuringDrag = false;
  late final Timer _needsRefresh;
  Offset? _lastScrub;

  // Interactive 360° wardrobe turntable and real-time fitting-room state.
  late HouseRoom _lastHouseRoom = widget.initialRoom;
  double _wardrobeTurn = 0;
  WardrobeCategory _wardrobeCategory = WardrobeCategory.allClothes;
  bool _onlyOwnedFilter = false;
  final Map<CatKind, CatOutfit> _liveTryOutfits = {};
  final Map<CatKind, CatOutfit> _wardrobeBaseline = {};
  CatClothing? _liveTryItem;
  CatClothing? _selectedWardrobeItem;

  CatCare get care => widget.store.catCare;
  String get name => _cat == CatKind.maru ? 'Maru' : 'Lady';

  CatOutfit _displayedWardrobeOutfit(CatKind cat) =>
      _liveTryOutfits[cat] ?? care.outfit(cat);

  bool _hasUnsavedTrial(CatKind cat) {
    final preview = _liveTryOutfits[cat];
    if (preview == null) return false;
    final saved = care.outfit(cat);
    for (final slot in ClothingSlot.values) {
      final id = preview.at(slot);
      if (id != null && id != saved.at(slot)) {
        final item = clothingById(id);
        if (item != null && !care.ownsClothing(item)) return true;
      }
    }
    return false;
  }

  bool _hasPendingWardrobeChanges(CatKind cat) {
    final base = _wardrobeBaseline[cat];
    if (base != null && base != care.outfit(cat)) return true;
    return _hasUnsavedTrial(cat);
  }

  CatClothing? _initialSelectedFor(CatKind cat) {
    final current = care.outfit(cat);
    for (final slot in ClothingSlot.values) {
      final item = clothingById(current.at(slot));
      if (item != null) return item;
    }
    return null;
  }

  void _openWardrobe() {
    setState(() {
      if (_room != HouseRoom.wardrobe) {
        _lastHouseRoom = _room;
      }
      _room = HouseRoom.wardrobe;
      _fitSlot();
      _dress.reset();
      _hand = null;
      _lastWaterTick = null;
      _action.stop();
      _wardrobeTurn = 0;
      _liveTryOutfits.clear();
      _liveTryItem = null;
      for (final kind in CatKind.values) {
        _wardrobeBaseline[kind] = care.outfit(kind);
      }
      _selectedWardrobeItem = _initialSelectedFor(_cat);
      _message = 'Combina prendas y desliza sobre $name para girarlo en 360°.';
    });
  }

  String _roomMessage(HouseRoom room) => switch (room) {
    HouseRoom.living => 'Toca la puerta para salir al patio con ellos.',
    HouseRoom.food => 'Elige su comida o arrástrala hasta $name',
    HouseRoom.bath => 'Jabón para hacer espuma, regadera para enjuagar',
    HouseRoom.bedroom =>
      care.resting(_cat)
          ? '$name descansa: hambre y suciedad en pausa, incluso con la app cerrada.'
          : 'Apaga la luz para que $name descanse.',
    HouseRoom.wardrobe => '',
  };

  void _toggleDecor() {
    _pick.value = null;
    setState(() => _slot = _decorating ? null : roomSlots[_room]!.first);
  }

  void _pickSlot(DecorSlot slot) {
    _pick.value = null;
    setState(() => _slot = slot);
    // On short screens, bring the part being changed above the tray.
    final scene = _sceneKey.currentContext;
    if (scene == null) return;
    final low =
        slot == DecorSlot.seat ||
        slot == DecorSlot.corner ||
        slot == DecorSlot.rug;
    Scrollable.ensureVisible(
      scene,
      alignment: low ? 1 : 0,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  /// Keeps the chosen object when the next room also has it.
  void _fitSlot() {
    _pick.value = null;
    if (_slot != null && !roomSlots[_room]!.contains(_slot)) {
      _slot = roomSlots[_room]!.first;
    }
  }

  void _goTo(HouseRoom room) {
    if (_busy || room == _room) return;
    if (room == HouseRoom.wardrobe) {
      _openWardrobe();
      return;
    }
    setState(() {
      _room = room;
      _fitSlot();
      _dress.reset();
      _hand = null;
      _lastWaterTick = null;
      _wardrobeTurn = 0;
      _liveTryOutfits.clear();
      _liveTryItem = null;
      _syncBath();
      _message = _roomMessage(room);
    });
  }

  void _exitWardrobe() {
    setState(() {
      _room = _lastHouseRoom == HouseRoom.wardrobe
          ? HouseRoom.food
          : _lastHouseRoom;
      _fitSlot();
      _dress.reset();
      _wardrobeTurn = 0;
      _liveTryOutfits.clear();
      _liveTryItem = null;
      _selectedWardrobeItem = null;
      _syncBath();
      _message = _roomMessage(_room);
    });
  }

  Future<void> _onTapWardrobeItem(CatClothing item) async {
    _previousOutfit = _displayedWardrobeOutfit(_cat);
    if (care.ownsClothing(item)) {
      final existingTry = _liveTryOutfits[_cat];
      setState(() {
        _selectedWardrobeItem = item;
        if (existingTry != null && existingTry.at(item.slot) != null) {
          _liveTryOutfits[_cat] = existingTry.withItem(
            item.slot,
            care.outfit(_cat).at(item.slot) == item.id ? null : item.id,
          );
          if (_liveTryItem?.slot == item.slot) _liveTryItem = null;
        }
      });
      _animateDressing();
      await care.equip(_cat, item);
      if (mounted) {
        GameAudio.instance.play(GameSfx.kitten);
        final equipped = care.outfit(_cat).at(item.slot) == item.id;
        setState(() {
          _message = equipped
              ? '${item.name} equipada en $name.'
              : '${item.name} guardada en el armario.';
        });
      }
      return;
    }

    // Unowned item: immediately show live preview without altering ownership or coins.
    setState(() {
      _selectedWardrobeItem = item;
      final base = _liveTryOutfits[_cat] ?? care.outfit(_cat);
      final alreadyTrying = base.at(item.slot) == item.id;
      if (alreadyTrying) {
        _liveTryOutfits[_cat] = base.withItem(
          item.slot,
          care.outfit(_cat).at(item.slot),
        );
        if (_liveTryItem?.id == item.id) _liveTryItem = null;
        if (!_hasUnsavedTrial(_cat)) _liveTryOutfits.remove(_cat);
        _message = 'Quitaste la vista previa de ${item.name}.';
      } else {
        _liveTryOutfits[_cat] = base.withItem(item.slot, item.id);
        _liveTryItem = item;
        _message = item.casinoExclusive
            ? 'Probando ${item.name} en vivo · Exclusiva de Premios de Lucky Palace.'
            : 'Probando ${item.name} en vivo (${item.price} monedas).';
      }
    });
    _animateDressing();
  }

  /// Both cats wear what this one has on; the clothes are shared.
  Future<void> _matchBoth() async {
    final from = _cat,
        other = from == CatKind.maru ? CatKind.lady : CatKind.maru,
        outfit = care.outfit(from),
        before = care.outfit(other),
        trial = _liveTryOutfits[other],
        baseline = _wardrobeBaseline[other];
    await care.applyOutfit(other, outfit);
    if (!mounted) return;
    setState(() {
      _liveTryOutfits.remove(other);
      _wardrobeBaseline[other] = care.outfit(other);
      _message = '¡Maru y Lady combinan!';
    });
    GameAudio.instance.play(GameSfx.kitten);
    final undo = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        key: const ValueKey('wardrobe-matched'),
        scrollable: true,
        title: const Text('¡Combinados!', textAlign: TextAlign.center),
        content: Column(
          children: [
            FittedBox(
              child: Row(
                children: [
                  for (final cat in CatKind.values)
                    CatActor(
                      cat: cat,
                      size: 128,
                      showLabel: false,
                      active: true,
                      outfit: outfit,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Ahora los dos usan lo que llevaba ${from == CatKind.maru ? 'Maru' : 'Lady'}.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Deshacer'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('¡Qué lindos!'),
          ),
        ],
      ),
    );
    if (undo != true) return;
    await care.applyOutfit(other, before);
    if (!mounted) return;
    setState(() {
      if (baseline != null) _wardrobeBaseline[other] = baseline;
      if (trial != null) _liveTryOutfits[other] = trial;
      _message = 'Cada uno volvió a su ropa.';
    });
  }

  Future<void> _buySingleWardrobeItem(CatClothing item) async {
    if (item.casinoExclusive || care.ownsClothing(item)) return;
    if (widget.store.coins < item.price) {
      _warn(
        'Te faltan ${coinsText(item.price - widget.store.coins)} para ${item.name}.',
      );
      return;
    }
    final target = _cat;
    final bought = await widget.store.buyCatClothing(item);
    if (!mounted) return;
    if (!bought) {
      _warn('No pudimos completar la compra. Vuelve a intentar.');
      return;
    }
    _previousOutfit = _displayedWardrobeOutfit(target);
    setState(() {
      final preview = _liveTryOutfits[target];
      if (preview != null) {
        _liveTryOutfits[target] = preview.withItem(item.slot, item.id);
      }
      if (_liveTryItem?.id == item.id) _liveTryItem = null;
      if (!_hasUnsavedTrial(target)) _liveTryOutfits.remove(target);
      _selectedWardrobeItem = item;
    });
    _animateDressing();
    await care.equip(target, item);
    if (mounted) {
      GameAudio.instance.play(GameSfx.kitten);
      setState(() {
        _wardrobeBaseline[target] = care.outfit(target);
        _message = '¡Compraste y equipaste ${item.name} en $name!';
      });
    }
  }

  void _clearStageTry() {
    setState(() {
      final selected = _selectedWardrobeItem;
      final preview = _liveTryOutfits[_cat];
      if (selected != null &&
          !care.ownsClothing(selected) &&
          preview != null &&
          preview.at(selected.slot) == selected.id) {
        _liveTryOutfits[_cat] = preview.withItem(
          selected.slot,
          care.outfit(_cat).at(selected.slot),
        );
        if (_liveTryItem?.id == selected.id) _liveTryItem = null;
        if (!_hasUnsavedTrial(_cat)) _liveTryOutfits.remove(_cat);
      } else {
        _liveTryOutfits.remove(_cat);
        _liveTryItem = null;
      }
      _message = 'Volviste al equipamiento anterior de $name.';
    });
    _animateDressing();
  }

  String? _wardrobeError;

  /// Any later message replaces the error by itself.
  bool get _messageIsError => _message == _wardrobeError;

  void _warn(String problem) => setState(() {
    _wardrobeError = problem;
    _message = problem;
  });

  List<CatClothing> _unownedInTrial(CatKind cat) => [
    for (final slot in ClothingSlot.values)
      ?clothingById(_liveTryOutfits[cat]?.at(slot)),
  ].where((item) => !care.ownsClothing(item)).toList();

  int _applyCost(CatKind cat) => _unownedInTrial(cat)
      .where((item) => !item.casinoExclusive)
      .fold(0, (sum, item) => sum + item.price);

  Future<bool> _confirmPurchase(List<CatClothing> items, int total) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: const Text('¿Comprar y aplicar?'),
          content: Text(
            '${[for (final item in items) '${item.name}: ${item.price}'].join('\n')}'
            '\n\nTotal: $total monedas.'
            '\nTe quedarán ${widget.store.coins - total}.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Volver'),
            ),
            FilledButton(
              key: const ValueKey('wardrobe-confirm-purchase'),
              onPressed: () => Navigator.pop(context, true),
              child: Text('Comprar por $total'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _applyWardrobeChanges() async {
    final target = _cat;
    final preview = _liveTryOutfits[target];
    if (preview != null) {
      final unowned = _unownedInTrial(target);
      for (final item in unowned) {
        if (item.casinoExclusive) {
          _warn(
            '${item.name} es exclusiva de Lucky Palace: quítala o gánala primero.',
          );
          return;
        }
      }
      final total = _applyCost(target);
      if (total > widget.store.coins) {
        _warn(
          'Te faltan ${coinsText(total - widget.store.coins)} para aplicar la prueba.',
        );
        return;
      }
      if (unowned.isNotEmpty) {
        final agreed = await _confirmPurchase(unowned, total);
        if (!agreed || !mounted) return;
      }
      for (final item in unowned) {
        final bought = await widget.store.buyCatClothing(item);
        if (!mounted) return;
        if (!bought) {
          _warn('No pudimos comprar ${item.name}. Vuelve a intentar.');
          return;
        }
      }
      var nextOutfit = care.outfit(target);
      for (final slot in ClothingSlot.values) {
        final id = preview.at(slot);
        final item = clothingById(id);
        if (id == null) {
          nextOutfit = nextOutfit.withItem(slot, null);
        } else if (item != null && care.ownsClothing(item)) {
          nextOutfit = nextOutfit.withItem(slot, id);
        }
      }
      await care.applyOutfit(target, nextOutfit);
    }
    if (!mounted) return;
    _previousOutfit = _displayedWardrobeOutfit(target);
    setState(() {
      _liveTryOutfits.remove(target);
      _liveTryItem = null;
      _wardrobeBaseline[target] = care.outfit(target);
      _message = '¡Conjunto aplicado a $name!';
    });
    _animateDressing();
    GameAudio.instance.play(GameSfx.kitten);
  }

  Future<void> _resetWardrobeChanges() async {
    final target = _cat;
    final baseline = _wardrobeBaseline[target] ?? care.outfit(target);
    _previousOutfit = _displayedWardrobeOutfit(target);
    setState(() {
      _liveTryOutfits.remove(target);
      _liveTryItem = null;
      _wardrobeTurn = 0;
      _selectedWardrobeItem = _initialSelectedFor(target);
      _message = 'Se restableció la configuración anterior de $name.';
    });
    await care.applyOutfit(target, baseline);
    if (mounted) _animateDressing();
  }

  void _animateDressing() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _dress.value = 1;
    } else {
      _dress.forward(from: 0);
    }
  }

  void _showStage() {
    final context = _stageKey.currentContext;
    if (context != null) {
      Scrollable.ensureVisible(
        context,
        alignment: .15,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _action = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    _dress = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _bathGlow = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
    );
    _action.addListener(() {
      final stamp = _action.lastElapsedDuration ?? Duration.zero;
      final previous = _lastWaterTick;
      _lastWaterTick = stamp;
      if (_room == HouseRoom.bath &&
          !_busy &&
          _tool == BathTool.shower &&
          _hand != null &&
          _foam.deposited > 0 &&
          previous != null) {
        final seconds = (stamp - previous).inMicroseconds / 1000000;
        _applyTool(seconds.clamp(0.0, .1) / 3.5);
      }
    });
    if (_room == HouseRoom.wardrobe) {
      for (final kind in CatKind.values) {
        _wardrobeBaseline[kind] = care.outfit(kind);
      }
      _selectedWardrobeItem = _initialSelectedFor(_cat);
    }
    // The shower keeps rinsing while held still, also when opening here.
    _syncBath();
    _needsRefresh = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && appOnScreen) setState(() {});
    });
  }

  @override
  void dispose() {
    _action.dispose();
    _dress.dispose();
    _bathGlow.dispose();
    _needsRefresh.cancel();
    _pick.dispose();
    _lift?.cancel();
    super.dispose();
  }

  /// Food and baths wait until the cat wakes up.
  bool _letSleep() {
    if (!care.resting(_cat)) return false;
    final notice =
        '$name está durmiendo. Toca «Despertar a $name» para seguir.';
    if (_message != notice) setState(() => _message = notice);
    return true;
  }

  Future<void> _feed([CatFood? food]) async {
    if (_busy || _letSleep()) return;
    final target = _cat, meal = food ?? _food;
    setState(() {
      _busy = true;
      _food = meal;
      _fridgeOpen = false;
      _message = switch (_feedingStyle) {
        FeedingStyle.hand =>
          '$name disfruta ${meal.label.toLowerCase()} de tu manito',
        FeedingStyle.toss =>
          '¡$name atrapa ${meal.label.toLowerCase()} en el aire!',
        FeedingStyle.bowl => '$name: ${meal.reaction}',
      };
    });
    if (!await care.feedFromStock(target, meal)) {
      if (mounted) {
        setState(() {
          _busy = false;
          _message =
              'No queda ${meal.label.toLowerCase()}. Compra más en el refri.';
        });
      }
      return;
    }
    if (!mounted) return;
    GameAudio.instance.play(GameSfx.kitten);
    try {
      if (!MediaQuery.disableAnimationsOf(context)) {
        await _action.forward(from: 0).orCancel;
      }
    } on TickerCanceled {
      return;
    }
    if (mounted) {
      setState(() {
        _busy = false;
        if (care.stock(meal) == 0) {
          // Ready for the next plate without looking for another food.
          for (final other in CatFood.values) {
            if (care.stock(other) > 0) {
              _food = other;
              break;
            }
          }
        }
        _message =
            '¡Barriguita contenta! Saciedad de $name: ${care.needs(target).food}/100.';
      });
      _syncBath();
    }
  }

  Future<void> _finishBath() async {
    if (_busy) return;
    final target = _cat;
    _bathFinishedDuringDrag = true;
    setState(() {
      _busy = true;
      _message = '¡Fuera espuma y manchitas!';
    });
    await care.bathe(target);
    if (mounted) {
      setState(() {
        _busy = false;
        _scrub = 0;
        _foam.clear();
        _rinse = 0;
        _hand = null;
        _message = '¡$name quedó limpio y esponjoso!';
      });
      if (!MediaQuery.disableAnimationsOf(context)) {
        unawaited(_bathGlow.forward(from: 0));
      }
      _syncBath();
    }
    GameAudio.instance.play(GameSfx.kitten);
  }

  void _rub(DragUpdateDetails details, double catSize) {
    _bathSize = catSize;
    if (_busy || _bathFinishedDuringDrag || _letSleep()) return;
    final distance = _lastScrub == null
        ? 0.0
        : (details.localPosition - _lastScrub!).distance;
    final previous = _lastScrub ?? details.localPosition;
    _lastScrub = details.localPosition;
    _soapAngle += distance / catSize * 7;
    _hand = Offset(
      details.localPosition.dx.clamp(0, catSize),
      details.localPosition.dy.clamp(0, catSize),
    );
    if (distance > 0) {
      final steps = (distance / (catSize * .035)).ceil().clamp(1, 20);
      for (var i = 1; i <= steps; i++) {
        _hand = Offset.lerp(previous, details.localPosition, i / steps);
        _applyTool(distance / (catSize * 2.5 * steps));
      }
      _hand = details.localPosition;
    } else {
      _applyTool(distance / (catSize * 2.5));
    }
  }

  /// The bath only moves while a tool is on the cat or there is foam left.
  void _syncBath() {
    if (_busy) return;
    final moving =
        _room == HouseRoom.bath && (_hand != null || _foam.deposited > 0);
    if (moving == _action.isAnimating) return;
    _lastWaterTick = null;
    moving ? _action.repeat() : _action.stop();
  }

  Timer? _lift;

  /// A tap or a drop: the tool touches the cat and lifts again, or the shower
  /// would go on by itself.
  void _dab(double amount, double size) {
    _bathSize = size;
    _hand = Offset(size * .5, size * .55);
    _applyTool(amount);
    _lift?.cancel();
    _lift = Timer(const Duration(milliseconds: 500), () {
      if (!mounted || _lastScrub != null) return;
      setState(() => _hand = null);
      _syncBath();
    });
  }

  void _applyTool(double amount) {
    if (_busy || _letSleep()) return;
    setState(() {
      if (_tool == BathTool.soap || _tool == BathTool.sponge) {
        final mult = _tool == BathTool.sponge ? 1.55 : 1.0;
        if (_hand != null) _foam.soap(_hand! / _bathSize, amount * mult);
        _scrub = (_scrub + amount * mult).clamp(0.0, 1.0);
        _rinse = _foam.progress;
        _message = _scrub >= .8
            ? '¡Qué espuma! Ahora usa la regadera o la toalla para terminar.'
            : _tool == BathTool.sponge
            ? '¡Muchas burbujas! Frota con la esponja a $name'
            : 'Pasa el jabón por el pelaje de $name';
      } else if (_tool == BathTool.towel) {
        if (_foam.deposited > 0) {
          if (_hand != null) _foam.dryBrush(_hand! / _bathSize, amount * 2.2);
          _rinse = _foam.progress;
          _message = 'Seca y limpia suavemente el pelaje de $name';
        } else {
          _message =
              '¡Qué suavecito! Primero usa jabón o esponja si quieres baño con espuma.';
        }
      } else if (_foam.deposited > 0) {
        if (_hand != null) _foam.water(_hand! / _bathSize, amount * 2);
        _rinse = _foam.progress;
        _message = 'Enjuaga a $name hasta quitar toda la espuma y el lodo';
      } else {
        // Still holding the shower: the hint about the soap has to last.
        _message = _scrub > 0 && _scrub < .8
            ? 'Quedan manchitas: ponle más jabón a $name y enjuaga.'
            : 'Primero frota con el jabón o la esponja para hacer espuma';
      }
    });
    _syncBath();
    if (_foam.finished &&
        (_tool == BathTool.shower || _tool == BathTool.towel)) {
      if (_scrub >= .8) {
        _finishBath();
      } else {
        // The foam is gone, but a bit of soap is not a whole bath.
        setState(() {
          _foam.clear();
          _rinse = 0;
          _message = 'Quedan manchitas: ponle más jabón a $name y enjuaga.';
        });
        _syncBath();
      }
    }
  }

  void _selectTool(BathTool tool) {
    if (_busy) return;
    setState(() {
      _tool = tool;
      _hand = null;
      _syncBath();
      _message = switch (tool) {
        BathTool.soap =>
          'Frota el jabón sobre el gato. También puedes tocar su pelaje.',
        BathTool.sponge =>
          'Frota la esponja para crear burbujas extra esponjosas.',
        BathTool.shower =>
          'Mantén la regadera sobre el gato: el agua quitará la espuma',
        BathTool.towel =>
          'Pasa la toalla tibia sobre el pelaje para secar y dar brillo.',
      };
    });
  }

  Offset _mealMovement(double t) {
    if (!_busy || _room != HouseRoom.food) return Offset.zero;
    final envelope = math.sin(t * math.pi);
    final gentle = math.sin(t * math.pi * 6) * envelope;
    if (_feedingStyle == FeedingStyle.toss) {
      final catchWave = ((t - .15) / .7).clamp(0.0, 1.0) * 3;
      final hop = math.sin((catchWave % 1) * math.pi).abs();
      return Offset(gentle * .7, -hop * 5.0 * envelope);
    }
    if (_feedingStyle == FeedingStyle.hand) {
      return Offset(gentle * 1.8, -1.6 * envelope);
    }
    // Stay seated: breathing and tiny chewing shifts settle at both endpoints.
    final sway = switch (_food) {
      CatFood.churu || CatFood.broth => .35,
      CatFood.chicken || CatFood.shrimp => .8,
      _ => .5,
    };
    return Offset(gentle * sway, envelope * .7);
  }

  Widget _roomButtons() => LayoutBuilder(
    builder: (context, bounds) {
      final needs = care.needs(_cat);
      final reduced = MediaQuery.disableAnimationsOf(context);
      return SingleChildScrollView(
        key: _tabsKey,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          children: [
            for (final room in HouseRoom.values)
              Semantics(
                button: true,
                selected: _room == room,
                child: InkWell(
                  key: ValueKey('care-room-${room.name}'),
                  borderRadius: BorderRadius.circular(18),
                  onTap: _busy ? null : () => _goTo(room),
                  child: AnimatedContainer(
                    duration: reduced
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    constraints: BoxConstraints(
                      minWidth: (bounds.maxWidth - 20) / 5,
                      minHeight: 60,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: _room == room
                          ? AppColors.green
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Badge(
                          isLabelVisible:
                              (room == HouseRoom.food && needs.food < 40) ||
                              (room == HouseRoom.bath && needs.clean < 40),
                          backgroundColor: const Color(0xffc4473f),
                          child: Icon(
                            room.icon,
                            size: 23,
                            color: _room == room
                                ? Colors.white
                                : AppColors.green,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          room.label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: _room == room ? Colors.white : AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );

  Widget _decorTray() => DecorTray(
    store: widget.store,
    room: _room,
    cat: _cat,
    slot: _slot!,
    pick: _pick,
    onSlot: _pickSlot,
    onDone: _toggleDecor,
  );

  Widget? _spots(Map<DecorSlot, Alignment> spots) =>
      _decorating && _slot != DecorSlot.items
      ? DecorHotspots(spots: spots, selected: _slot, onTap: _pickSlot)
      : null;

  Widget _living() => CatRoom(
    ownedCards: [
      for (final e in widget.store.cards.entries)
        if (e.value > 0) e.key,
    ],
    cardBuilder: (id) => CardMedia(cardId: id, thumbnail: true),
    clock: widget.clock,
    weather: widget.weather,
    initialWindowScene: widget.store.prefs.getInt('home.windowScene') ?? 0,
    onWindowSceneChanged: (i) =>
        widget.store.prefs.setInt('home.windowScene', i),
    decorSlot: _slot,
    onDecorSlot: _decorating ? _pickSlot : null,
    itemsEditor: _itemsEditor,
    onOpenPatio: () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/patio'),
        builder: (_) => PatioScreen(
          store: widget.store,
          weather: widget.weather,
          clock: widget.clock,
        ),
      ),
    ),
  );

  Widget _catSwitch() => CatSelector(
    selected: _cat,
    onSelected: _busy
        ? null
        : (cat) => setState(() {
            _dress.reset();
            _cat = cat;
            _pick.value = null;
            _liveTryOutfits.clear();
            _liveTryItem = null;
            _scrub = 0;
            _foam.clear();
            _rinse = 0;
            _hand = null;
            _syncBath();
            _message = _room == HouseRoom.bedroom
                ? _roomMessage(_room)
                : 'Ahora cuidamos a $name';
          }),
  );

  Widget _needsRow(CatNeeds needs) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _Need(
        label: 'Comida',
        action: 'Ir a darle comida',
        value: needs.food,
        icon: Icons.restaurant_rounded,
        color: const Color(0xffdba855),
        onTap: _busy ? null : () => _goTo(HouseRoom.food),
      ),
      const SizedBox(width: 8),
      _Need(
        label: 'Limpieza',
        action: 'Ir a bañarle',
        value: needs.clean,
        icon: Icons.water_drop_rounded,
        color: const Color(0xff63aebf),
        onTap: _busy ? null : () => _goTo(HouseRoom.bath),
      ),
      const SizedBox(width: 8),
      _Need(
        label: 'Cariño',
        action: 'Hacerle cariño',
        value: needs.happy,
        icon: Icons.favorite_rounded,
        color: const Color(0xffce839e),
        onTap: _busy
            ? null
            : () {
                if (_letSleep()) return;
                care.pet(_cat);
                GameAudio.instance.play(GameSfx.kitten);
                setState(() => _message = 'A $name le encantó el cariño');
              },
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => CatCareScope(
    care: care,
    child: AnimatedBuilder(
      animation: care,
      builder: (context, _) {
        final needs = care.needs(_cat);
        final reduced = MediaQuery.disableAnimationsOf(context);
        final screen = MediaQuery.sizeOf(context);
        final wideTablet = screen.width >= 720 && screen.height >= 520;
        final isWardrobe = _room == HouseRoom.wardrobe;

        Widget buildWardrobe({required bool embedInOuterScroll}) =>
            WardrobeStudio(
              store: widget.store,
              cat: _cat,
              turn: _wardrobeTurn,
              displayedOutfit: _displayedWardrobeOutfit(_cat),
              savedOutfit: care.outfit(_cat),
              hasLiveTrial: _hasUnsavedTrial(_cat),
              hasPendingChanges: _hasPendingWardrobeChanges(_cat),
              selectedItem: _selectedWardrobeItem,
              category: _wardrobeCategory,
              onlyOwned: _onlyOwnedFilter,
              dressAnimation: _dress,
              previousOutfit: _previousOutfit,
              statusMessage: _message,
              statusIsError: _messageIsError,
              stageKey: _wardrobeStageKey,
              clock: widget.clock,
              embedInOuterScroll: embedInOuterScroll,
              onBackToHouse: _exitWardrobe,
              onDecorate: _toggleDecor,
              itemsEditor: _itemsEditor,
              overlay: _spots(const {
                DecorSlot.palette: Alignment(.86, -.9),
                DecorSlot.corner: Alignment(-.92, .8),
              }),
              onSelectCat: (next) => setState(() {
                _dress.reset();
                _cat = next;
                _selectedWardrobeItem = _initialSelectedFor(next);
                _message = 'Ahora vistes a $name.';
              }),
              onTurnChanged: (next) => setState(() => _wardrobeTurn = next),
              onCategoryChanged: (next) =>
                  setState(() => _wardrobeCategory = next),
              onOnlyOwnedChanged: (next) =>
                  setState(() => _onlyOwnedFilter = next),
              onTapItem: _onTapWardrobeItem,
              onBuyItem: _buySingleWardrobeItem,
              onClearTrial: _clearStageTry,
              onApply: _applyWardrobeChanges,
              applyCost: _applyCost(_cat),
              onReset: _resetWardrobeChanges,
              onUndress: () {
                _liveTryOutfits.remove(_cat);
                _liveTryItem = null;
                _previousOutfit = care.outfit(_cat);
                _animateDressing();
                care.undress(_cat);
                setState(() {
                  _selectedWardrobeItem = null;
                  _message = '$name quedó sin ropa ni accesorios.';
                });
              },
              onPetCat: () => care.pet(_cat),
              onMatchBoth:
                  care.outfit(_cat) == const CatOutfit() ||
                      care.outfit(CatKind.maru) == care.outfit(CatKind.lady)
                  ? null
                  : _matchBoth,
            );

        if (wideTablet && isWardrobe) {
          return Scaffold(
            key: const ValueKey('care-wardrobe-tablet-scaffold'),
            backgroundColor: const Color(0xfffaf3eb),
            body: buildWardrobe(embedInOuterScroll: false),
            bottomNavigationBar: _decorating ? _decorTray() : null,
          );
        }

        return Scaffold(
          backgroundColor: isWardrobe
              ? const Color(0xfffaf3eb)
              : const Color(0xfffaf6ed),
          appBar: isWardrobe
              ? null
              : AppBar(
                  title: const Text('La casita'),
                  actions: [
                    if (MediaQuery.textScalerOf(context).scale(1) > 1.35)
                      IconButton(
                        key: const ValueKey('care-decorate'),
                        tooltip: _decorating
                            ? 'Terminar de decorar'
                            : 'Decorar ${_room.place}',
                        onPressed: _busy ? null : _toggleDecor,
                        icon: Icon(
                          _decorating
                              ? Icons.check_rounded
                              : Icons.format_paint_rounded,
                        ),
                      )
                    else
                      TextButton.icon(
                        key: const ValueKey('care-decorate'),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          foregroundColor: AppColors.green,
                        ),
                        onPressed: _busy ? null : _toggleDecor,
                        icon: Icon(
                          _decorating
                              ? Icons.check_rounded
                              : Icons.format_paint_rounded,
                        ),
                        label: Text(_decorating ? 'Listo' : 'Decorar'),
                      ),
                    const AudioSettingsButton(),
                  ],
                ),
          body: PawBackground(
            startPalette: 1,
            child: SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: _CareScroll(
                      header: AnimatedSwitcher(
                        duration: reduced
                            ? Duration.zero
                            : const Duration(milliseconds: 220),
                        child: isWardrobe
                            ? WardrobeTopBar(
                                key: const ValueKey('wardrobe-topbar'),
                                needs: needs,
                                onBack: _exitWardrobe,
                                onDecorate: _toggleDecor,
                              )
                            : Padding(
                                key: const ValueKey('house-room-buttons'),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                                child: _roomButtons(),
                              ),
                      ),
                      child: AnimatedSwitcher(
                        duration: reduced
                            ? Duration.zero
                            : const Duration(milliseconds: 240),
                        layoutBuilder: (currentChild, previousChildren) =>
                            Stack(
                              alignment: Alignment.topCenter,
                              children: [
                                ?currentChild,
                                for (final prev in previousChildren)
                                  IgnorePointer(child: prev),
                              ],
                            ),
                        transitionBuilder: (child, anim) =>
                            FadeTransition(opacity: anim, child: child),
                        child: isWardrobe
                            ? KeyedSubtree(
                                key: const ValueKey('care-wardrobe-view'),
                                child: buildWardrobe(embedInOuterScroll: true),
                              )
                            : Center(
                                key: const ValueKey('care-house-view'),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 720,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      18,
                                      8,
                                      18,
                                      28,
                                    ),
                                    child: Column(
                                      children: [
                                        if (!_decorating ||
                                            _room == HouseRoom.bedroom) ...[
                                          _catSwitch(),
                                          const SizedBox(height: 10),
                                        ],
                                        if (!_decorating) ...[
                                          _needsRow(needs),
                                          const SizedBox(height: 12),
                                        ],
                                        if (care.resting(_cat) &&
                                            _room != HouseRoom.bedroom)
                                          SleepingCatNotice(
                                            cat: _cat,
                                            care: care,
                                          ),
                                        AnimatedSwitcher(
                                          key: _sceneKey,
                                          duration: reduced
                                              ? Duration.zero
                                              : const Duration(
                                                  milliseconds: 260,
                                                ),
                                          child: KeyedSubtree(
                                            key: ValueKey(
                                              _room == HouseRoom.bedroom
                                                  ? 'scene-bedroom'
                                                  : _room == HouseRoom.living
                                                  ? 'scene-living'
                                                  : 'scene-care',
                                            ),
                                            child: switch (_room) {
                                              HouseRoom.living => _living(),
                                              HouseRoom.bedroom =>
                                                CatBedroomScene(
                                                  store: widget.store,
                                                  cat: _cat,
                                                  clock: widget.clock,
                                                  weather: widget.weather,
                                                  itemsEditor: _itemsEditor,
                                                  overlay: _spots(const {
                                                    DecorSlot.wall: Alignment(
                                                      -.7,
                                                      -.3,
                                                    ),
                                                    DecorSlot.palette:
                                                        Alignment(0, -.62),
                                                    DecorSlot.corner: Alignment(
                                                      -.86,
                                                      .42,
                                                    ),
                                                    DecorSlot.seat: Alignment(
                                                      0,
                                                      .62,
                                                    ),
                                                    DecorSlot.rug: Alignment(
                                                      -.5,
                                                      .92,
                                                    ),
                                                  }),
                                                ),
                                              _ => _stage(),
                                            },
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        if (_decorating)
                                          Text(
                                            _slot == DecorSlot.items
                                                ? 'Agrega objetos abajo y arrástralos en la escena. Se guarda solo.'
                                                : 'Toca un objeto de la escena o elige abajo. Se guarda solo.',
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              color: Color(0xff4c6457),
                                            ),
                                          )
                                        else ...[
                                          SizedBox(
                                            width: double.infinity,
                                            child: AnimatedSize(
                                              duration: const Duration(
                                                milliseconds: 250,
                                              ),
                                              child: Text(
                                                _room == HouseRoom.bedroom
                                                    ? _roomMessage(_room)
                                                    : _message,
                                                key: ValueKey(
                                                  '$_message-${care.resting(_cat)}',
                                                ),
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                  color: Color(0xff4c6457),
                                                  height: 1.4,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          switch (_room) {
                                            HouseRoom.food => _foodTray(),
                                            HouseRoom.bath => _bathControls(),
                                            HouseRoom.living ||
                                            HouseRoom
                                                .bedroom => OutlinedButton.icon(
                                              style: OutlinedButton.styleFrom(
                                                minimumSize: const Size(0, 48),
                                                foregroundColor:
                                                    AppColors.green,
                                                backgroundColor: Colors.white,
                                              ),
                                              onPressed: _toggleDecor,
                                              icon: const Icon(
                                                Icons.format_paint_rounded,
                                              ),
                                              label: Text(
                                                'Decorar ${_room.place}',
                                              ),
                                            ),
                                            HouseRoom.wardrobe =>
                                              const SizedBox.shrink(),
                                          },
                                        ],
                                        if (widget.store.saveError != null)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 12,
                                            ),
                                            child: Text(
                                              widget.store.saveError!,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ),
                  if (_decorating)
                    _decorTray()
                  else if (isWardrobe)
                    WardrobeMobileDock(
                      store: widget.store,
                      cat: _cat,
                      displayedOutfit: _displayedWardrobeOutfit(_cat),
                      selectedItem: _selectedWardrobeItem,
                      hasLiveTrial: _hasUnsavedTrial(_cat),
                      hasPendingChanges: _hasPendingWardrobeChanges(_cat),
                      statusMessage: _message,
                      statusIsError: _messageIsError,
                      onBuyItem: _buySingleWardrobeItem,
                      onClearTrial: _clearStageTry,
                      onReset: _resetWardrobeChanges,
                      onApply: _applyWardrobeChanges,
                      applyCost: _applyCost(_cat),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _stage() => HouseDayCycle(
    clock: widget.clock,
    builder: (context, light) => LayoutBuilder(
      builder: (context, constraints) {
        final decor = care.decor(_room);
        final size = math.min(240.0, constraints.maxWidth * .63);
        final spaceHeight = math.max(310.0, size + 94);
        final scene = Size(constraints.maxWidth, spaceHeight);
        final cornerAt = shifted(
          Rect.fromLTWH(6, spaceHeight - 128, 72, 98),
          decor.moved[DecorSlot.corner],
          scene,
        );
        final pictureAt = shifted(
          Rect.fromLTWH(
            scene.width * .77,
            spaceHeight * .16,
            scene.width * .17,
            spaceHeight * .2,
          ),
          decor.moved[DecorSlot.wall],
          scene,
        );
        return Container(
          key: _stageKey,
          height: spaceHeight,
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: light.tint(
                const Color(0xffe8decf),
                const Color(0xff777187),
              ),
            ),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: _room == HouseRoom.bath
                  ? [
                      light.tint(
                        const Color(0xffe2f5f3),
                        const Color(0xff263b4e),
                      ),
                      light.tint(
                        const Color(0xffc4e6ea),
                        const Color(0xff39556a),
                      ),
                    ]
                  : [
                      decorWall(light.wallTop, decor.palette),
                      decorWall(light.wallBottom, decor.palette),
                    ],
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: CareSpacePainter(
                          switch (_room) {
                            HouseRoom.bath => CareSpace.bath,
                            HouseRoom.wardrobe => CareSpace.wardrobe,
                            _ => CareSpace.kitchen,
                          },
                          light,
                          decor,
                        ),
                      ),
                    ),
                  ),
                ),
                if (_room == HouseRoom.food)
                  Positioned.fill(
                    child: LayoutBuilder(
                      builder: (context, room) => Stack(
                        children: [
                          Positioned.fromRect(
                            rect: Rect.fromLTWH(
                              kitchenGlass.left * room.maxWidth / 400,
                              kitchenGlass.top * room.maxHeight / 330,
                              kitchenGlass.width * room.maxWidth / 400,
                              kitchenGlass.height * room.maxHeight / 330,
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(7),
                              child: HouseWindowView(
                                key: const ValueKey('kitchen-window'),
                                light: light,
                                weather: widget.weather,
                                scene:
                                    widget.store.prefs.getInt(
                                      'home.windowScene',
                                    ) ??
                                    0,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(painter: HouseLampPainter(light)),
                  ),
                ),
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 14,
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: CustomPaint(
                        painter: ChristmasGarlandPainter(swags: 4),
                      ),
                    ),
                  ),
                ),
                Positioned.fromRect(
                  rect: cornerAt,
                  child: HouseCorner(
                    kind: decor.corner,
                    accent: decorAccent(decor.palette),
                    width: 72,
                    height: 98,
                    light: light,
                    treeKey: const ValueKey('care-christmas-tree'),
                  ),
                ),
                Positioned.fromRect(
                  rect: pictureAt,
                  child: HouseWallArt(
                    kind: decor.wall,
                    poster: decor.poster,
                    ownsPoster: (widget.store.cards[decor.poster] ?? 0) > 0,
                    accent: decorAccent(decor.palette),
                  ),
                ),
                Positioned.fill(
                  child: HouseItemsView(
                    decor.items,
                    accent: decorAccent(decor.palette),
                    night: light.night,
                  ),
                ),
                Positioned(
                  top: 18,
                  left: 18,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: light.text,
                        ),
                      ),
                      if (_room == HouseRoom.wardrobe &&
                          _liveTryOutfits.containsKey(_cat)) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xff24836d),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'Probador en vivo',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Positioned(
                  right: 18,
                  top: 16,
                  child: HouseTimeBadge(light: light),
                ),
                AnimatedBuilder(
                  animation: Listenable.merge([_action, _dress, _bathGlow]),
                  builder: (context, _) => DragTarget<BathTool>(
                    onWillAcceptWithDetails: (_) =>
                        !_busy && _room == HouseRoom.bath,
                    onAcceptWithDetails: (details) {
                      _selectTool(details.data);
                      _dab(.18, size);
                    },
                    builder: (context, tools, rejectedTools) => DragTarget<CatFood>(
                      onWillAcceptWithDetails: (_) =>
                          !_busy && _room == HouseRoom.food,
                      onAcceptWithDetails: (details) => _feed(details.data),
                      builder: (context, candidates, rejected) => GestureDetector(
                        key: const ValueKey('care-pelaje'),
                        onHorizontalDragUpdate:
                            _room == HouseRoom.wardrobe && !_busy
                            ? (d) => setState(() {
                                _wardrobeTurn =
                                    (_wardrobeTurn + d.delta.dx / (size * .55))
                                        .clamp(-1.0, 1.0);
                              })
                            : null,
                        onPanStart: _room == HouseRoom.bath && !_busy
                            ? (d) {
                                _bathFinishedDuringDrag = false;
                                _lastScrub = d.localPosition;
                                setState(() {
                                  _bathSize = size;
                                  _hand = d.localPosition;
                                  _syncBath();
                                });
                              }
                            : null,
                        onPanUpdate: _room == HouseRoom.bath
                            ? (d) => _rub(d, size)
                            : null,
                        onPanEnd: _room == HouseRoom.bath
                            ? (_) => setState(() {
                                _lastScrub = null;
                                _hand = null;
                                _bathFinishedDuringDrag = false;
                                _syncBath();
                              })
                            : null,
                        onPanCancel: _room == HouseRoom.bath
                            ? () => setState(() {
                                _lastScrub = null;
                                _hand = null;
                                _bathFinishedDuringDrag = false;
                                _syncBath();
                              })
                            : null,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Transform.translate(
                              offset:
                                  _mealMovement(_action.value) +
                                  Offset(
                                    _room == HouseRoom.bath &&
                                            _bathGlow.isAnimating
                                        ? math.sin(
                                                _bathGlow.value * math.pi * 6,
                                              ) *
                                              (1 - _bathGlow.value) *
                                              5.5
                                        : 0,
                                    (_room == HouseRoom.wardrobe
                                            ? -math.sin(
                                                    _dress.value * math.pi,
                                                  ) *
                                                  5
                                            : 0) +
                                        (_room == HouseRoom.bath &&
                                                _bathGlow.isAnimating
                                            ? -math.sin(
                                                    _bathGlow.value * math.pi,
                                                  ) *
                                                  4.5
                                            : 0),
                                  ),
                              child: CatActor(
                                key: ValueKey('care-cat-${_cat.name}'),
                                respectRest: _room != HouseRoom.wardrobe,
                                cat: _cat,
                                size: size,
                                active: true,
                                showLabel: false,
                                turn: _room == HouseRoom.wardrobe
                                    ? _wardrobeTurn
                                    : 0,
                                outfit:
                                    _room == HouseRoom.wardrobe &&
                                        _dress.isAnimating &&
                                        _dress.value < .46
                                    ? _previousOutfit
                                    : _room == HouseRoom.wardrobe
                                    ? _displayedWardrobeOutfit(_cat)
                                    : care.outfit(_cat),
                                cleanliness:
                                    care.needs(_cat).clean +
                                    (100 - care.needs(_cat).clean) *
                                        (_room == HouseRoom.bath ? _rinse : 0),
                                // The meal scene owns food props; legacy feeding draws a churú.
                                feeding: false,
                                mealProgress:
                                    _busy &&
                                        _room == HouseRoom.food &&
                                        _feedingStyle == FeedingStyle.bowl
                                    ? _action.value
                                    : null,
                                munching:
                                    _busy &&
                                    _room == HouseRoom.food &&
                                    (_feedingStyle != FeedingStyle.bowl ||
                                        (_food != CatFood.churu &&
                                            _food != CatFood.broth)),
                                petWhenAngry: _room == HouseRoom.bath,
                                onPet: () {
                                  if (!_busy) {
                                    if (_room == HouseRoom.bath) {
                                      _dab(.2, size);
                                    } else {
                                      care.pet(_cat);
                                    }
                                  }
                                },
                              ),
                            ),
                            if (_room == HouseRoom.wardrobe &&
                                _dress.isAnimating)
                              IgnorePointer(
                                child: CustomPaint(
                                  size: Size.square(size),
                                  painter: DressingSparklesPainter(
                                    _dress.value,
                                  ),
                                ),
                              ),
                            if (_room == HouseRoom.bath &&
                                _bathGlow.isAnimating)
                              IgnorePointer(
                                child: CustomPaint(
                                  size: Size.square(size),
                                  painter: BathBubblesPainter(_bathGlow.value),
                                ),
                              ),
                            if (_room == HouseRoom.bath)
                              IgnorePointer(
                                child: CustomPaint(
                                  size: Size.square(size),
                                  painter: BathScenePainter(
                                    foam: _scrub,
                                    rinse: _rinse,
                                    phase: _action.value,
                                    tool: _tool,
                                    hand: _hand,
                                    soapAngle: _soapAngle,
                                    patches: _foam.patches,
                                    dryGlow: _bathGlow.isAnimating
                                        ? _bathGlow.value
                                        : 0,
                                  ),
                                ),
                              ),
                            if (_busy && _room == HouseRoom.food)
                              IgnorePointer(
                                // The plate stays put while the cat hops.
                                child: CustomPaint(
                                  size: Size.square(size),
                                  painter: FeedingScenePainter(
                                    food: _food,
                                    phase: _action.value,
                                    style: _feedingStyle,
                                  ),
                                ),
                              ),
                            if (_room == HouseRoom.bath &&
                                _bathGlow.isAnimating)
                              Positioned.fill(
                                child: MotionAccent(
                                  progress: _bathGlow.value,
                                  motif: MotionMotif.glint,
                                  color: const Color(0xffffdc7f),
                                  origin: const Alignment(.5, .36),
                                  variant: _cat.index,
                                ),
                              ),
                            if (_room == HouseRoom.wardrobe &&
                                _dress.isAnimating)
                              Positioned.fill(
                                child: MotionAccent(
                                  progress: _dress.value,
                                  motif: _cat == CatKind.maru
                                      ? MotionMotif.ribbon
                                      : MotionMotif.glint,
                                  color: const Color(0xff9d73c3),
                                  origin: const Alignment(.52, .15),
                                  variant: _cat.index,
                                ),
                              ),
                            if (_hand case final Offset hand
                                when _room == HouseRoom.bath)
                              Positioned.fill(
                                child: MotionAccent(
                                  progress: _action.value,
                                  motif:
                                      _tool == BathTool.soap ||
                                          _tool == BathTool.sponge
                                      ? MotionMotif.bubble
                                      : _tool == BathTool.towel
                                      ? MotionMotif.glint
                                      : MotionMotif.ring,
                                  color: _tool == BathTool.towel
                                      ? const Color(0xfff0b26c)
                                      : const Color(0xff479fab),
                                  origin: Alignment(
                                    (hand.dx * 2 / size - 1).clamp(-.75, .75),
                                    (hand.dy * 2 / size - 1).clamp(-.75, .75),
                                  ),
                                  variant: _tool.index,
                                ),
                              ),
                            if (_busy && _room == HouseRoom.food)
                              Positioned.fill(
                                child: MotionAccent(
                                  progress: ((_action.value - .22) / .65).clamp(
                                    0.0,
                                    1.0,
                                  ),
                                  motif: _food == CatFood.broth
                                      ? MotionMotif.bubble
                                      : MotionMotif.paw,
                                  color: const Color(0xffd29757),
                                  origin: const Alignment(.32, .68),
                                  variant: _food.index,
                                ),
                              ),
                            if (candidates.isNotEmpty)
                              IgnorePointer(
                                child: Container(
                                  width: size,
                                  height: size,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(26),
                                    border: Border.all(
                                      color: const Color(0xff15846b),
                                      width: 3,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (_room == HouseRoom.food)
                  Positioned(
                    bottom: 6,
                    child: IgnorePointer(
                      child: _busy
                          ? const SizedBox.shrink()
                          : FoodIcon(food: _food, size: 34),
                    ),
                  ),
                if (_itemsEditor case final editor?)
                  Positioned.fill(
                    child: editor({
                      if (decor.wall != 'none') DecorSlot.wall: pictureAt,
                      if (decor.corner != 'none') DecorSlot.corner: cornerAt,
                    }),
                  )
                else if (_decorating)
                  Positioned.fill(
                    child: _spots(const {
                      DecorSlot.palette: Alignment(0, -.86),
                      DecorSlot.wall: Alignment(.8, -.5),
                      DecorSlot.corner: Alignment(-.86, .5),
                      DecorSlot.rug: Alignment(0, .9),
                    })!,
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );

  Widget _foodTray() => Column(
    children: [
      SizedBox(
        height: 74 + 20 * MediaQuery.textScalerOf(context).scale(1),
        child: ListView(
          key: const ValueKey('food-shelf'),
          scrollDirection: Axis.horizontal,
          children: [
            for (final food in CatFood.values)
              if (care.stock(food) > 0) _shelfFood(food),
          ],
        ),
      ),
      if (CatFood.values.every((food) => care.stock(food) == 0))
        const Text('No queda comida. Abre el refri para comprar.'),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: [
          for (final style in FeedingStyle.values)
            ChoiceChip(
              key: ValueKey('feed-style-${style.name}'),
              showCheckmark: false,
              selected: _feedingStyle == style,
              onSelected: _busy
                  ? null
                  : (_) => setState(() => _feedingStyle = style),
              avatar: Icon(switch (style) {
                FeedingStyle.bowl => Icons.rice_bowl_rounded,
                FeedingStyle.hand => Icons.volunteer_activism_rounded,
                FeedingStyle.toss => Icons.auto_awesome_rounded,
              }, size: 18),
              label: Text(switch (style) {
                FeedingStyle.bowl => 'En platito',
                FeedingStyle.hand => 'A mano',
                FeedingStyle.toss => 'Lanzar premio',
              }),
            ),
        ],
      ),
      const SizedBox(height: 10),
      FilledButton.icon(
        key: const ValueKey('care-feed'),
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          backgroundColor: AppColors.green,
          foregroundColor: Colors.white,
        ),
        onPressed: _busy || care.stock(_food) == 0 ? null : () => _feed(),
        icon: Icon(switch (_feedingStyle) {
          FeedingStyle.bowl => Icons.restaurant_rounded,
          FeedingStyle.hand => Icons.volunteer_activism_rounded,
          FeedingStyle.toss => Icons.auto_awesome_rounded,
        }),
        label: Text(
          _busy
              ? 'Comiendo…'
              : switch (_feedingStyle) {
                  FeedingStyle.bowl => 'Dar ${_food.label.toLowerCase()}',
                  FeedingStyle.hand =>
                    'Dar ${_food.label.toLowerCase()} a mano',
                  FeedingStyle.toss => 'Lanzar ${_food.label.toLowerCase()}',
                },
        ),
      ),
      const SizedBox(height: 14),
      Container(
        decoration: BoxDecoration(
          color: const Color(0xffe3f0eb),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xffb6cfc7)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            InkWell(
              key: const ValueKey('care-fridge'),
              onTap: _busy
                  ? null
                  : () => setState(() => _fridgeOpen = !_fridgeOpen),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(end: _fridgeOpen ? 1 : 0),
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 480),
                      curve: Curves.easeInOutCubic,
                      builder: (context, opening, _) => CustomPaint(
                        size: const Size(70, 96),
                        painter: FridgePainter(open: opening),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _fridgeOpen
                                ? 'El refri está abierto'
                                : 'Abre el refri',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Compra comida · ${coinsText(widget.store.coins)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xff3f5d51),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(_fridgeOpen ? Icons.expand_less : Icons.expand_more),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 280),
              alignment: Alignment.topCenter,
              child: !_fridgeOpen
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final food in CatFood.values)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: _foodOffer(food),
                              ),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      Text(
        'También puedes mantener presionado un alimento del refri y arrastrarlo hasta $name.',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12, color: Color(0xff52675b)),
      ),
    ],
  );

  /// Food at hand: one tap serves it on the plate.
  Widget _shelfFood(CatFood food) {
    final selected = food == _food;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: selected,
        label: '${food.label}, quedan ${care.stock(food)}',
        excludeSemantics: true,
        child: Draggable<CatFood>(
          data: food,
          // Sideways it still scrolls the shelf.
          affinity: Axis.vertical,
          maxSimultaneousDrags: _busy ? 0 : 1,
          onDragStarted: _showStage,
          feedback: Material(
            color: Colors.transparent,
            child: FoodIcon(food: food, size: 58),
          ),
          child: InkWell(
            key: ValueKey('shelf-${food.name}'),
            borderRadius: BorderRadius.circular(18),
            onTap: _busy
                ? null
                : () => setState(() {
                    _food = food;
                    _message = '${food.label}: ${food.reaction}';
                  }),
            child: AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              constraints: const BoxConstraints(minWidth: 78),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: selected ? const Color(0xffe3f1e9) : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: selected ? AppColors.green : const Color(0xffe2dccd),
                  width: selected ? 2.4 : 1,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Badge(
                    label: Text(
                      '${care.stock(food)}',
                      textScaler: TextScaler.noScaling,
                    ),
                    backgroundColor: AppColors.green,
                    child: AnimatedScale(
                      scale: selected ? 1.12 : 1,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      child: FoodIcon(food: food, size: 42),
                    ),
                  ),
                  Text(
                    food.label,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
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

  Widget _foodOffer(CatFood food) {
    final stock = care.stock(food);
    final missing = food.price - widget.store.coins;
    final selected = food == _food;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final width = MediaQuery.textScalerOf(
      context,
    ).scale(140).clamp(140.0, 216.0);
    return SizedBox(
      width: width,
      child: LongPressDraggable<CatFood>(
        data: food,
        delay: const Duration(milliseconds: 180),
        onDragStarted: _showStage,
        maxSimultaneousDrags: _busy || stock == 0 ? 0 : 1,
        feedback: Material(
          color: Colors.transparent,
          child: FoodIcon(food: food, size: 64),
        ),
        child: Material(
          color: selected ? const Color(0xffd6eadd) : const Color(0xfffffcf4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: selected
                  ? const Color(0xff62856f)
                  : const Color(0xffc3cfc1),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                key: ValueKey('food-${food.name}'),
                onTap: _busy || stock == 0
                    ? null
                    : () => setState(() {
                        _food = food;
                        _fridgeOpen = false;
                        _message = '${food.label}: ${food.reaction}';
                      }),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 10, 8, 4),
                  child: Column(
                    children: [
                      FoodIcon(food: food, size: 40),
                      Text(
                        food.label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 3),
                      AnimatedSwitcher(
                        duration: reduced
                            ? Duration.zero
                            : const Duration(milliseconds: 180),
                        child: Text(
                          'En el refri: $stock',
                          key: ValueKey(stock),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xff354e41),
                          ),
                        ),
                      ),
                      Text(
                        '+${food.nutrition} de saciedad',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 2, 6, 6),
                child: Column(
                  children: [
                    TextButton(
                      key: ValueKey('buy-food-${food.name}'),
                      onPressed: _busy || missing > 0
                          ? null
                          : () async {
                              final bought = await widget.store.buyCatFood(
                                food,
                              );
                              if (mounted && bought) {
                                setState(
                                  () => _message =
                                      '${food.label} guardado en el refri',
                                );
                              }
                            },
                      child: Text(
                        'Comprar · ${food.price}',
                        semanticsLabel:
                            'Comprar ${food.label} por ${food.price} monedas',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    if (missing > 0)
                      Text(
                        'Faltan $missing monedas',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xff744326),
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

  Widget _bathControls() => Column(
    children: [
      LayoutBuilder(
        builder: (context, bounds) {
          final columns =
              bounds.maxWidth <
                  72 * 4 * MediaQuery.textScalerOf(context).scale(1)
              ? 2
              : 4;
          const gap = 8.0;
          final itemWidth = (bounds.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final tool in BathTool.values)
                SizedBox(
                  width: itemWidth,
                  child: Draggable<BathTool>(
                    data: tool,
                    maxSimultaneousDrags: _busy ? 0 : 1,
                    feedback: Material(
                      color: Colors.transparent,
                      child: BathPropIcon(tool: tool, size: 70),
                    ),
                    child: OutlinedButton(
                      key: ValueKey('bath-${tool.name}'),
                      onPressed: _busy ? null : () => _selectTool(tool),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        backgroundColor: _tool == tool
                            ? const Color(0xffd4eae5)
                            : Colors.white,
                        padding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: 6,
                        ),
                        side: BorderSide(
                          color: _tool == tool
                              ? const Color(0xff418677)
                              : const Color(0xffb8cfcd),
                          width: _tool == tool ? 2 : 1,
                        ),
                      ),
                      child: Column(
                        children: [
                          BathPropIcon(tool: tool, size: 40),
                          Text(switch (tool) {
                            BathTool.soap => 'Jabón',
                            BathTool.sponge => 'Esponja',
                            BathTool.shower => 'Regadera',
                            BathTool.towel => 'Toalla',
                          }, textAlign: TextAlign.center),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      const SizedBox(height: 14),
      Text(
        _scrub < .8 ? 'Paso 1 de 2 · Espuma' : 'Paso 2 de 2 · Enjuague',
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 8),
      LinearProgressIndicator(
        value: _scrub < .8 ? _scrub : _rinse,
        minHeight: 8,
        borderRadius: BorderRadius.circular(8),
        color: _scrub < .8 ? const Color(0xffdf9bb9) : const Color(0xff65b8c7),
      ),
    ],
  );
}

class _CareScroll extends StatelessWidget {
  final Widget header, child;
  const _CareScroll({required this.header, required this.child});
  @override
  Widget build(BuildContext context) => Column(
    children: [
      header,
      Expanded(child: SingleChildScrollView(child: child)),
    ],
  );
}

class _Need extends StatelessWidget {
  final String label, action;
  final int value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  const _Need({
    required this.label,
    required this.action,
    required this.value,
    required this.icon,
    required this.color,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => Expanded(
    child: Semantics(
      button: true,
      label: '$label: $value de 100. $action',
      excludeSemantics: true,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.fromLTRB(9, 7, 9, 9),
            child: Column(
              children: [
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  children: [
                    Icon(icon, color: color, size: 18),
                    Text(
                      '$value%',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.inkMuted,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                TweenAnimationBuilder<double>(
                  tween: Tween(end: value / 100),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 600),
                  curve: Curves.easeOutCubic,
                  builder: (context, shown, _) => LinearProgressIndicator(
                    value: shown,
                    color: color,
                    backgroundColor: color.withValues(alpha: .18),
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(5),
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
