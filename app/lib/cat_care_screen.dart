import 'paw_background.dart';
import 'dart:math' as math;
import 'dart:async';
import 'package:flutter/material.dart';
import 'cat_character.dart';
import 'store.dart';
import 'game_audio.dart';
import 'audio_settings_panel.dart';
import 'cat_care_art.dart';
import 'bath_foam.dart';
import 'house_day_cycle.dart';
import 'cat_bedroom.dart';
import 'care_space_art.dart';
import 'christmas_decor.dart';
import 'motion_accents.dart';
import 'wardrobe_studio.dart';

enum _CareRoom { food, bath, wardrobe, bedroom }

class CatCareScreen extends StatefulWidget {
  final GameStore store;
  final DateTime Function()? clock;
  final CatKind initialCat;
  const CatCareScreen({
    super.key,
    required this.store,
    this.clock,
    this.initialCat = CatKind.maru,
  });
  @override
  State<CatCareScreen> createState() => _CatCareScreenState();
}

class _CatCareScreenState extends State<CatCareScreen>
    with TickerProviderStateMixin {
  late CatKind _cat = widget.initialCat;
  _CareRoom _room = _CareRoom.food;
  CatFood _food = CatFood.kibble;
  FeedingStyle _feedingStyle = FeedingStyle.bowl;
  bool _busy = false;
  String _message = 'Un ratito de cariño para tus compañeros';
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
  _CareRoom _lastHouseRoom = _CareRoom.food;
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
      if (_room != _CareRoom.wardrobe) {
        _lastHouseRoom = _room;
      }
      _room = _CareRoom.wardrobe;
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
      _message =
          'Combina prendas y desliza sobre $name para girarlo en 360°.';
    });
  }

  void _exitWardrobe() {
    setState(() {
      _room = _lastHouseRoom == _CareRoom.wardrobe
          ? _CareRoom.food
          : _lastHouseRoom;
      _dress.reset();
      _wardrobeTurn = 0;
      _liveTryOutfits.clear();
      _liveTryItem = null;
      _selectedWardrobeItem = null;
      if (_room == _CareRoom.bath) {
        _action.repeat();
      } else {
        _action.stop();
      }
      _message = switch (_room) {
        _CareRoom.food => 'Elige su comida o arrástrala hasta $name',
        _CareRoom.bath => 'Jabón para hacer espuma, regadera para enjuagar',
        _CareRoom.bedroom =>
          'Su camita, sus colores y una carta favorita en la pared.',
        _CareRoom.wardrobe => '',
      };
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

  Future<void> _buySingleWardrobeItem(CatClothing item) async {
    if (item.casinoExclusive || care.ownsClothing(item)) return;
    if (widget.store.coins < item.price) {
      setState(() {
        _message =
            'Te faltan ${item.price - widget.store.coins} monedas para ${item.name}.';
      });
      return;
    }
    final target = _cat;
    if (!await widget.store.buyCatClothing(item) || !mounted) return;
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

  Future<void> _applyWardrobeChanges() async {
    final target = _cat;
    final preview = _liveTryOutfits[target];
    if (preview != null) {
      final toBuy = <CatClothing>[];
      for (final slot in ClothingSlot.values) {
        final id = preview.at(slot);
        if (id == null || id == care.outfit(target).at(slot)) continue;
        final item = clothingById(id);
        if (item == null || care.ownsClothing(item)) continue;
        if (item.casinoExclusive) {
          setState(() {
            _message =
                '${item.name} es exclusiva de Lucky Palace: quítala o gánala primero.';
          });
          return;
        }
        toBuy.add(item);
      }
      final totalCost = toBuy.fold<int>(0, (sum, e) => sum + e.price);
      if (totalCost > widget.store.coins) {
        setState(() {
          _message =
              'Te faltan ${totalCost - widget.store.coins} monedas para aplicar la prueba.';
        });
        return;
      }
      for (final item in toBuy) {
        if (!await widget.store.buyCatClothing(item) || !mounted) return;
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
      if (_room == _CareRoom.bath &&
          !_busy &&
          _tool == BathTool.shower &&
          _hand != null &&
          _foam.deposited > 0 &&
          previous != null) {
        final seconds = (stamp - previous).inMicroseconds / 1000000;
        _applyTool(seconds.clamp(0.0, .1) / 3.5);
      }
    });
    _needsRefresh = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _action.dispose();
    _dress.dispose();
    _bathGlow.dispose();
    _needsRefresh.cancel();
    super.dispose();
  }

  Future<void> _feed([CatFood? food]) async {
    if (_busy) return;
    final target = _cat, meal = food ?? _food;
    setState(() {
      _busy = true;
      _food = meal;
      _fridgeOpen = false;
      _message = switch (_feedingStyle) {
        FeedingStyle.hand => '$name disfruta ${meal.label.toLowerCase()} de tu manito',
        FeedingStyle.toss => '¡$name atrapa ${meal.label.toLowerCase()} en el aire!',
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
        _message =
            '¡Barriguita contenta! Saciedad de $name: ${care.needs(target).food}/100.';
      });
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
        _bathGlow.forward(from: 0);
      }
    }
    GameAudio.instance.play(GameSfx.kitten);
  }

  void _rub(DragUpdateDetails details, double catSize) {
    _bathSize = catSize;
    if (_busy || _bathFinishedDuringDrag) return;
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

  void _applyTool(double amount) {
    if (_busy) return;
    setState(() {
      if (_tool == BathTool.soap || _tool == BathTool.sponge) {
        final mult = _tool == BathTool.sponge ? 1.55 : 1.0;
        if (_hand != null) _foam.soap(_hand! / _bathSize, amount * mult);
        _scrub = (_scrub + amount * mult).clamp(0.0, 1.0);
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
        _message = 'Primero frota con el jabón o la esponja para hacer espuma';
      }
    });
    if (_foam.finished &&
        (_tool == BathTool.shower || _tool == BathTool.towel)) {
      _finishBath();
    }
  }

  void _selectTool(BathTool tool) {
    if (_busy) return;
    setState(() {
      _tool = tool;
      _hand = null;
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
    if (!_busy || _room != _CareRoom.food) return Offset.zero;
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
    builder: (context, bounds) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final room in _CareRoom.values)
          SizedBox(
            width: bounds.maxWidth < 520
                ? (bounds.maxWidth - 8) / 2
                : (bounds.maxWidth - 24) / 4,
            child: ChoiceChip(
              key: ValueKey('care-room-${room.name}'),
              avatar: Icon(switch (room) {
                _CareRoom.food => Icons.restaurant_rounded,
                _CareRoom.bath => Icons.bathtub_rounded,
                _CareRoom.wardrobe => Icons.checkroom_rounded,
                _CareRoom.bedroom => Icons.bedtime_rounded,
              }, size: 18),
              label: Text(
                switch (room) {
                  _CareRoom.food => 'Comida',
                  _CareRoom.bath => 'Baño',
                  _CareRoom.wardrobe => 'Ropa',
                  _CareRoom.bedroom => 'Dormitorio',
                },
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              selected: _room == room,
              onSelected: _busy
                  ? null
                  : (_) {
                      if (room == _CareRoom.wardrobe) {
                        _openWardrobe();
                        return;
                      }
                      setState(() {
                        _room = room;
                        _dress.reset();
                        _hand = null;
                        _lastWaterTick = null;
                        _wardrobeTurn = 0;
                        _liveTryOutfits.clear();
                        _liveTryItem = null;
                        if (room == _CareRoom.bath) {
                          _action.repeat();
                        } else {
                          _action.stop();
                        }
                        _message = switch (room) {
                          _CareRoom.food =>
                            'Elige su comida o arrástrala hasta $name',
                          _CareRoom.bath =>
                            'Jabón para hacer espuma, regadera para enjuagar',
                          _CareRoom.wardrobe => '',
                          _CareRoom.bedroom =>
                            'Su camita, sus colores y una carta favorita en la pared.',
                        };
                      });
                    },
            ),
          ),
      ],
    ),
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
        final isWardrobe = _room == _CareRoom.wardrobe;

        Widget buildWardrobe({required bool embedInOuterScroll}) => WardrobeStudio(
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
          stageKey: _wardrobeStageKey,
          clock: widget.clock,
          embedInOuterScroll: embedInOuterScroll,
          onBackToHouse: _exitWardrobe,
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
        );

        if (wideTablet && isWardrobe) {
          return Scaffold(
            key: const ValueKey('care-wardrobe-tablet-scaffold'),
            backgroundColor: const Color(0xfffaf3eb),
            body: buildWardrobe(embedInOuterScroll: false),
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
                  actions: const [AudioSettingsButton()],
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
                              )
                            : Padding(
                                key: const ValueKey('house-room-buttons'),
                                padding: const EdgeInsets.fromLTRB(
                                  18,
                                  8,
                                  18,
                                  8,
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
                                        const Text(
                                          'Comida, cuidados y un estilo propio',
                                          style: TextStyle(
                                            color: Color(0xff53695c),
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        SegmentedButton<CatKind>(
                                          segments: const [
                                            ButtonSegment(
                                              value: CatKind.maru,
                                              label: Text('Maru'),
                                              icon: Icon(Icons.pets),
                                            ),
                                            ButtonSegment(
                                              value: CatKind.lady,
                                              label: Text('Lady'),
                                              icon: Icon(Icons.pets),
                                            ),
                                          ],
                                          selected: {_cat},
                                          onSelectionChanged: _busy
                                              ? null
                                              : (values) => setState(() {
                                                  _dress.reset();
                                                  _cat = values.first;
                                                  _liveTryOutfits.clear();
                                                  _liveTryItem = null;
                                                  _scrub = 0;
                                                  _foam.clear();
                                                  _rinse = 0;
                                                  _hand = null;
                                                  _message =
                                                      'Ahora cuidamos a $name';
                                                }),
                                        ),
                                        const SizedBox(height: 16),
                                        Row(
                                          children: [
                                            _Need(
                                              label: 'Comida',
                                              value: needs.food,
                                              icon: Icons.restaurant_rounded,
                                              color: const Color(0xffdba855),
                                            ),
                                            const SizedBox(width: 8),
                                            _Need(
                                              label: 'Limpieza',
                                              value: needs.clean,
                                              icon: Icons.water_drop_rounded,
                                              color: const Color(0xff63aebf),
                                            ),
                                            const SizedBox(width: 8),
                                            _Need(
                                              label: 'Cariño',
                                              value: needs.happy,
                                              icon: Icons.favorite_rounded,
                                              color: const Color(0xffce839e),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 16),
                                        if (_room == _CareRoom.bedroom)
                                          CatBedroomScene(
                                            store: widget.store,
                                            cat: _cat,
                                            clock: widget.clock,
                                          )
                                        else
                                          _stage(),
                                        const SizedBox(height: 12),
                                        SizedBox(
                                          width: double.infinity,
                                          child: AnimatedSize(
                                            duration: const Duration(
                                              milliseconds: 250,
                                            ),
                                            child: Text(
                                              _message,
                                              key: ValueKey(_message),
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                color: Color(0xff4c6457),
                                                height: 1.4,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 18),
                                        switch (_room) {
                                          _CareRoom.food => _foodTray(),
                                          _CareRoom.bath => _bathControls(),
                                          _CareRoom.bedroom =>
                                            CatBedroomControls(
                                              store: widget.store,
                                              cat: _cat,
                                            ),
                                          _CareRoom.wardrobe =>
                                            const SizedBox.shrink(),
                                        },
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
                  if (isWardrobe)
                    WardrobeMobileDock(
                      store: widget.store,
                      cat: _cat,
                      displayedOutfit: _displayedWardrobeOutfit(_cat),
                      selectedItem: _selectedWardrobeItem,
                      hasLiveTrial: _hasUnsavedTrial(_cat),
                      hasPendingChanges: _hasPendingWardrobeChanges(_cat),
                      statusMessage: _message,
                      onBuyItem: _buySingleWardrobeItem,
                      onClearTrial: _clearStageTry,
                      onReset: _resetWardrobeChanges,
                      onApply: _applyWardrobeChanges,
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
        final size = math.min(240.0, constraints.maxWidth * .63);
        return Container(
          key: _stageKey,
          height: math.max(310.0, size + 94),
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
              colors: _room == _CareRoom.bath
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
                  : [light.wallTop, light.wallBottom],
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
                        painter: CareSpacePainter(switch (_room) {
                          _CareRoom.bath => CareSpace.bath,
                          _CareRoom.wardrobe => CareSpace.wardrobe,
                          _ => CareSpace.kitchen,
                        }, light),
                      ),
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
                if (_room != _CareRoom.bath)
                  Positioned(
                    left: 8,
                    bottom: 30,
                    child: IgnorePointer(
                      child: ExcludeSemantics(
                        child: ChristmasTreeWidget(
                          key: const ValueKey('care-christmas-tree'),
                          width: 66,
                          height: 94,
                          light: light,
                        ),
                      ),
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
                      if (_room == _CareRoom.wardrobe &&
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
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  height: 38,
                  child: ColoredBox(
                    color:
                        (_room == _CareRoom.bath
                                ? light.tint(
                                    const Color(0xff89c7cf),
                                    const Color(0xff376377),
                                  )
                                : light.floor)
                            .withValues(alpha: .3),
                  ),
                ),
                AnimatedBuilder(
                  animation: Listenable.merge([_action, _dress, _bathGlow]),
                  builder: (context, _) => DragTarget<BathTool>(
                    onWillAcceptWithDetails: (_) =>
                        !_busy && _room == _CareRoom.bath,
                    onAcceptWithDetails: (details) {
                      _selectTool(details.data);
                      _bathSize = size;
                      _hand = Offset(size * .5, size * .55);
                      _applyTool(.18);
                    },
                    builder: (context, tools, rejectedTools) => DragTarget<CatFood>(
                      onWillAcceptWithDetails: (_) =>
                          !_busy && _room == _CareRoom.food,
                      onAcceptWithDetails: (details) => _feed(details.data),
                      builder: (context, candidates, rejected) => GestureDetector(
                        key: const ValueKey('care-pelaje'),
                        onHorizontalDragUpdate:
                            _room == _CareRoom.wardrobe && !_busy
                            ? (d) => setState(() {
                                _wardrobeTurn =
                                    (_wardrobeTurn + d.delta.dx / (size * .55))
                                        .clamp(-1.0, 1.0);
                              })
                            : null,
                        onPanStart: _room == _CareRoom.bath && !_busy
                            ? (d) {
                                _bathFinishedDuringDrag = false;
                                _lastScrub = d.localPosition;
                                setState(() {
                                  _bathSize = size;
                                  _hand = d.localPosition;
                                });
                              }
                            : null,
                        onPanUpdate: _room == _CareRoom.bath
                            ? (d) => _rub(d, size)
                            : null,
                        onPanEnd: _room == _CareRoom.bath
                            ? (_) => setState(() {
                                _lastScrub = null;
                                _hand = null;
                                _bathFinishedDuringDrag = false;
                              })
                            : null,
                        onPanCancel: _room == _CareRoom.bath
                            ? () => setState(() {
                                _lastScrub = null;
                                _hand = null;
                                _bathFinishedDuringDrag = false;
                              })
                            : null,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Transform.translate(
                              offset:
                                  _mealMovement(_action.value) +
                                  Offset(
                                    _room == _CareRoom.bath &&
                                            _bathGlow.isAnimating
                                        ? math.sin(_bathGlow.value * math.pi * 6) *
                                              (1 - _bathGlow.value) *
                                              5.5
                                        : 0,
                                    (_room == _CareRoom.wardrobe
                                            ? -math.sin(_dress.value * math.pi) * 5
                                            : 0) +
                                        (_room == _CareRoom.bath &&
                                                _bathGlow.isAnimating
                                            ? -math.sin(
                                                    _bathGlow.value * math.pi,
                                                  ) *
                                                  4.5
                                            : 0),
                                  ),
                              child: CatActor(
                                key: ValueKey('care-cat-${_cat.name}'),
                                cat: _cat,
                                size: size,
                                active: true,
                                showLabel: false,
                                turn: _room == _CareRoom.wardrobe
                                    ? _wardrobeTurn
                                    : 0,
                                outfit:
                                    _room == _CareRoom.wardrobe &&
                                        _dress.isAnimating &&
                                        _dress.value < .46
                                    ? _previousOutfit
                                    : _room == _CareRoom.wardrobe
                                    ? _displayedWardrobeOutfit(_cat)
                                    : care.outfit(_cat),
                                cleanliness:
                                    care.needs(_cat).clean +
                                    (100 - care.needs(_cat).clean) *
                                        (_room == _CareRoom.bath ? _rinse : 0),
                                // The meal scene owns food props; legacy feeding draws a churú.
                                feeding: false,
                                mealProgress:
                                    _busy &&
                                        _room == _CareRoom.food &&
                                        _feedingStyle == FeedingStyle.bowl
                                    ? _action.value
                                    : null,
                                munching:
                                    _busy &&
                                    _room == _CareRoom.food &&
                                    (_feedingStyle != FeedingStyle.bowl ||
                                        (_food != CatFood.churu &&
                                            _food != CatFood.broth)),
                                onPet: () {
                                  if (!_busy) {
                                    if (_room == _CareRoom.bath) {
                                      _bathSize = size;
                                      _hand = Offset(size * .5, size * .55);
                                      _applyTool(.2);
                                    } else {
                                      care.pet(_cat);
                                    }
                                  }
                                },
                              ),
                            ),
                            if (_room == _CareRoom.wardrobe &&
                                _dress.isAnimating)
                              IgnorePointer(
                                child: CustomPaint(
                                  size: Size.square(size),
                                  painter: DressingSparklesPainter(
                                    _dress.value,
                                  ),
                                ),
                              ),
                            if (_room == _CareRoom.bath)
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
                            if (_busy && _room == _CareRoom.food)
                              IgnorePointer(
                                child: Transform.translate(
                                  offset: _mealMovement(_action.value),
                                  child: CustomPaint(
                                    size: Size.square(size),
                                    painter: FeedingScenePainter(
                                      food: _food,
                                      phase: _action.value,
                                      style: _feedingStyle,
                                    ),
                                  ),
                                ),
                              ),
                            if (_room == _CareRoom.bath &&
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
                            if (_room == _CareRoom.wardrobe &&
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
                                when _room == _CareRoom.bath)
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
                            if (_busy && _room == _CareRoom.food)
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
                if (_room == _CareRoom.food)
                  Positioned(
                    bottom: 6,
                    child: IgnorePointer(
                      child: _busy
                          ? const SizedBox.shrink()
                          : FoodIcon(food: _food, size: 34),
                    ),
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
      Text(
        '${widget.store.coins} monedas · ${_food.label} en el refri: ${care.stock(_food)}',
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: [
          for (final style in FeedingStyle.values)
            ChoiceChip(
              key: ValueKey('feed-style-${style.name}'),
              selected: _feedingStyle == style,
              onSelected: _busy
                  ? null
                  : (_) => setState(() => _feedingStyle = style),
              avatar: Icon(
                switch (style) {
                  FeedingStyle.bowl => Icons.rice_bowl_rounded,
                  FeedingStyle.hand => Icons.volunteer_activism_rounded,
                  FeedingStyle.toss => Icons.auto_awesome_rounded,
                },
                size: 18,
              ),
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
        style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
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
                          const Text(
                            '10 alimentos · cada uno con su animación',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xff58786c),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'En el plato: ${_food.label}',
                            style: const TextStyle(fontSize: 12),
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
      const Text(
        'Desliza para elegir. Mantén un alimento y arrástralo hacia el gato, o tócalo y dale de comer.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: Color(0xff6e8276)),
      ),
    ],
  );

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
          final columns = bounds.maxWidth < 430 ? 2 : 4;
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
                          Text(
                            switch (tool) {
                              BathTool.soap => 'Jabón',
                              BathTool.sponge => 'Esponja',
                              BathTool.shower => 'Regadera',
                              BathTool.towel => 'Toalla',
                            },
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      const SizedBox(height: 16),
      Text(
        switch (_tool) {
          BathTool.soap => 'Frota donde quieras hacer espuma',
          BathTool.sponge => 'Frota la esponja para burbujas extra',
          BathTool.shower => 'Dirige el agua hacia la espuma',
          BathTool.towel => 'Seca suavemente y dale brillo al pelaje',
        },
        textAlign: TextAlign.center,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      LinearProgressIndicator(
        value: _scrub < .8 ? _scrub : _rinse,
        minHeight: 8,
        borderRadius: BorderRadius.circular(8),
        color: _scrub < .8 ? const Color(0xffdf9bb9) : const Color(0xff65b8c7),
      ),
      const SizedBox(height: 12),
      const Text(
        'Usa jabón o esponja para hacer espuma, regadera para enjuagar y toalla para secar.',
        textAlign: TextAlign.center,
        style: TextStyle(color: Color(0xff657f75)),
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
  final String label;
  final int value;
  final IconData icon;
  final Color color;
  const _Need({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });
  @override
  Widget build(BuildContext context) => Expanded(
    child: Semantics(
      label: '$label: $value de 100',
      child: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 21),
            const SizedBox(height: 5),
            Text(label, style: const TextStyle(fontSize: 11)),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: value / 100,
              color: color,
              backgroundColor: color.withValues(alpha: .15),
              minHeight: 5,
              borderRadius: BorderRadius.circular(5),
            ),
            const SizedBox(height: 3),
            Text(
              '$value%',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    ),
  );
}
