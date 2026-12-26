import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_theme.dart';
import 'card_media.dart';
import 'cat_bedroom.dart';
import 'cat_character.dart';
import 'house_decor_art.dart';
import 'store.dart';

typedef _Option = ({String id, String label, int? card});

/// Docked under any room while decorating. The scene above updates at once and
/// every choice is saved, so there is nothing to confirm.
class DecorTray extends StatelessWidget {
  final GameStore store;
  final HouseRoom room;
  final CatKind cat;
  final DecorSlot slot;
  final ValueChanged<DecorSlot> onSlot;
  final VoidCallback onDone;
  const DecorTray({
    super.key,
    required this.store,
    required this.room,
    required this.cat,
    required this.slot,
    required this.onSlot,
    required this.onDone,
  });

  bool get _bedroom => room == HouseRoom.bedroom;

  static const _names = {
    DecorSlot.palette: {
      'cream': 'Original',
      'forest': 'Bosque',
      'rose': 'Rosita',
      'lavender': 'Lavanda',
      'sunset': 'Atardecer',
      'sky': 'Cielo',
    },
    DecorSlot.window: {
      'hills': 'Colinas',
      'bay': 'Bahía',
      'rooftops': 'Techos',
      'lake': 'Lago',
      'none': 'Sin ventana',
    },
    DecorSlot.wall: {
      'picture': 'Nuestro cuadro',
      'paw': 'Patitas',
      'none': 'Nada',
    },
    DecorSlot.seat: {
      'basket': 'Canastita',
      'cloud': 'Nube suave',
      'star': 'Estrellitas',
      'none': 'Sin cojín',
    },
    DecorSlot.corner: {
      'tree': 'Arbolito',
      'plant': 'Plantita',
      'books': 'Libritos',
      'toys': 'Juguetes',
      'none': 'Nada',
    },
    DecorSlot.rug: {
      'round': 'Redondita',
      'paw': 'Patitas',
      'none': 'Sin alfombra',
    },
  };

  List<_Option> get _options {
    final names = _names[slot]!;
    bool allowed(String id) => switch (slot) {
      DecorSlot.palette => !_bedroom || CatBedroom.palettes.contains(id),
      DecorSlot.seat => !_bedroom || CatBedroom.beds.contains(id),
      DecorSlot.wall => !_bedroom || id == 'paw',
      _ => true,
    };
    final cards = slot == DecorSlot.wall
        ? (store.cards.entries
              .where((e) => e.value > 0)
              .map((e) => e.key)
              .toList()
            ..sort())
        : const <int>[];
    return [
      for (final e in names.entries)
        if (allowed(e.key)) (id: e.key, label: e.value, card: null),
      for (final id in cards) (id: 'card', label: cardName(id), card: id),
    ];
  }

  bool _selected(_Option o) {
    if (_bedroom) {
      final b = store.catCare.bedroom(cat);
      return switch (slot) {
        DecorSlot.palette => b.palette == o.id,
        DecorSlot.wall => b.poster == o.card,
        DecorSlot.seat => b.bed == o.id,
        DecorSlot.corner => b.decoration == o.id,
        _ => b.rug == o.id,
      };
    }
    final d = store.catCare.decor(room);
    return switch (slot) {
      DecorSlot.palette => d.palette == o.id,
      DecorSlot.window =>
        o.id ==
            (d.window ??
                RoomDecor.windows[(store.prefs.getInt('home.windowScene') ??
                        0) %
                    4]),
      DecorSlot.wall =>
        d.wall == o.id && (o.id != 'card' || d.poster == o.card),
      DecorSlot.seat => d.seat == o.id,
      DecorSlot.corner => d.corner == o.id,
      DecorSlot.rug => d.rug == o.id,
    };
  }

  void _choose(_Option o) {
    HapticFeedback.selectionClick();
    final care = store.catCare;
    if (!_bedroom) {
      care.decorate(
        room,
        care.decor(room).withSlot(slot, o.id, poster: o.card),
      );
      return;
    }
    final b = care.bedroom(cat);
    care.decorateBedroom(cat, switch (slot) {
      DecorSlot.palette => b.copyWith(palette: o.id),
      DecorSlot.wall => b.copyWith(poster: o.card, clearPoster: o.card == null),
      DecorSlot.seat => b.copyWith(bed: o.id),
      DecorSlot.corner => b.copyWith(decoration: o.id),
      _ => b.copyWith(rug: o.id),
    });
  }

  @override
  Widget build(BuildContext context) {
    final accent = _bedroom
        ? bedroomColor(store.catCare.bedroom(cat).palette)
        : decorAccent(store.catCare.decor(room).palette);
    final options = _options;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final tile = 84 + (scale - 1).clamp(0.0, 1.0) * 44;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final who = cat == CatKind.maru ? 'Maru' : 'Lady';
    return Material(
      key: const ValueKey('decor-tray'),
      color: const Color(0xfffffdf8),
      elevation: 12,
      shadowColor: const Color(0x55382b28),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _bedroom
                              ? 'Dormitorio de $who'
                              : 'Decora ${room.place}',
                          style: AppTheme.heading(17),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const ValueKey('decor-done'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(64, 48),
                        backgroundColor: AppColors.green,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: onDone,
                      child: const Text('Listo'),
                    ),
                  ],
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    for (final s in roomSlots[room]!)
                      _SlotTab(
                        slot: s,
                        label: _bedroom && s == DecorSlot.seat
                            ? 'Camita'
                            : s.label,
                        selected: s == slot,
                        onTap: () => onSlot(s),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 74 + 24 * scale,
                child: ListView.builder(
                  key: ValueKey('decor-options-${room.name}-${slot.name}'),
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: options.length,
                  itemBuilder: (context, i) {
                    final o = options[i];
                    final on = _selected(o);
                    final paletteTile = slot == DecorSlot.palette;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Semantics(
                        button: true,
                        selected: on,
                        child: InkWell(
                          key: ValueKey(
                            o.card != null
                                ? 'room-poster-${o.card}'
                                : 'room-${o.id}',
                          ),
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => _choose(o),
                          child: AnimatedContainer(
                            duration: reduced
                                ? Duration.zero
                                : const Duration(milliseconds: 180),
                            width: tile,
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: on
                                  ? const Color(0xffe3f1e9)
                                  : const Color(0xfff8f1e6),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: on
                                    ? AppColors.green
                                    : const Color(0xffe7dccb),
                                width: on ? 2.4 : 1,
                              ),
                            ),
                            child: Column(
                              children: [
                                Expanded(
                                  child: Stack(
                                    children: [
                                      Positioned.fill(
                                        child: o.card != null
                                            ? CardMedia(
                                                cardId: o.card!,
                                                thumbnail: true,
                                              )
                                            : o.id == 'picture'
                                            ? Center(
                                                child: AspectRatio(
                                                  aspectRatio: 1,
                                                  child: ExcludeSemantics(
                                                    child: Image.asset(
                                                      'assets/cuadro.jpg',
                                                      cacheWidth: 160,
                                                      fit: BoxFit.cover,
                                                    ),
                                                  ),
                                                ),
                                              )
                                            : CustomPaint(
                                                painter: o.id == 'tree'
                                                    ? const _TreeThumb()
                                                    : DecorThumb(
                                                        slot,
                                                        o.id,
                                                        paletteTile
                                                            ? null
                                                            : accent,
                                                      ),
                                              ),
                                      ),
                                      if (on)
                                        const Positioned(
                                          right: 0,
                                          top: 0,
                                          child: Icon(
                                            Icons.check_circle_rounded,
                                            size: 18,
                                            color: AppColors.green,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Text(
                                  o.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.ink,
                                    fontWeight: on
                                        ? FontWeight.w800
                                        : FontWeight.w600,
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
              if (slot == DecorSlot.wall &&
                  options.every((o) => o.card == null))
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: Text(
                    'Al conseguir cartas podrás colgarlas aquí.',
                    style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TreeThumb extends CustomPainter {
  const _TreeThumb();
  @override
  void paint(Canvas c, Size size) {
    final x = size.width / 2, h = size.height;
    final green = Paint()..color = const Color(0xff2f7a56);
    for (var i = 0; i < 3; i++) {
      final top = h * (.1 + i * .2), half = h * (.16 + i * .08);
      c.drawPath(
        Path()
          ..moveTo(x, top)
          ..lineTo(x + half, top + h * .3)
          ..lineTo(x - half, top + h * .3)
          ..close(),
        green,
      );
    }
    c.drawRect(
      Rect.fromCenter(
        center: Offset(x, h * .88),
        width: h * .14,
        height: h * .14,
      ),
      Paint()..color = const Color(0xffb8323c),
    );
    for (final (dx, y, color) in const [
      (0.0, .09, Color(0xffffd35c)),
      (-.08, .33, Color(0xffff8b8b)),
      (.1, .52, Color(0xffffd35c)),
      (-.13, .71, Color(0xff8fd8ff)),
    ]) {
      c.drawCircle(Offset(x + h * dx, h * y), h * .04, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_TreeThumb old) => false;
}

class _SlotTab extends StatelessWidget {
  final DecorSlot slot;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _SlotTab({
    required this.slot,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: InkWell(
      key: ValueKey('decor-slot-${slot.name}'),
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? AppColors.green : const Color(0xfff1eadd),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                slot.icon,
                size: 17,
                color: selected ? Colors.white : AppColors.green,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : AppColors.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A tappable dot over an object of the scene.
class DecorHotspot extends StatelessWidget {
  static const size = 48.0;
  final DecorSlot slot;
  final bool selected;
  final ValueChanged<DecorSlot> onTap;
  const DecorHotspot({
    super.key,
    required this.slot,
    required this.selected,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: 'Cambiar ${slot.label.toLowerCase()}',
    excludeSemantics: true,
    child: InkResponse(
      key: ValueKey('decor-spot-${slot.name}'),
      radius: 24,
      onTap: () => onTap(slot),
      child: SizedBox.square(
        dimension: size,
        child: Center(
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 200),
            width: selected ? 40 : 32,
            height: selected ? 40 : 32,
            decoration: BoxDecoration(
              color: selected ? AppColors.green : const Color(0xf2fffdf8),
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? Colors.white : AppColors.green,
                width: 2,
              ),
              boxShadow: const [
                BoxShadow(color: Color(0x40382b28), blurRadius: 6),
              ],
            ),
            child: Icon(
              slot.icon,
              size: 17,
              color: selected ? Colors.white : AppColors.green,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Hotspots placed by fraction of the scene.
class DecorHotspots extends StatelessWidget {
  final Map<DecorSlot, Alignment> spots;
  final DecorSlot? selected;
  final ValueChanged<DecorSlot> onTap;
  const DecorHotspots({
    super.key,
    required this.spots,
    required this.selected,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: Stack(
      children: [
        for (final e in spots.entries)
          Align(
            alignment: e.value,
            child: DecorHotspot(
              slot: e.key,
              selected: e.key == selected,
              onTap: onTap,
            ),
          ),
      ],
    ),
  );
}
