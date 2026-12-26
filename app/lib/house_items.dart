import 'package:flutter/material.dart';
import 'house_decor.dart';

/// Where a loose object may rest.
enum ItemPlace { wall, floor, any }

enum ItemGroup {
  furniture('Muebles', Icons.chair_rounded),
  wall('Para la pared', Icons.photo_rounded),
  plants('Plantas', Icons.local_florist_rounded),
  toys('Juguetes', Icons.toys_rounded),
  lights('Luces', Icons.lightbulb_rounded),
  treats('Cositas ricas', Icons.cake_rounded),
  chile('De Chile', Icons.landscape_rounded),
  season('Fiestas', Icons.celebration_rounded),
  casino('Lucky Palace', Icons.casino_rounded);

  const ItemGroup(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// One kind of object. [height] is a fraction of the scene and [aspect] its
/// width over its height, so it looks alike in every room.
class HouseItemKind {
  final String id, label;
  final ItemGroup group;
  final ItemPlace place;
  final double height, aspect;
  const HouseItemKind(
    this.id,
    this.label,
    this.group,
    this.place,
    this.height,
    this.aspect,
  );

  /// Won in Lucky Palace; it can be seen in the tray but not placed before.
  bool get exclusive => group == ItemGroup.casino;
}

const _f = ItemPlace.floor, _w = ItemPlace.wall, _a = ItemPlace.any;

/// Ids are saved: add freely, never rename. The drawing is in
/// `house_items_art.dart`.
const houseItems = <HouseItemKind>[
  HouseItemKind('sofa', 'Sillón', ItemGroup.furniture, _f, .27, 1.55),
  HouseItemKind('armchair', 'Poltrona', ItemGroup.furniture, _f, .27, .95),
  HouseItemKind('pouf', 'Puf', ItemGroup.furniture, _f, .13, 1.4),
  HouseItemKind('stool', 'Banquito', ItemGroup.furniture, _f, .15, 1.0),
  HouseItemKind('table', 'Mesita', ItemGroup.furniture, _f, .18, 1.5),
  HouseItemKind('bookcase', 'Librero', ItemGroup.furniture, _f, .42, .72),
  HouseItemKind('tv', 'Tele', ItemGroup.furniture, _f, .28, 1.2),
  HouseItemKind('record', 'Tocadiscos', ItemGroup.furniture, _f, .24, 1.1),
  HouseItemKind('chest', 'Baúl', ItemGroup.furniture, _f, .16, 1.45),
  HouseItemKind('heater', 'Estufita', ItemGroup.furniture, _f, .30, .85),
  HouseItemKind('scratcher', 'Rascador', ItemGroup.furniture, _f, .32, .55),
  HouseItemKind('tower', 'Torre gatuna', ItemGroup.furniture, _f, .48, .70),
  HouseItemKind('tent', 'Carpita', ItemGroup.furniture, _f, .36, .95),
  HouseItemKind('box', 'Caja de cartón', ItemGroup.furniture, _f, .17, 1.3),
  HouseItemKind('aquarium', 'Acuario', ItemGroup.furniture, _a, .16, 1.35),
  HouseItemKind('clock', 'Reloj gatito', ItemGroup.wall, _w, .20, .85),
  HouseItemKind('shelf', 'Repisa de libros', ItemGroup.wall, _w, .13, 2.1),
  HouseItemKind('plantshelf', 'Repisa verde', ItemGroup.wall, _w, .16, 1.9),
  HouseItemKind('mirror', 'Espejo', ItemGroup.wall, _w, .24, .75),
  HouseItemKind('photos', 'Fotitos', ItemGroup.wall, _w, .16, 2.6),
  HouseItemKind('heartframe', 'Corazón', ItemGroup.wall, _w, .16, 1.1),
  HouseItemKind('moon', 'Lunita', ItemGroup.wall, _w, .17, 1.0),
  HouseItemKind('rainbow', 'Arcoíris', ItemGroup.wall, _w, .15, 1.7),
  HouseItemKind('macrame', 'Macramé', ItemGroup.wall, _w, .24, .9),
  HouseItemKind('catcher', 'Atrapasueños', ItemGroup.wall, _w, .27, .65),
  HouseItemKind('fishposter', 'Póster de pez', ItemGroup.wall, _w, .22, .75),
  HouseItemKind('map', 'Mapa', ItemGroup.wall, _w, .18, 1.5),
  HouseItemKind('butterflies', 'Mariposas', ItemGroup.wall, _w, .18, 1.4),
  HouseItemKind('monstera', 'Monstera', ItemGroup.plants, _f, .34, .85),
  HouseItemKind('cactus', 'Cactus', ItemGroup.plants, _a, .20, .75),
  HouseItemKind('sunflower', 'Girasol', ItemGroup.plants, _a, .32, .55),
  HouseItemKind('tulips', 'Tulipanes', ItemGroup.plants, _a, .19, .9),
  HouseItemKind('lavender', 'Lavanda', ItemGroup.plants, _a, .21, .8),
  HouseItemKind('bonsai', 'Bonsái', ItemGroup.plants, _a, .20, 1.15),
  HouseItemKind('bamboo', 'Bambú', ItemGroup.plants, _f, .38, .6),
  HouseItemKind('ivy', 'Planta colgante', ItemGroup.plants, _w, .27, .8),
  HouseItemKind('yarn', 'Ovillo', ItemGroup.toys, _a, .10, 1.25),
  HouseItemKind('mouse', 'Ratoncito', ItemGroup.toys, _a, .08, 1.8),
  HouseItemKind('duck', 'Patito', ItemGroup.toys, _a, .10, 1.1),
  HouseItemKind('teddy', 'Osito', ItemGroup.toys, _a, .19, .9),
  HouseItemKind('robot', 'Robotito', ItemGroup.toys, _a, .19, .8),
  HouseItemKind('train', 'Trencito', ItemGroup.toys, _a, .12, 2.1),
  HouseItemKind('drum', 'Tambor', ItemGroup.toys, _a, .13, 1.1),
  HouseItemKind('piano', 'Pianito', ItemGroup.toys, _f, .24, 1.2),
  HouseItemKind('guitar', 'Guitarra', ItemGroup.toys, _a, .32, .45),
  HouseItemKind('blocks', 'Cubos', ItemGroup.toys, _a, .13, 1.1),
  HouseItemKind('floorlamp', 'Lámpara de pie', ItemGroup.lights, _f, .46, .45),
  HouseItemKind('fairy', 'Lucecitas', ItemGroup.lights, _w, .11, 4.0),
  HouseItemKind('neonpaw', 'Neón patita', ItemGroup.lights, _w, .17, 1.0),
  HouseItemKind('neonheart', 'Neón corazón', ItemGroup.lights, _w, .16, 1.1),
  HouseItemKind('lava', 'Lámpara de lava', ItemGroup.lights, _a, .22, .45),
  HouseItemKind('mushroom', 'Hongo de luz', ItemGroup.lights, _a, .16, 1.0),
  HouseItemKind('candles', 'Velitas', ItemGroup.lights, _a, .13, 1.1),
  HouseItemKind('lantern', 'Farolito', ItemGroup.lights, _a, .19, .65),
  HouseItemKind('star', 'Estrella', ItemGroup.lights, _w, .13, 1.0),
  HouseItemKind('cake', 'Torta', ItemGroup.treats, _a, .15, 1.1),
  HouseItemKind('teapot', 'Tetera', ItemGroup.treats, _a, .12, 1.35),
  HouseItemKind('churu', 'Frasco de churus', ItemGroup.treats, _a, .16, .75),
  HouseItemKind('cookies', 'Galletas', ItemGroup.treats, _a, .09, 1.6),
  HouseItemKind('icecream', 'Heladito', ItemGroup.treats, _a, .15, .7),
  HouseItemKind('fruit', 'Frutero', ItemGroup.treats, _a, .11, 1.6),
  HouseItemKind('letters', 'Cartitas', ItemGroup.treats, _a, .09, 1.6),
  HouseItemKind('copihue', 'Copihue', ItemGroup.chile, _a, .22, .75),
  HouseItemKind('volantin', 'Volantín', ItemGroup.chile, _w, .24, .85),
  HouseItemKind('mate', 'Mate', ItemGroup.chile, _a, .13, .85),
  HouseItemKind('empanadas', 'Empanadas', ItemGroup.chile, _a, .09, 1.9),
  HouseItemKind('moai', 'Moai', ItemGroup.chile, _f, .24, .6),
  HouseItemKind('andes', 'Cuadro andino', ItemGroup.chile, _w, .18, 1.4),
  HouseItemKind('sopaipillas', 'Sopaipillas', ItemGroup.chile, _a, .08, 1.9),
  HouseItemKind('bunting', 'Banderines', ItemGroup.season, _w, .10, 4.4),
  HouseItemKind('balloons', 'Globos', ItemGroup.season, _a, .34, .75),
  HouseItemKind('gift', 'Regalo', ItemGroup.season, _a, .14, 1.0),
  HouseItemKind('pumpkin', 'Calabaza', ItemGroup.season, _a, .13, 1.2),
  HouseItemKind('snowman', 'Mono de nieve', ItemGroup.season, _f, .27, .7),
  HouseItemKind('socks', 'Botitas', ItemGroup.season, _w, .16, 1.8),
  HouseItemKind('egg', 'Huevito', ItemGroup.season, _a, .10, .8),
  HouseItemKind('lucky777', 'Mini Lucky 777', ItemGroup.casino, _f, .30, .75),
  HouseItemKind('viprug', 'Alfombra VIP', ItemGroup.casino, _f, .10, 5.0),
];

final _byId = {for (final k in houseItems) k.id: k};
HouseItemKind? houseItemById(dynamic id) => _byId[id];

/// Where the floor begins, as a fraction of the scene.
double floorLine(HouseRoom room) => switch (room) {
  HouseRoom.living => .88,
  HouseRoom.bedroom => .74,
  HouseRoom.wardrobe => .86,
  _ => .79,
};

/// An object somebody placed. [x] and [y] are its middle, in fractions.
@immutable
class HouseItem {
  static const minScale = .6, maxScale = 1.7, perRoom = 24;
  final String id;
  final double x, y, scale;
  final bool flip;
  const HouseItem(
    this.id, {
    required this.x,
    required this.y,
    this.scale = 1,
    this.flip = false,
  });

  HouseItemKind get kind => houseItemById(id)!;
  double get height => kind.height * scale;

  HouseItem copyWith({double? x, double? y, double? scale, bool? flip}) =>
      HouseItem(
        id,
        x: x ?? this.x,
        y: y ?? this.y,
        scale: scale ?? this.scale,
        flip: flip ?? this.flip,
      );

  /// Furniture stands on the floor, frames stay on the wall and nothing is
  /// lost outside of the scene.
  HouseItem inside(HouseRoom room) {
    final s = scale.clamp(minScale, maxScale).toDouble();
    final half = kind.height * s / 2, line = floorLine(room);
    final (low, high) = switch (kind.place) {
      ItemPlace.floor => (line + .02 - half, .99 - half),
      ItemPlace.wall => (half, line - half),
      ItemPlace.any => (half, .99 - half),
    };
    return HouseItem(
      id,
      x: x.clamp(.04, .96).toDouble(),
      y: y.clamp(low, low > high ? low : high).toDouble(),
      scale: s,
      flip: flip,
    );
  }

  Rect rect(Size scene) {
    final h = height * scene.height;
    return Rect.fromCenter(
      center: Offset(x * scene.width, y * scene.height),
      width: h * kind.aspect,
      height: h,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'x': double.parse(x.toStringAsFixed(3)),
    'y': double.parse(y.toStringAsFixed(3)),
    if (scale != 1) 's': double.parse(scale.toStringAsFixed(2)),
    if (flip) 'f': true,
  };

  static HouseItem? fromJson(dynamic v, HouseRoom room) {
    if (v is! Map || houseItemById(v['id']) == null) return null;
    double read(String key, double fallback) {
      final n = v[key];
      return n is num && n.isFinite ? n.toDouble() : fallback;
    }

    return HouseItem(
      v['id'] as String,
      x: read('x', .5),
      y: read('y', .5),
      scale: read('s', 1),
      flip: v['f'] == true,
    ).inside(room);
  }

  static List<HouseItem> list(dynamic v, HouseRoom room) => v is! List
      ? const []
      : List.unmodifiable(
          v.map((e) => fromJson(e, room)).nonNulls.take(perRoom),
        );

  /// A new object lands where it is seen, beside the last ones of its kind.
  static HouseItem fresh(String id, HouseRoom room, int placed) {
    final kind = houseItemById(id)!;
    const xs = [.5, .28, .72, .16, .62, .4, .84];
    return HouseItem(
      id,
      x: xs[placed % xs.length],
      y: kind.place == ItemPlace.wall ? .34 + placed % 3 * .1 : 1,
    ).inside(room);
  }
}

/// How far the picture and the corner were moved from their usual place, in
/// fractions of the scene.
typedef HouseShift = Map<DecorSlot, Offset>;

const movableSlots = [DecorSlot.wall, DecorSlot.corner];

HouseShift shiftFromJson(dynamic v) => {
  if (v is Map)
    for (final slot in movableSlots)
      if (v[slot.name] case {
        'x': final num x,
        'y': final num y,
      } when x.isFinite && y.isFinite)
        slot: Offset(x.clamp(-1, 1).toDouble(), y.clamp(-1, 1).toDouble()),
};

Map<String, dynamic> shiftToJson(HouseShift shift) => {
  for (final e in shift.entries)
    if (e.value != Offset.zero)
      e.key.name: {
        'x': double.parse(e.value.dx.toStringAsFixed(3)),
        'y': double.parse(e.value.dy.toStringAsFixed(3)),
      },
};

/// Moves [base] without letting it leave [scene].
Rect shifted(Rect base, Offset? by, Size scene) {
  if (by == null || by == Offset.zero) return base;
  final at = base.shift(Offset(by.dx * scene.width, by.dy * scene.height));
  double keep(double low, double high, double size) =>
      low.clamp(0.0, high - size < 0 ? 0.0 : high - size).toDouble();
  return Offset(
        keep(at.left, scene.width, at.width),
        keep(at.top, scene.height, at.height),
      ) &
      at.size;
}
