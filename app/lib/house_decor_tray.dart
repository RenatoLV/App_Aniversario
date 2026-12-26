import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_theme.dart';
import 'card_media.dart';
import 'cat_bedroom.dart';
import 'cat_character.dart';
import 'house_decor_art.dart';
import 'house_items.dart';
import 'house_items_layer.dart';
import 'store.dart';

typedef _Option = ({String id, String label, int? card});

/// Docked under any room while decorating. The scene above updates at once and
/// every choice is saved, so there is nothing to confirm.
class DecorTray extends StatefulWidget {
  final GameStore store;
  final HouseRoom room;
  final CatKind cat;
  final DecorSlot slot;
  final ValueChanged<DecorSlot> onSlot;
  final VoidCallback onDone;
  final ValueNotifier<HousePick?> pick;
  const DecorTray({
    super.key,
    required this.store,
    required this.room,
    required this.cat,
    required this.slot,
    required this.onSlot,
    required this.onDone,
    required this.pick,
  });
  @override
  State<DecorTray> createState() => _DecorTrayState();
}

class _DecorTrayState extends State<DecorTray> {
  /// Null shows every object.
  ItemGroup? _group;

  GameStore get store => widget.store;
  HouseRoom get room => widget.room;
  CatKind get cat => widget.cat;
  DecorSlot get slot => widget.slot;
  HouseArranger get _arranger => HouseArranger(store.catCare, room, cat);

  bool get _bedroom => room == HouseRoom.bedroom;

  static const _names = {
    DecorSlot.palette: {
      'cream': 'Original',
      'forest': 'Bosque',
      'rose': 'Rosita',
      'lavender': 'Lavanda',
      'sunset': 'Atardecer',
      'sky': 'Cielo',
      'mint': 'Menta',
      'coral': 'Coral',
      'lemon': 'Limón',
      'berry': 'Mora',
      'cocoa': 'Chocolate',
      'night': 'Noche',
    },
    DecorSlot.paper: {
      'plain': 'Liso',
      'stripes': 'Rayas',
      'dots': 'Puntitos',
      'hearts': 'Corazones',
      'paws': 'Patitas',
      'clouds': 'Nubes',
      'stars': 'Estrellas',
      'leaves': 'Hojitas',
      'checks': 'Cuadritos',
      'fish': 'Pececitos',
      'bricks': 'Ladrillos',
    },
    DecorSlot.floor: {
      'wood': 'Madera',
      'dark': 'Madera oscura',
      'checks': 'Ajedrez',
      'tiles': 'Baldosas',
      'carpet': 'Alfombrado',
      'parquet': 'Parqué',
      'stone': 'Piedra',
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
      'heart': 'Corazón',
      'box': 'Cajita',
      'donut': 'Dona',
      'leaf': 'Hojita',
      'royal': 'De la realeza',
      'none': 'Sin cojín',
    },
    DecorSlot.corner: {
      'tree': 'Arbolito',
      'plant': 'Plantita',
      'books': 'Libritos',
      'toys': 'Juguetes',
      'monstera': 'Monstera',
      'tower': 'Torre gatuna',
      'floorlamp': 'Lámpara',
      'bookcase': 'Librero',
      'tent': 'Carpita',
      'heater': 'Estufita',
      'none': 'Nada',
    },
    DecorSlot.rug: {
      'round': 'Redondita',
      'paw': 'Patitas',
      'heart': 'Corazón',
      'stars': 'Estrellitas',
      'rainbow': 'Arcoíris',
      'stripes': 'Rayitas',
      'fish': 'Pescadito',
      'flower': 'Flor',
      'none': 'Sin alfombra',
    },
  };

  List<_Option> get _options {
    if (slot == DecorSlot.items) {
      return [
        for (final k in houseItems)
          if (_group == null || k.group == _group)
            (id: k.id, label: k.label, card: null),
      ];
    }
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
    if (slot == DecorSlot.items) return _arranger.count(o.id) > 0;
    if (_bedroom) {
      final b = store.catCare.bedroom(cat);
      return switch (slot) {
        DecorSlot.palette => b.palette == o.id,
        DecorSlot.wall => b.poster == o.card,
        DecorSlot.seat => b.bed == o.id,
        DecorSlot.corner => b.decoration == o.id,
        DecorSlot.paper => b.paper == o.id,
        DecorSlot.floor => b.floor == o.id,
        _ => b.rug == o.id,
      };
    }
    final d = store.catCare.decor(room);
    return switch (slot) {
      DecorSlot.items => false,
      DecorSlot.paper => d.paper == o.id,
      DecorSlot.floor => d.floor == o.id,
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
    if (slot == DecorSlot.items) {
      final arranger = _arranger;
      final at = arranger.add(o.id);
      if (at != null) {
        setState(() => _notice = null);
        widget.pick.value = HousePick.item(at);
      } else {
        setState(
          () => _notice = arranger.full
              ? 'Caben ${HouseItem.perRoom} objetos. Guarda uno para poner otro.'
              : arranger.count(o.id) > 0
              ? 'Ya está puesto: hay uno solo.'
              : 'Se gana con premios en Lucky Palace.',
        );
      }
      return;
    }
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
      DecorSlot.paper => b.copyWith(paper: o.id),
      DecorSlot.floor => b.copyWith(floor: o.id),
      _ => b.copyWith(rug: o.id),
    });
  }

  String? _notice;

  @override
  void didUpdateWidget(DecorTray old) {
    super.didUpdateWidget(old);
    if (old.slot != slot || old.room != room) _notice = null;
  }

  Future<void> _clearAll() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Guardar todos los objetos?'),
        content: Text(
          'Se quitan los ${_arranger.items.length} objetos que pusiste aquí. Los puedes volver a poner cuando quieras.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const ValueKey('items-clear-yes'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Guardar todos'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    widget.pick.value = null;
    _arranger.clear();
  }

  /// Which family of objects is on the shelf.
  Widget _groups() => PopupMenuButton<Object>(
    key: const ValueKey('items-group'),
    tooltip: 'Elegir tipo de objeto',
    onSelected: (v) {
      if (v == 'clear') {
        _clearAll();
      } else {
        setState(() => _group = v is ItemGroup ? v : null);
      }
    },
    itemBuilder: (context) => [
      const PopupMenuItem(
        value: 'all',
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.apps_rounded, color: AppColors.green),
          title: Text('Todos los objetos'),
        ),
      ),
      for (final g in ItemGroup.values)
        PopupMenuItem(
          key: ValueKey('items-group-${g.name}'),
          value: g,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(g.icon, color: AppColors.green),
            title: Text(g.label),
          ),
        ),
      if (_arranger.items.isNotEmpty)
        const PopupMenuItem(
          key: ValueKey('items-clear'),
          value: 'clear',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.inventory_2_rounded, color: AppColors.inkMuted),
            title: Text('Guardar todos'),
          ),
        ),
    ],
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                _group?.label ?? 'Todos los objetos',
                style: AppTheme.heading(17),
              ),
            ),
          ),
          const Icon(Icons.arrow_drop_down_rounded, color: AppColors.green),
        ],
      ),
    ),
  );

  /// Everything a drag does, for who cannot or does not want to drag.
  Widget _controls(HousePick pick, double height) {
    final a = _arranger, index = pick.item, fixed = pick.slot;
    void nudge(double dx, double dy) {
      if (index != null) {
        final i = a.items[index];
        a.put(index, i.copyWith(x: i.x + dx, y: i.y + dy));
      } else {
        final at = a.moved[fixed] ?? Offset.zero;
        a.shift(fixed!, at + Offset(dx, dy));
      }
    }

    Widget button(
      String id,
      IconData icon,
      String label,
      VoidCallback? onTap,
    ) => IconButton.filledTonal(
      key: ValueKey('arrange-$id'),
      tooltip: label,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap();
            },
      icon: Icon(icon),
    );
    final item = index == null ? null : a.items[index];
    void size(double by) =>
        a.put(index!, item!.copyWith(scale: item.scale + by));
    return SizedBox(
      height: height,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: FittedBox(
                child: Text(
                  item?.kind.label ??
                      (fixed == DecorSlot.wall ? 'Cuadro' : 'Rincón'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              spacing: 4,
              children: [
                FilledButton.icon(
                  key: const ValueKey('arrange-more'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    backgroundColor: AppColors.green,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => widget.pick.value = null,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Más'),
                ),
                button(
                  'left',
                  Icons.arrow_back_rounded,
                  'Mover a la izquierda',
                  () => nudge(-.04, 0),
                ),
                button(
                  'right',
                  Icons.arrow_forward_rounded,
                  'Mover a la derecha',
                  () => nudge(.04, 0),
                ),
                button(
                  'up',
                  Icons.arrow_upward_rounded,
                  'Mover hacia arriba',
                  () => nudge(0, -.04),
                ),
                button(
                  'down',
                  Icons.arrow_downward_rounded,
                  'Mover hacia abajo',
                  () => nudge(0, .04),
                ),
                if (item != null) ...[
                  button(
                    'smaller',
                    Icons.zoom_out_rounded,
                    'Achicar',
                    item.scale <= HouseItem.minScale ? null : () => size(-.15),
                  ),
                  button(
                    'bigger',
                    Icons.zoom_in_rounded,
                    'Agrandar',
                    item.scale >= HouseItem.maxScale ? null : () => size(.15),
                  ),
                  button(
                    'flip',
                    Icons.flip_rounded,
                    'Dar vuelta',
                    () => a.put(index!, item.copyWith(flip: !item.flip)),
                  ),
                  button(
                    'front',
                    Icons.flip_to_front_rounded,
                    'Traer adelante',
                    () => widget.pick.value = HousePick.item(a.front(index!)),
                  ),
                  button(
                    'remove',
                    Icons.inventory_2_rounded,
                    'Guardar este objeto',
                    () {
                      widget.pick.value = null;
                      a.remove(index!);
                    },
                  ),
                ] else
                  button(
                    'home',
                    Icons.restart_alt_rounded,
                    'Volver a su lugar',
                    () => a.home(fixed!),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.pick, store.catCare]),
    builder: (context, _) => _tray(context),
  );

  Widget _tray(BuildContext context) {
    final picked = slot == DecorSlot.items ? widget.pick.value : null;
    final pick = picked?.item != null && picked!.item! >= _arranger.items.length
        ? null
        : picked;
    final arranging = slot == DecorSlot.items;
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
                      child: arranging
                          ? _groups()
                          : FittedBox(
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
                      onPressed: widget.onDone,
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
                        onTap: () => widget.onSlot(s),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              if (pick != null)
                _controls(pick, 74 + 24 * scale)
              else
                SizedBox(
                  height: 74 + 24 * scale,
                  child: ListView.builder(
                    key: ValueKey(
                      'decor-options-${room.name}-${slot.name}-${_group?.name}',
                    ),
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: options.length,
                    itemBuilder: (context, i) {
                      final o = options[i];
                      final on = _selected(o);
                      final paletteTile = slot == DecorSlot.palette;
                      final count = arranging ? _arranger.count(o.id) : 0;
                      final locked =
                          arranging && count == 0 && !_arranger.allowed(o.id);
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Semantics(
                          button: true,
                          selected: on,
                          hint: locked
                              ? 'Se gana en Lucky Palace'
                              : arranging
                              ? 'Agregar a la escena'
                              : null,
                          child: InkWell(
                            key: ValueKey(
                              arranging
                                  ? 'item-${o.id}'
                                  : o.card != null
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
                                        if (locked || count > 1)
                                          Positioned(
                                            right: 0,
                                            top: 0,
                                            child: Container(
                                              padding: const EdgeInsets.all(3),
                                              decoration: BoxDecoration(
                                                color: AppColors.ink,
                                                borderRadius:
                                                    BorderRadius.circular(9),
                                              ),
                                              child: locked
                                                  ? const Icon(
                                                      Icons.lock_rounded,
                                                      size: 12,
                                                      color: Colors.white,
                                                    )
                                                  : Text(
                                                      '×$count',
                                                      textScaler:
                                                          TextScaler.noScaling,
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                        color: Colors.white,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                      ),
                                                    ),
                                            ),
                                          )
                                        else if (on)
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
              if (_notice != null && pick == null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      _notice!,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Color(0xff9a4a2f),
                      ),
                    ),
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
