import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'app_theme.dart';
import 'audio_settings_panel.dart';
import 'cat_selector.dart';
import 'coin_badge.dart';
import 'care_space_art.dart';
import 'cat_character.dart';
import 'cat_clothing.dart';
import 'house_items.dart';
import 'house_items_layer.dart';
import 'house_day_cycle.dart';
import 'house_decor_art.dart';
import 'motion_accents.dart';
import 'store.dart';

enum WardrobeCategory {
  allClothes,
  accessories,
  neck,
  head,
  eyes,
  body;

  String get label => switch (this) {
    WardrobeCategory.allClothes => 'Todo',
    WardrobeCategory.accessories => 'Accesorios',
    WardrobeCategory.neck => 'Collares',
    WardrobeCategory.head => 'Gorros',
    // Glasses and the Santa beard share this place on the cat.
    WardrobeCategory.eyes => 'Cara',
    WardrobeCategory.body => 'Poleras',
  };

  IconData get icon => switch (this) {
    WardrobeCategory.allClothes => Icons.checkroom_rounded,
    WardrobeCategory.accessories => Icons.auto_awesome_rounded,
    WardrobeCategory.neck => Icons.pets_rounded,
    WardrobeCategory.head => Icons.style_rounded,
    WardrobeCategory.eyes => Icons.face_rounded,
    WardrobeCategory.body => Icons.dry_cleaning_rounded,
  };

  bool matches(CatClothing item) => switch (this) {
    WardrobeCategory.allClothes => true,
    WardrobeCategory.accessories => item.slot != ClothingSlot.body,
    WardrobeCategory.neck => item.slot == ClothingSlot.neck,
    WardrobeCategory.head => item.slot == ClothingSlot.head,
    WardrobeCategory.eyes => item.slot == ClothingSlot.eyes,
    WardrobeCategory.body => item.slot == ClothingSlot.body,
  };
}

/// Interactive fitting room and categorized closet shown when opening Ropa.
class WardrobeStudio extends StatelessWidget {
  final GameStore store;
  final CatKind cat;
  final double turn;
  final CatOutfit displayedOutfit;
  final CatOutfit savedOutfit;
  final bool hasLiveTrial;
  final bool hasPendingChanges;
  final CatClothing? selectedItem;
  final WardrobeCategory category;
  final bool onlyOwned;
  final Animation<double> dressAnimation;
  final CatOutfit? previousOutfit;
  final String statusMessage;
  final bool statusIsError;
  final DateTime Function()? clock;
  final GlobalKey stageKey;
  final VoidCallback onBackToHouse;
  final ValueChanged<CatKind> onSelectCat;
  final ValueChanged<double> onTurnChanged;
  final ValueChanged<WardrobeCategory> onCategoryChanged;
  final ValueChanged<bool> onOnlyOwnedChanged;
  final ValueChanged<CatClothing> onTapItem;
  final ValueChanged<CatClothing> onBuyItem;
  final VoidCallback onClearTrial;
  final VoidCallback onApply;

  /// Coins that applying will spend on clothes still being tried on.
  final int applyCost;
  final VoidCallback onReset;
  final VoidCallback onUndress;
  final VoidCallback onPetCat;

  /// Dresses the other cat the same; null when there is nothing to copy.
  final VoidCallback? onMatchBoth;
  final bool embedInOuterScroll;
  final VoidCallback? onDecorate;
  final Widget? overlay;
  final Widget Function(Map<DecorSlot, Rect> fixed)? itemsEditor;

  const WardrobeStudio({
    super.key,
    required this.store,
    required this.cat,
    required this.turn,
    required this.displayedOutfit,
    required this.savedOutfit,
    required this.hasLiveTrial,
    required this.hasPendingChanges,
    required this.selectedItem,
    required this.category,
    required this.onlyOwned,
    required this.dressAnimation,
    required this.previousOutfit,
    required this.statusMessage,
    this.statusIsError = false,
    required this.stageKey,
    this.clock,
    required this.onBackToHouse,
    required this.onSelectCat,
    required this.onTurnChanged,
    required this.onCategoryChanged,
    required this.onOnlyOwnedChanged,
    required this.onTapItem,
    required this.onBuyItem,
    required this.onClearTrial,
    required this.onApply,
    this.applyCost = 0,
    required this.onReset,
    required this.onUndress,
    required this.onPetCat,
    this.onMatchBoth,
    this.embedInOuterScroll = false,
    this.onDecorate,
    this.overlay,
    this.itemsEditor,
  });

  CatCare get _care => store.catCare;
  String get _catName => cat == CatKind.lady ? 'Lady' : 'Maru';

  List<CatClothing> get _filteredItems => [
    for (final item in catWardrobe)
      if (category.matches(item) && (!onlyOwned || _care.ownsClothing(item)))
        item,
  ];

  bool _isPreviewing(CatClothing item) =>
      displayedOutfit.at(item.slot) == item.id &&
      savedOutfit.at(item.slot) != item.id &&
      !_care.ownsClothing(item);

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final items = _filteredItems;
    final needs = _care.needs(cat);
    final compactDock =
        MediaQuery.textScalerOf(context).scale(1.0) > 1.35 ||
        MediaQuery.sizeOf(context).height < 680;

    Widget mobileContent() => Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _FittingRoomPanel(
            decor: _care.decor(HouseRoom.wardrobe),
            overlay: overlay,
            itemsEditor: itemsEditor,
            stageKey: stageKey,
            cat: cat,
            catName: _catName,
            turn: turn,
            displayedOutfit: displayedOutfit,
            previousOutfit: previousOutfit,
            hasLiveTrial: hasLiveTrial,
            hasPendingChanges: hasPendingChanges,
            dressAnimation: dressAnimation,
            clock: clock,
            reduced: reduced,
            compact: true,
            onSelectCat: onSelectCat,
            onTurnChanged: onTurnChanged,
            onPetCat: onPetCat,
          ),
          if (compactDock) ...[
            const SizedBox(height: 10),
            _SelectedItemCard(
              item: selectedItem,
              catName: _catName,
              care: _care,
              coins: store.coins,
              isPreviewing:
                  selectedItem != null && _isPreviewing(selectedItem!),
              isEquipped:
                  selectedItem != null &&
                  _care.outfit(cat).at(selectedItem!.slot) == selectedItem!.id,
              // The dock below already says the errors.
              statusMessage: statusIsError ? '' : statusMessage,
              reduced: reduced,
              onBuyItem: onBuyItem,
              onClearTrial: onClearTrial,
            ),
          ],
          const SizedBox(height: 12),
          _ClosetInventoryPanel(
            items: items,
            category: category,
            onlyOwned: onlyOwned,
            care: _care,
            coins: store.coins,
            cat: cat,
            displayedOutfit: displayedOutfit,
            selectedItem: selectedItem,
            independentScroll: false,
            reduced: reduced,
            onCategoryChanged: onCategoryChanged,
            onOnlyOwnedChanged: onOnlyOwnedChanged,
            onTapItem: onTapItem,
            onUndress: onUndress,
            onMatchBoth: onMatchBoth,
          ),
        ],
      ),
    );

    if (embedInOuterScroll) {
      return DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xfffaf3eb), Color(0xfff7eef5), Color(0xfff4eef8)],
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _WardrobeBackdropPainter()),
              ),
            ),
            mobileContent(),
          ],
        ),
      );
    }

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xfffaf3eb), Color(0xfff7eef5), Color(0xfff4eef8)],
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _WardrobeBackdropPainter()),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                WardrobeTopBar(
                  needs: needs,
                  onBack: onBackToHouse,
                  onDecorate: onDecorate,
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, bounds) {
                      final wideTablet =
                          bounds.maxWidth >= 720 && bounds.maxHeight >= 520;
                      if (wideTablet) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                flex: 5,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Expanded(
                                      child: _FittingRoomPanel(
                                        decor: _care.decor(HouseRoom.wardrobe),
                                        overlay: overlay,
                                        itemsEditor: itemsEditor,
                                        stageKey: stageKey,
                                        cat: cat,
                                        catName: _catName,
                                        turn: turn,
                                        displayedOutfit: displayedOutfit,
                                        previousOutfit: previousOutfit,
                                        hasLiveTrial: hasLiveTrial,
                                        hasPendingChanges: hasPendingChanges,
                                        dressAnimation: dressAnimation,
                                        clock: clock,
                                        reduced: reduced,
                                        onSelectCat: onSelectCat,
                                        onTurnChanged: onTurnChanged,
                                        onPetCat: onPetCat,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    _SelectedItemCard(
                                      item: selectedItem,
                                      catName: _catName,
                                      care: _care,
                                      coins: store.coins,
                                      isPreviewing:
                                          selectedItem != null &&
                                          _isPreviewing(selectedItem!),
                                      isEquipped:
                                          selectedItem != null &&
                                          _care
                                                  .outfit(cat)
                                                  .at(selectedItem!.slot) ==
                                              selectedItem!.id,
                                      // With a garment on the card, the message
                                      // goes next to «Aplicar»: this side is full.
                                      statusMessage: selectedItem == null
                                          ? statusMessage
                                          : '',
                                      statusIsError: statusIsError,
                                      reduced: reduced,
                                      onBuyItem: onBuyItem,
                                      onClearTrial: onClearTrial,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 18),
                              Expanded(
                                flex: 6,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Expanded(
                                      child: _ClosetInventoryPanel(
                                        items: items,
                                        category: category,
                                        onlyOwned: onlyOwned,
                                        care: _care,
                                        coins: store.coins,
                                        cat: cat,
                                        displayedOutfit: displayedOutfit,
                                        selectedItem: selectedItem,
                                        independentScroll: true,
                                        reduced: reduced,
                                        onCategoryChanged: onCategoryChanged,
                                        onOnlyOwnedChanged: onOnlyOwnedChanged,
                                        onTapItem: onTapItem,
                                        onUndress: onUndress,
                                        onMatchBoth: onMatchBoth,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    if (selectedItem != null &&
                                        statusMessage.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 8,
                                        ),
                                        child: _StatusLine(
                                          statusMessage,
                                          isError: statusIsError,
                                        ),
                                      ),
                                    _StudioActionBar(
                                      hasLiveTrial: hasLiveTrial,
                                      hasPendingChanges: hasPendingChanges,
                                      onReset: onReset,
                                      onApply: onApply,
                                      applyCost: applyCost,
                                      onClearTrial: onClearTrial,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      return SingleChildScrollView(child: mobileContent());
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class WardrobeTopBar extends StatelessWidget {
  final CatNeeds needs;
  final VoidCallback onBack;
  final VoidCallback? onDecorate;
  const WardrobeTopBar({
    super.key,
    required this.needs,
    required this.onBack,
    this.onDecorate,
  });

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 660;
    final canPop = Navigator.canPop(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(compact ? 10 : 18, 8, compact ? 10 : 18, 6),
      child: Row(
        children: [
          if (canPop) ...[
            Material(
              color: Colors.white.withValues(alpha: .92),
              shape: const CircleBorder(),
              elevation: 1,
              shadowColor: const Color(0x22685375),
              child: const SizedBox(
                width: 48,
                height: 48,
                child: BackButton(color: Color(0xff4a3d58)),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            flex: 4,
            child: Tooltip(
              message: 'Volver a La casita',
              child: Material(
                color: Colors.white.withValues(alpha: .88),
                borderRadius: BorderRadius.circular(24),
                elevation: canPop ? 0 : 1,
                shadowColor: const Color(0x22685375),
                child: InkWell(
                  key: const ValueKey('wardrobe-back'),
                  borderRadius: BorderRadius.circular(24),
                  onTap: onBack,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: const Color(0xffede2f2)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!canPop) ...[
                          const Icon(
                            Icons.arrow_back_rounded,
                            size: 18,
                            color: Color(0xff4a3d58),
                          ),
                          const SizedBox(width: 6),
                        ],
                        const Icon(
                          Icons.home_rounded,
                          size: 19,
                          color: Color(0xff776c8f),
                        ),
                        const SizedBox(width: 6),
                        const Flexible(
                          child: Text(
                            'La casita',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: Color(0xff463b54),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (!compact) ...[
            const Spacer(),
            _TopNeedPill(
              icon: Icons.restaurant_rounded,
              label: 'Comida',
              value: needs.food,
              color: const Color(0xffe6b34b),
            ),
            const SizedBox(width: 8),
            _TopNeedPill(
              icon: Icons.water_drop_rounded,
              label: 'Limpieza',
              value: needs.clean,
              color: const Color(0xff52b5da),
            ),
            const SizedBox(width: 8),
            _TopNeedPill(
              icon: Icons.favorite_rounded,
              label: 'Cariño',
              value: needs.happy,
              color: const Color(0xffe57ea4),
            ),
          ],
          const Spacer(),
          if (onDecorate != null) ...[
            Material(
              color: Colors.white.withValues(alpha: .88),
              shape: const CircleBorder(),
              child: IconButton(
                key: const ValueKey('care-decorate'),
                tooltip: 'Decorar el ropero',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                color: const Color(0xff4a3d58),
                onPressed: onDecorate,
                icon: const Icon(Icons.format_paint_rounded),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Material(
            color: Colors.white.withValues(alpha: .88),
            shape: const CircleBorder(),
            child: const AudioSettingsButton(),
          ),
        ],
      ),
    );
  }
}

class _TopNeedPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final int value;
  final Color color;
  const _TopNeedPill({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .9),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xffece1f0)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x106a5275),
          blurRadius: 8,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xff6b6077),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '$value%',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: Color(0xff3e334c),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),
            SizedBox(
              width: 66,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: (value / 100).clamp(0.0, 1.0),
                  minHeight: 5,
                  backgroundColor: const Color(0xfff1ebf4),
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _FittingRoomPanel extends StatelessWidget {
  final RoomDecor decor;
  final Widget? overlay;
  final Widget Function(Map<DecorSlot, Rect> fixed)? itemsEditor;
  final GlobalKey stageKey;
  final CatKind cat;
  final String catName;
  final double turn;
  final CatOutfit displayedOutfit;
  final CatOutfit? previousOutfit;
  final bool hasLiveTrial;
  final bool hasPendingChanges;
  final Animation<double> dressAnimation;
  final DateTime Function()? clock;
  final bool reduced;
  final bool compact;
  final ValueChanged<CatKind> onSelectCat;
  final ValueChanged<double> onTurnChanged;
  final VoidCallback onPetCat;

  const _FittingRoomPanel({
    required this.decor,
    this.overlay,
    this.itemsEditor,
    required this.stageKey,
    required this.cat,
    required this.catName,
    required this.turn,
    required this.displayedOutfit,
    required this.previousOutfit,
    required this.hasLiveTrial,
    required this.hasPendingChanges,
    required this.dressAnimation,
    this.clock,
    required this.reduced,
    this.compact = false,
    required this.onSelectCat,
    required this.onTurnChanged,
    required this.onPetCat,
  });

  @override
  Widget build(BuildContext context) => HouseDayCycle(
    clock: clock,
    builder: (context, light) {
      final (dayLabel, dayIcon) = switch (light.period) {
        HousePeriod.dawn => ('Amanecer', Icons.wb_twilight_rounded),
        HousePeriod.day => ('Día', Icons.wb_sunny_rounded),
        HousePeriod.dusk => ('Atardecer', Icons.wb_twilight_rounded),
        HousePeriod.night => ('Noche', Icons.nightlight_round),
      };
      final bgTop = light.period == HousePeriod.night
          ? const Color(0xfff3ecf9)
          : const Color(0xfffef8f4);
      final bgBottom = light.period == HousePeriod.night
          ? const Color(0xffeae0f3)
          : const Color(0xfff5ebf6);

      return Container(
        key: stageKey,
        padding: EdgeInsets.all(compact ? 12 : 16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              decorWall(bgTop, decor.palette),
              decorWall(bgBottom, decor.palette),
            ],
          ),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: Colors.white, width: 1.8),
          boxShadow: const [
            BoxShadow(
              color: Color(0x16715780),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _CatSwitcherPill(
                  cat: cat,
                  dayLabel: dayLabel,
                  dayIcon: dayIcon,
                  onSelectCat: onSelectCat,
                ),
                _FittingStatusBadge(
                  hasLiveTrial: hasLiveTrial,
                  hasPendingChanges: hasPendingChanges,
                ),
              ],
            ),
            if (compact) const SizedBox(height: 8) else const Spacer(flex: 1),
            LayoutBuilder(
              builder: (context, bounds) {
                final catSize = compact
                    ? math.min(182.0, bounds.maxWidth * .54)
                    : math.min(228.0, bounds.maxWidth * .58);
                final scene = Size(bounds.maxWidth, catSize + 28);
                final cornerWidth = (bounds.maxWidth - catSize) * .42;
                final cornerAt = shifted(
                  Rect.fromLTWH(
                    0,
                    catSize * .44 + 22,
                    cornerWidth,
                    catSize * .56,
                  ),
                  decor.moved[DecorSlot.corner],
                  scene,
                );
                return SizedBox.fromSize(
                  size: scene,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned.fromRect(
                        rect: cornerAt,
                        child: HouseCorner(
                          kind: decor.corner,
                          accent: decorAccent(decor.palette),
                          width: cornerWidth,
                          height: catSize * .56,
                          light: light,
                        ),
                      ),
                      Positioned.fill(
                        child: HouseItemsView(
                          decor.items,
                          accent: decorAccent(decor.palette),
                          night: light.night,
                        ),
                      ),
                      // Soft ambient spotlight behind the cat.
                      Container(
                        width: catSize * 1.15,
                        height: catSize * 1.15,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              Colors.white.withValues(alpha: .88),
                              const Color(0xffefe2f6).withValues(alpha: .35),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                      // Turquoise pedestal platform beneath the character.
                      Positioned(
                        bottom: 2,
                        child: CustomPaint(
                          size: Size(catSize * .92, 46),
                          painter: const _PedestalPainter(),
                        ),
                      ),
                      // Draggable 360-degree character fitting view.
                      AnimatedBuilder(
                        animation: dressAnimation,
                        builder: (context, _) {
                          return TweenAnimationBuilder<double>(
                            tween: _TurnTween(turn),
                            duration: reduced
                                ? Duration.zero
                                : const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            builder: (context, animatedTurn, _) => GestureDetector(
                              key: const ValueKey('care-pelaje'),
                              onHorizontalDragUpdate: (d) => onTurnChanged(
                                // Past the back it goes on around, without a stop.
                                ((turn + d.delta.dx / (catSize * .52) + 1) %
                                        2) -
                                    1,
                              ),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  AnimatedSwitcher(
                                    duration: reduced
                                        ? Duration.zero
                                        : const Duration(milliseconds: 260),
                                    transitionBuilder: (child, anim) =>
                                        FadeTransition(
                                          opacity: anim,
                                          child: ScaleTransition(
                                            scale: Tween(
                                              begin: .94,
                                              end: 1.0,
                                            ).animate(anim),
                                            child: child,
                                          ),
                                        ),
                                    child: Transform.translate(
                                      key: ValueKey(cat),
                                      offset: Offset(
                                        0,
                                        -math.sin(
                                              dressAnimation.value * math.pi,
                                            ) *
                                            5,
                                      ),
                                      child: CatActor(
                                        key: ValueKey('care-cat-${cat.name}'),
                                        cat: cat,
                                        size: catSize,
                                        active: true,
                                        showLabel: false,
                                        turn: animatedTurn,
                                        outfit: displayedOutfit,
                                        onPet: onPetCat,
                                      ),
                                    ),
                                  ),
                                  if (dressAnimation.isAnimating && !reduced)
                                    IgnorePointer(
                                      child: CustomPaint(
                                        size: Size.square(catSize),
                                        painter: DressingSparklesPainter(
                                          dressAnimation.value,
                                        ),
                                      ),
                                    ),
                                  if (dressAnimation.isAnimating && !reduced)
                                    Positioned.fill(
                                      child: MotionAccent(
                                        progress: dressAnimation.value,
                                        motif: cat == CatKind.maru
                                            ? MotionMotif.ribbon
                                            : MotionMotif.glint,
                                        color: const Color(0xff9d73c3),
                                        origin: const Alignment(.52, .15),
                                        variant: cat.index,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      Positioned(
                        left: 4,
                        child: _TurnArrowButton(
                          key: const ValueKey('wardrobe-turn-left'),
                          icon: Icons.chevron_left_rounded,
                          tooltip: 'Girar a la izquierda',
                          onTap: () {
                            final next = turn - 0.48;
                            onTurnChanged(
                              next < -1.0 ? 1.0 : next.clamp(-1.0, 1.0),
                            );
                          },
                        ),
                      ),
                      Positioned(
                        right: 4,
                        child: _TurnArrowButton(
                          key: const ValueKey('wardrobe-turn-right'),
                          icon: Icons.chevron_right_rounded,
                          tooltip: 'Girar a la derecha',
                          onTap: () {
                            final next = turn + 0.48;
                            onTurnChanged(
                              next > 1.0 ? -1.0 : next.clamp(-1.0, 1.0),
                            );
                          },
                        ),
                      ),
                      if (itemsEditor != null)
                        Positioned.fill(
                          child: itemsEditor!({
                            if (decor.corner != 'none')
                              DecorSlot.corner: cornerAt,
                          }),
                        )
                      else if (overlay != null)
                        Positioned.fill(child: overlay!),
                    ],
                  ),
                );
              },
            ),
            if (compact) const SizedBox(height: 8) else const Spacer(flex: 1),
            _OrientationControlBar(turn: turn, onChanged: onTurnChanged),
          ],
        ),
      );
    },
  );
}

class _CatSwitcherPill extends StatelessWidget {
  final CatKind cat;
  final String dayLabel;
  final IconData dayIcon;
  final ValueChanged<CatKind> onSelectCat;
  const _CatSwitcherPill({
    required this.cat,
    required this.dayLabel,
    required this.dayIcon,
    required this.onSelectCat,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .94),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: const Color(0xffeadff0)),
    ),
    child: Wrap(
      spacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        CatSelector(
          selected: cat,
          keyPrefix: 'wardrobe-cat-',
          onSelected: onSelectCat,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(dayIcon, size: 14, color: const Color(0xff7d6f8e)),
              const SizedBox(width: 4),
              Text(
                dayLabel,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xff6f6280),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

Duration _calm(BuildContext context, int milliseconds) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: milliseconds);

/// One option of a group: says which one is chosen, not only by its color.
class _Choice extends StatelessWidget {
  const _Choice({
    super.key,
    required this.selected,
    required this.radius,
    required this.onTap,
    required this.child,
  });
  final bool selected;
  final double radius;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        child: child,
      ),
    ),
  );
}

class _FittingStatusBadge extends StatelessWidget {
  final bool hasLiveTrial;
  final bool hasPendingChanges;
  const _FittingStatusBadge({
    required this.hasLiveTrial,
    required this.hasPendingChanges,
  });

  @override
  Widget build(BuildContext context) {
    final (label, bg, fg, icon) = hasLiveTrial
        ? (
            'Probando en vivo',
            const Color(0xffefe6fc),
            const Color(0xff5b3d96),
            Icons.visibility_rounded,
          )
        : hasPendingChanges
        ? (
            'Listo para aplicar',
            const Color(0xffe1f6f1),
            const Color(0xff1b6356),
            Icons.auto_awesome_rounded,
          )
        : (
            'Conjunto equipado',
            const Color(0xfff5eef8),
            const Color(0xff665779),
            Icons.check_circle_outline_rounded,
          );
    return AnimatedContainer(
      duration: _calm(context, 220),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: .28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TurnArrowButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  const _TurnArrowButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: Colors.white.withValues(alpha: .94),
      shape: const CircleBorder(),
      elevation: 2,
      shadowColor: const Color(0x1f644d75),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(icon, size: 28, color: const Color(0xff4a3e5a)),
        ),
      ),
    ),
  );
}

/// Turns by the short way: from the back to the other side it does not spin
/// through the front. -1 and 1 are both the back.
class _TurnTween extends Tween<double> {
  _TurnTween(double end) : super(end: end);
  static double _wrap(double v) => (v + 1) % 2 - 1;
  @override
  double lerp(double t) =>
      t == 1 ? end! : _wrap(begin! + _wrap(end! - begin!) * t);
}

class _OrientationControlBar extends StatelessWidget {
  final double turn;
  final ValueChanged<double> onChanged;
  const _OrientationControlBar({required this.turn, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final isBack = turn.abs() > 0.65;
    final isProfile = !isBack && turn.abs() >= 0.25;
    final isFront = !isBack && !isProfile;

    Widget angleChip({
      required Key key,
      required String label,
      required IconData icon,
      required double target,
      required bool selected,
    }) => _Choice(
      key: key,
      radius: 18,
      selected: selected,
      onTap: () => onChanged(target),
      child: AnimatedContainer(
        duration: _calm(context, 180),
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? const Color(0xffdcf5ef) : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? const Color(0xff57bda9) : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected
                  ? const Color(0xff195a4f)
                  : const Color(0xff776b89),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                color: selected
                    ? const Color(0xff195a4f)
                    : const Color(0xff6b5e7c),
              ),
            ),
          ],
        ),
      ),
    );

    final bar = Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .94),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xffebdff1)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12715780),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          angleChip(
            key: const ValueKey('turn-front'),
            label: 'Frente',
            icon: Icons.pets_rounded,
            target: 0.0,
            selected: isFront,
          ),
          angleChip(
            key: const ValueKey('turn-profile'),
            label: 'Perfil',
            icon: Icons.switch_left_rounded,
            target: 0.48,
            selected: isProfile,
          ),
          angleChip(
            key: const ValueKey('turn-back'),
            label: 'Espalda',
            icon: Icons.flip_camera_android_rounded,
            target: 1.0,
            selected: isBack,
          ),
        ],
      ),
    );
    // Large text scrolls sideways; shrinking it made the chips too small.
    return MediaQuery.textScalerOf(context).scale(1) > 1.3
        ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: bar)
        : FittedBox(fit: BoxFit.scaleDown, child: bar);
  }
}

class WardrobeMobileDock extends StatelessWidget {
  final GameStore store;
  final CatKind cat;
  final CatOutfit displayedOutfit;
  final CatClothing? selectedItem;
  final bool hasLiveTrial;
  final bool hasPendingChanges;
  final String statusMessage;
  final bool statusIsError;
  final ValueChanged<CatClothing> onBuyItem;
  final VoidCallback onClearTrial;
  final VoidCallback onReset;
  final VoidCallback onApply;

  /// Coins that applying will spend on clothes still being tried on.
  final int applyCost;

  const WardrobeMobileDock({
    super.key,
    required this.store,
    required this.cat,
    required this.displayedOutfit,
    required this.selectedItem,
    required this.hasLiveTrial,
    required this.hasPendingChanges,
    required this.statusMessage,
    this.statusIsError = false,
    required this.onBuyItem,
    required this.onClearTrial,
    required this.onReset,
    required this.onApply,
    this.applyCost = 0,
  });

  @override
  Widget build(BuildContext context) {
    final care = store.catCare;
    final catName = cat == CatKind.lady ? 'Lady' : 'Maru';
    final reduced = MediaQuery.disableAnimationsOf(context);
    final compact =
        MediaQuery.textScalerOf(context).scale(1.0) > 1.35 ||
        MediaQuery.sizeOf(context).height < 680;
    final item = selectedItem;
    final isPreviewing =
        item != null &&
        displayedOutfit.at(item.slot) == item.id &&
        care.outfit(cat).at(item.slot) != item.id &&
        !care.ownsClothing(item);
    final isEquipped =
        item != null && care.outfit(cat).at(item.slot) == item.id;

    return Container(
      padding: EdgeInsets.fromLTRB(12, compact ? 6 : 8, 12, compact ? 8 : 10),
      decoration: const BoxDecoration(
        color: Color(0xfffaf3eb),
        border: Border(top: BorderSide(color: Color(0xffeadff1), width: 1.2)),
        boxShadow: [
          BoxShadow(
            color: Color(0x146d5478),
            blurRadius: 12,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!compact) ...[
            _SelectedItemCard(
              item: item,
              catName: catName,
              care: care,
              coins: store.coins,
              isPreviewing: isPreviewing,
              isEquipped: isEquipped,
              statusMessage: statusMessage,
              statusIsError: statusIsError,
              reduced: reduced,
              compact: false,
              onBuyItem: onBuyItem,
              onClearTrial: onClearTrial,
            ),
            const SizedBox(height: 8),
          ] else if (statusIsError)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _StatusLine(statusMessage, isError: true),
            ),
          _StudioActionBar(
            hasLiveTrial: hasLiveTrial,
            hasPendingChanges: hasPendingChanges,
            onReset: onReset,
            onApply: onApply,
            applyCost: applyCost,
            onClearTrial: onClearTrial,
          ),
        ],
      ),
    );
  }
}

class _SelectedItemCard extends StatelessWidget {
  final CatClothing? item;
  final String catName;
  final CatCare care;
  final int coins;
  final bool isPreviewing;
  final bool isEquipped;
  final String statusMessage;
  final bool statusIsError;
  final bool reduced;
  final bool compact;
  final ValueChanged<CatClothing> onBuyItem;
  final VoidCallback onClearTrial;

  const _SelectedItemCard({
    required this.item,
    required this.catName,
    required this.care,
    required this.coins,
    required this.isPreviewing,
    required this.isEquipped,
    required this.statusMessage,
    this.statusIsError = false,
    required this.reduced,
    this.compact = false,
    required this.onBuyItem,
    required this.onClearTrial,
  });

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: reduced ? Duration.zero : const Duration(milliseconds: 220),
    transitionBuilder: (child, anim) => FadeTransition(
      opacity: anim,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, .06),
          end: Offset.zero,
        ).animate(anim),
        child: child,
      ),
    ),
    child: Container(
      key: ValueKey(item?.id ?? 'summary-$statusMessage'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .93),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isPreviewing
              ? const Color(0xff9a79d8)
              : const Color(0xffe9ddf0),
          width: isPreviewing ? 1.6 : 1.1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12715780),
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: item == null
          ? Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xfff4ecf9),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.checkroom_rounded,
                    color: Color(0xff725799),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Vestidor de $catName',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          color: Color(0xff3e314e),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        statusMessage,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xff6b5e7c),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            )
          : _buildDetails(context, item!),
    ),
  );

  Widget _buildDetails(BuildContext context, CatClothing garment) {
    final owned = care.ownsClothing(garment);
    final affordable = coins >= garment.price;
    final shortfall = garment.price - coins;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 54,
              height: 54,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: isPreviewing
                    ? const Color(0xfff2ebfc)
                    : const Color(0xfffaf3f6),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xffeadff1)),
              ),
              child: ClothingPreviewIcon(item: garment, size: 42),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        garment.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                          color: Color(0xff392d48),
                        ),
                      ),
                      if (isPreviewing)
                        _MiniTag(
                          label: 'Probando en vivo',
                          bg: const Color(0xffece2fc),
                          fg: const Color(0xff5b3d96),
                        )
                      else if (isEquipped)
                        _MiniTag(
                          label: 'Equipada',
                          bg: const Color(0xffdcf5ef),
                          fg: const Color(0xff1b6356),
                        )
                      else if (owned)
                        _MiniTag(
                          label: 'Tuya',
                          bg: const Color(0xfff3edf8),
                          fg: const Color(0xff614e7b),
                        ),
                      if (garment.casinoExclusive && !owned)
                        _MiniTag(
                          label: 'Lucky Palace',
                          bg: const Color(0xfffff2d4),
                          fg: const Color(0xff896018),
                        )
                      else if (!owned)
                        _MiniTag(
                          label: '${garment.price} monedas',
                          bg: const Color(0xfffff4df),
                          fg: const Color(0xff845b1a),
                        ),
                    ],
                  ),
                  if (!compact) ...[
                    const SizedBox(height: 3),
                    Text(
                      clothingDescription(garment),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xff6a5e7a),
                        height: 1.3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        if (statusMessage.isNotEmpty) ...[
          const SizedBox(height: 6),
          _StatusLine(statusMessage, isError: statusIsError),
        ],
        if (!owned || isPreviewing) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (garment.casinoExclusive && !owned)
                const Text(
                  'Exclusiva de Premios de Lucky Palace (solo vista previa)',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xff8a6121),
                  ),
                )
              else if (!owned)
                Text(
                  affordable
                      ? 'Saldo restante al comprar: ${coins - garment.price} monedas'
                      : 'Te faltan $shortfall monedas para comprarla',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: affordable
                        ? const Color(0xff1e6659)
                        : const Color(0xff925468),
                  ),
                ),
              if (isPreviewing)
                TextButton.icon(
                  key: const ValueKey('wardrobe-clear-try'),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: onClearTrial,
                  icon: const Icon(Icons.close_rounded, size: 16),
                  label: const Text('Quitar prueba'),
                ),
              if (!owned && !garment.casinoExclusive)
                FilledButton(
                  key: const ValueKey('wardrobe-buy-selected'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.green,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: affordable ? () => onBuyItem(garment) : null,
                  child: const Text('Comprar'),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// What just happened in the fitting room, or why it could not happen.
class _StatusLine extends StatelessWidget {
  final String text;
  final bool isError;
  const _StatusLine(this.text, {required this.isError});

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: isError,
    child: Text(
      text,
      key: isError ? const ValueKey('wardrobe-error') : null,
      style: TextStyle(
        fontSize: 12,
        height: 1.3,
        fontWeight: isError ? FontWeight.w800 : FontWeight.w400,
        color: isError ? const Color(0xff9c2f3f) : const Color(0xff6b5e7c),
      ),
    ),
  );
}

class _MiniTag extends StatelessWidget {
  final String label;
  final Color bg;
  final Color fg;
  const _MiniTag({required this.label, required this.bg, required this.fg});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      label,
      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: fg),
    ),
  );
}

class _ClosetInventoryPanel extends StatelessWidget {
  final List<CatClothing> items;
  final WardrobeCategory category;
  final bool onlyOwned;
  final CatCare care;
  final int coins;
  final CatKind cat;
  final CatOutfit displayedOutfit;
  final CatClothing? selectedItem;
  final bool independentScroll;
  final bool reduced;
  final ValueChanged<WardrobeCategory> onCategoryChanged;
  final ValueChanged<bool> onOnlyOwnedChanged;
  final ValueChanged<CatClothing> onTapItem;
  final VoidCallback onUndress;
  final VoidCallback? onMatchBoth;

  const _ClosetInventoryPanel({
    required this.items,
    required this.category,
    required this.onlyOwned,
    required this.care,
    required this.coins,
    required this.cat,
    required this.displayedOutfit,
    required this.selectedItem,
    required this.independentScroll,
    required this.reduced,
    required this.onCategoryChanged,
    required this.onOnlyOwnedChanged,
    required this.onTapItem,
    required this.onUndress,
    this.onMatchBoth,
  });

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .94),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white, width: 1.8),
        boxShadow: const [
          BoxShadow(
            color: Color(0x16715780),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Folder-style category tabs (Ropa, Accesorios, Collares, Gorros, Lentes, Poleras).
          Container(
            color: const Color(0xfff5eff8),
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final tab in WardrobeCategory.values)
                  _Choice(
                    key: ValueKey('wardrobe-tab-${tab.name}'),
                    radius: 16,
                    selected: category == tab,
                    onTap: () => onCategoryChanged(tab),
                    child: AnimatedContainer(
                      duration: reduced
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: category == tab
                            ? const Color(0xffccf3ec)
                            : Colors.white.withValues(alpha: .88),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: category == tab
                              ? const Color(0xff52bba7)
                              : const Color(0xffeadff1),
                          width: 1.4,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            tab.icon,
                            size: 16,
                            color: category == tab
                                ? const Color(0xff175b4f)
                                : const Color(0xff6b5d7b),
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              tab.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: category == tab
                                    ? FontWeight.w900
                                    : FontWeight.w700,
                                color: category == tab
                                    ? const Color(0xff175b4f)
                                    : const Color(0xff5d506e),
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
          // Status strip: owned count, coins, filter, undress shortcut.
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${care.clothesOwned}/${catWardrobe.length} tuyas · $coins monedas',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xff6c5f7d),
                  ),
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilterChip(
                      selected: onlyOwned,
                      label: const Text('Solo tuyas'),
                      selectedColor: const Color(0xffdcf6ef),
                      onSelected: onOnlyOwnedChanged,
                    ),
                    TextButton.icon(
                      key: const ValueKey('care-undress'),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: onUndress,
                      icon: const Icon(
                        Icons.cleaning_services_rounded,
                        size: 15,
                      ),
                      label: const Text('Quitar todo'),
                    ),
                    if (onMatchBoth != null)
                      TextButton.icon(
                        key: const ValueKey('care-match-both'),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: onMatchBoth,
                        icon: const Icon(Icons.favorite_rounded, size: 15),
                        label: const Text('¡Combinar a ambos!'),
                      ),
                  ],
                ),
              ],
            ),
          ),
          // Grid of clothing cards.
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Text(
                'No tienes prendas en esta categoría todavía.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xff6e627e)),
              ),
            )
          else if (independentScroll)
            Expanded(
              child: Scrollbar(
                thumbVisibility: true,
                radius: const Radius.circular(99),
                child: _buildGrid(context, textScale, shrinkWrap: false),
              ),
            )
          else
            _buildGrid(context, textScale, shrinkWrap: true),
        ],
      ),
    );
  }

  Widget _buildGrid(
    BuildContext context,
    double textScale, {
    required bool shrinkWrap,
  }) => LayoutBuilder(
    builder: (context, bounds) {
      final cols = bounds.maxWidth >= 520
          ? 4
          : bounds.maxWidth >= 340
          ? 3
          : 2;
      final extent = 132.0 + (textScale - 1.0).clamp(0.0, 2.0) * 86.0;

      Widget tileFor(CatClothing item) {
        final owned = care.ownsClothing(item);
        final savedEquipped = care.outfit(cat).at(item.slot) == item.id;
        final previewing = displayedOutfit.at(item.slot) == item.id && !owned;
        final selected = selectedItem?.id == item.id;
        return _GarmentTile(
          item: item,
          owned: owned,
          equipped: savedEquipped,
          previewing: previewing,
          selected: selected,
          affordable: coins >= item.price,
          reduced: reduced,
          onTap: () => onTapItem(item),
        );
      }

      if (shrinkWrap) {
        const gap = 10.0;
        const padH = 26.0; // left 12 + right 14
        final tileWidth = ((bounds.maxWidth - padH - gap * (cols - 1)) / cols)
            .clamp(80.0, 400.0);
        return TweenAnimationBuilder<double>(
          key: ValueKey('${category.name}-$onlyOwned-$cols-wrap'),
          tween: Tween(begin: reduced ? 1.0 : 0.0, end: 1.0),
          duration: reduced ? Duration.zero : const Duration(milliseconds: 200),
          builder: (context, opacity, child) =>
              Opacity(opacity: opacity, child: child),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 14, 14),
            child: Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final item in items)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      minWidth: tileWidth,
                      maxWidth: tileWidth,
                      minHeight: 122,
                    ),
                    child: tileFor(item),
                  ),
              ],
            ),
          ),
        );
      }

      return TweenAnimationBuilder<double>(
        key: ValueKey('${category.name}-$onlyOwned-$cols'),
        tween: Tween(begin: reduced ? 1.0 : 0.0, end: 1.0),
        duration: reduced ? Duration.zero : const Duration(milliseconds: 200),
        builder: (context, opacity, child) =>
            Opacity(opacity: opacity, child: child),
        child: GridView.builder(
          padding: const EdgeInsets.fromLTRB(12, 4, 14, 14),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            mainAxisExtent: extent,
          ),
          itemCount: items.length,
          itemBuilder: (context, index) => tileFor(items[index]),
        ),
      );
    },
  );
}

class _GarmentTile extends StatelessWidget {
  final CatClothing item;
  final bool owned;
  final bool equipped;
  final bool previewing;
  final bool selected;
  final bool affordable;
  final bool reduced;
  final VoidCallback onTap;

  const _GarmentTile({
    required this.item,
    required this.owned,
    required this.equipped,
    required this.previewing,
    required this.selected,
    required this.affordable,
    required this.reduced,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = equipped
        ? const Color(0xffe1f6f1)
        : previewing
        ? const Color(0xffefe7fc)
        : !owned && item.casinoExclusive
        ? const Color(0xfffff9ed)
        : !owned
        ? const Color(0xfffaf6fb)
        : const Color(0xfffffdfb);
    final border = equipped
        ? const Color(0xff42aa97)
        : previewing
        ? const Color(0xff8969c7)
        : selected
        ? const Color(0xffb592dd)
        : const Color(0xffeae0f0);

    return Semantics(
      button: true,
      selected: equipped || previewing,
      label:
          '${item.name}, ${equipped
              ? 'equipada'
              : previewing
              ? 'probando en vivo'
              : owned
              ? 'disponible'
              : item.casinoExclusive
              ? 'exclusiva de Lucky Palace'
              : '${item.price} monedas'}',
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          key: ValueKey('wear-${item.id}'),
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: AnimatedContainer(
            duration: reduced
                ? Duration.zero
                : const Duration(milliseconds: 180),
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: border,
                width: (equipped || previewing || selected) ? 2 : 1.2,
              ),
              boxShadow: (equipped || previewing)
                  ? [
                      BoxShadow(
                        color: border.withValues(alpha: .18),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Stack(
              children: [
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(height: 6),
                    Opacity(
                      opacity: owned || previewing || affordable ? 1.0 : .78,
                      child: ClothingPreviewIcon(item: item, size: 46),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                        color: Color(0xff3e324d),
                      ),
                    ),
                    const SizedBox(height: 3),
                    if (previewing)
                      const Text(
                        'Prueba',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: Color(0xff6747a8),
                        ),
                      )
                    else if (owned)
                      Text(
                        equipped ? 'Puesta' : 'Tuya',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: equipped
                              ? const Color(0xff1b6356)
                              : const Color(0xff776989),
                        ),
                      )
                    else if (item.casinoExclusive)
                      const Text(
                        'Lucky Palace',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Color(0xff92641a),
                        ),
                      )
                    else
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (affordable)
                              const CoinIcon(size: 13)
                            else
                              const Icon(
                                Icons.lock_outline_rounded,
                                size: 12,
                                color: Color(0xff8e7c96),
                              ),
                            const SizedBox(width: 3),
                            Text(
                              chileanNumber(item.price),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: affordable
                                    ? const Color(0xff7f5718)
                                    : const Color(0xff7c6e8a),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  child: equipped
                      ? Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            color: Color(0xff299c85),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            size: 13,
                            color: Colors.white,
                          ),
                        )
                      : previewing
                      ? Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            color: Color(0xff7d5bc2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.visibility_rounded,
                            size: 13,
                            color: Colors.white,
                          ),
                        )
                      : !owned && item.casinoExclusive
                      ? const Icon(
                          Icons.workspace_premium_rounded,
                          size: 16,
                          color: Color(0xffd69d33),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StudioActionBar extends StatelessWidget {
  final bool hasLiveTrial;
  final bool hasPendingChanges;
  final VoidCallback onReset;
  final VoidCallback onApply;

  /// Coins that applying will spend on clothes still being tried on.
  final int applyCost;
  final VoidCallback onClearTrial;

  const _StudioActionBar({
    required this.hasLiveTrial,
    required this.hasPendingChanges,
    required this.onReset,
    required this.onApply,
    this.applyCost = 0,
    required this.onClearTrial,
  });

  @override
  Widget build(BuildContext context) {
    final buying = applyCost > 0;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(24),
    );
    final reset = OutlinedButton.icon(
      key: const ValueKey('wardrobe-reset'),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        backgroundColor: Colors.white.withValues(alpha: .94),
        foregroundColor: const Color(0xff493c57),
        side: const BorderSide(color: Color(0xffdfd2e9), width: 1.4),
        shape: shape,
      ),
      onPressed: (hasLiveTrial || hasPendingChanges) ? onReset : null,
      icon: const Icon(Icons.refresh_rounded, size: 19),
      label: const FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          'Restablecer',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
    );
    final apply = FilledButton.icon(
      key: const ValueKey('wardrobe-apply'),
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        backgroundColor: AppColors.green,
        foregroundColor: Colors.white,
        shape: shape,
      ),
      onPressed: onApply,
      icon: Icon(
        buying ? Icons.shopping_bag_outlined : Icons.check_rounded,
        size: 20,
      ),
      label: buying
          ? Text(
              'Comprar y aplicar ($applyCost monedas)',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800),
            )
          : const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'Aplicar',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
    );
    // The price needs a full line, so the buttons go one above the other.
    if (buying) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [apply, const SizedBox(height: 8), reset],
      );
    }
    return Row(
      children: [
        Expanded(child: reset),
        const SizedBox(width: 10),
        Expanded(child: apply),
      ],
    );
  }
}

class _PedestalPainter extends CustomPainter {
  const _PedestalPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // Soft ambient shadow beneath platform.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * .5, h * .82),
        width: w * .96,
        height: h * .34,
      ),
      Paint()..color = const Color(0x1f624c72),
    );
    // Cylinder side body.
    final baseRect = Rect.fromLTWH(w * .08, h * .28, w * .84, h * .50);
    final sidePath = Path()
      ..moveTo(baseRect.left, h * .38)
      ..lineTo(baseRect.left, h * .64)
      ..arcToPoint(
        Offset(baseRect.right, h * .64),
        radius: Radius.elliptical(w * .42, h * .24),
        clockwise: false,
      )
      ..lineTo(baseRect.right, h * .38)
      ..close();
    canvas.drawPath(
      sidePath,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xff9ad6cf), Color(0xffbce8e2), Color(0xff8ecbc4)],
        ).createShader(baseRect),
    );
    // Top oval surface.
    final topOval = Rect.fromCenter(
      center: Offset(w * .5, h * .38),
      width: w * .84,
      height: h * .46,
    );
    canvas.drawOval(
      topOval,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xffe1f8f4), Color(0xffbfeae3)],
        ).createShader(topOval),
    );
    canvas.drawOval(
      topOval,
      Paint()
        ..color = Colors.white.withValues(alpha: .72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  @override
  bool shouldRepaint(covariant _PedestalPainter oldDelegate) => false;
}

class _WardrobeBackdropPainter extends CustomPainter {
  const _WardrobeBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final pawPaint = Paint()
      ..color = const Color(0xff9c84ac).withValues(alpha: .065);
    final spots = [
      (Offset(size.width * .09, size.height * .20), -.25),
      (Offset(size.width * .34, size.height * .16), .18),
      (Offset(size.width * .08, size.height * .68), .22),
      (Offset(size.width * .42, size.height * .82), -.20),
      (Offset(size.width * .78, size.height * .14), .24),
      (Offset(size.width * .92, size.height * .46), -.22),
      (Offset(size.width * .84, size.height * .84), .16),
    ];
    for (final (at, angle) in spots) {
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(angle);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 14, height: 11),
        pawPaint,
      );
      for (final toe in const [
        Offset(-8, -9),
        Offset(-2.8, -11.5),
        Offset(2.8, -11.5),
        Offset(8, -9),
      ]) {
        canvas.drawCircle(toe, 2.8, pawPaint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _WardrobeBackdropPainter oldDelegate) => false;
}
