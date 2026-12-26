import 'package:flutter/material.dart';
import 'christmas_season.dart';
import 'house_items.dart';

/// Every place inside the house. The bedroom keeps one style per cat
/// (`CatBedroom`); the other rooms are shared by both.
enum HouseRoom {
  living('Sala', 'la sala', Icons.weekend_rounded),
  food('Comida', 'la cocina', Icons.restaurant_rounded),
  bath('Baño', 'el baño', Icons.bathtub_rounded),
  wardrobe('Ropa', 'el ropero', Icons.checkroom_rounded),
  bedroom('Dormitorio', 'el dormitorio', Icons.bedtime_rounded);

  const HouseRoom(this.label, this.place, this.icon);
  final String label, place;
  final IconData icon;
}

/// The parts of a room that can be changed.
enum DecorSlot {
  palette('Colores', Icons.palette_rounded),
  items('Objetos', Icons.category_rounded),
  paper('Papel mural', Icons.wallpaper_rounded),
  floor('Piso', Icons.grid_on_rounded),
  window('Ventana', Icons.window_rounded),
  wall('Cuadro', Icons.image_rounded),
  seat('Cojín', Icons.chair_rounded),
  corner('Rincón', Icons.local_florist_rounded),
  rug('Alfombra', Icons.texture_rounded);

  const DecorSlot(this.label, this.icon);
  final String label;
  final IconData icon;
}

const roomSlots = {
  HouseRoom.living: DecorSlot.values,
  HouseRoom.food: [
    DecorSlot.palette,
    DecorSlot.items,
    DecorSlot.paper,
    DecorSlot.floor,
    DecorSlot.wall,
    DecorSlot.corner,
    DecorSlot.rug,
  ],
  HouseRoom.bath: [
    DecorSlot.palette,
    DecorSlot.items,
    DecorSlot.floor,
    DecorSlot.wall,
    DecorSlot.corner,
    DecorSlot.rug,
  ],
  HouseRoom.wardrobe: [DecorSlot.palette, DecorSlot.items, DecorSlot.corner],
  HouseRoom.bedroom: [
    DecorSlot.palette,
    DecorSlot.items,
    DecorSlot.paper,
    DecorSlot.floor,
    DecorSlot.wall,
    DecorSlot.seat,
    DecorSlot.corner,
    DecorSlot.rug,
  ],
};

/// Null means the room keeps its original colors.
Color? decorAccent(String palette) => switch (palette) {
  'forest' => const Color(0xff83ad98),
  'rose' => const Color(0xffd791a5),
  'lavender' => const Color(0xffa296cd),
  'sunset' => const Color(0xffdda967),
  'sky' => const Color(0xff7fb2d0),
  'mint' => const Color(0xff7cc4b2),
  'coral' => const Color(0xffe39178),
  'lemon' => const Color(0xffdcc05c),
  'berry' => const Color(0xffb8739f),
  'cocoa' => const Color(0xffa9826a),
  'night' => const Color(0xff7480b4),
  _ => null,
};

Color decorWall(Color base, String palette) {
  final accent = decorAccent(palette);
  if (accent == null) return base;
  // Night walls take less color so the scene stays dark and legible.
  return Color.lerp(base, accent, base.computeLuminance() > .4 ? .34 : .2)!;
}

@immutable
class RoomDecor {
  final String palette, wall, corner, seat, rug, paper, floor;

  /// Loose objects, from back to front, and how far the picture and the corner
  /// were moved.
  final List<HouseItem> items;
  final HouseShift moved;

  /// Null keeps the landscape chosen before the house could be decorated.
  final String? window;
  final int? poster;
  const RoomDecor({
    this.palette = 'cream',
    this.wall = 'none',
    this.corner = 'none',
    this.seat = 'none',
    this.rug = 'none',
    this.paper = 'plain',
    this.floor = 'wood',
    this.items = const [],
    this.moved = const {},
    this.window,
    this.poster,
  });

  static const palettes = [
    'cream',
    'forest',
    'rose',
    'lavender',
    'sunset',
    'sky',
    'mint',
    'coral',
    'lemon',
    'berry',
    'cocoa',
    'night',
  ];
  static const walls = ['picture', 'paw', 'card', 'none'];
  static const corners = [
    'tree',
    'plant',
    'books',
    'toys',
    ...cornerItems,
    'none',
  ];

  /// Loose objects that also look good filling the corner.
  static const cornerItems = [
    'monstera',
    'tower',
    'floorlamp',
    'bookcase',
    'tent',
    'heater',
  ];
  static const seats = [
    'basket',
    'cloud',
    'star',
    'heart',
    'box',
    'donut',
    'leaf',
    'royal',
    'none',
  ];
  static const rugs = [
    'round',
    'paw',
    'heart',
    'stars',
    'rainbow',
    'stripes',
    'fish',
    'flower',
    'none',
  ];
  static const papers = [
    'plain',
    'stripes',
    'dots',
    'hearts',
    'paws',
    'clouds',
    'stars',
    'leaves',
    'checks',
    'fish',
    'bricks',
  ];
  static const floors = [
    'wood',
    'dark',
    'checks',
    'tiles',
    'carpet',
    'parquet',
    'stone',
  ];
  static const windows = ['hills', 'bay', 'rooftops', 'lake', 'none'];

  /// The look each room had before decorating existed.
  factory RoomDecor.defaults(HouseRoom room) => switch (room) {
    HouseRoom.living => RoomDecor(
      wall: 'picture',
      corner: isChristmasSeason ? 'tree' : 'plant',
      rug: 'round',
    ),
    HouseRoom.food => RoomDecor(corner: isChristmasSeason ? 'tree' : 'plant'),
    HouseRoom.bath => const RoomDecor(rug: 'round'),
    _ => const RoomDecor(),
  };

  RoomDecor withSlot(DecorSlot slot, String value, {int? poster}) => RoomDecor(
    palette: slot == DecorSlot.palette ? value : palette,
    window: slot == DecorSlot.window ? value : window,
    wall: slot == DecorSlot.wall ? value : wall,
    poster: slot == DecorSlot.wall ? poster : this.poster,
    seat: slot == DecorSlot.seat ? value : seat,
    corner: slot == DecorSlot.corner ? value : corner,
    rug: slot == DecorSlot.rug ? value : rug,
    paper: slot == DecorSlot.paper ? value : paper,
    floor: slot == DecorSlot.floor ? value : floor,
    items: items,
    moved: moved,
  );

  RoomDecor arranged({List<HouseItem>? items, HouseShift? moved}) => RoomDecor(
    palette: palette,
    window: window,
    wall: wall,
    poster: poster,
    seat: seat,
    corner: corner,
    rug: rug,
    paper: paper,
    floor: floor,
    items: items ?? this.items,
    moved: moved ?? this.moved,
  );

  Map<String, dynamic> toJson() => {
    'palette': palette,
    'wall': wall,
    'corner': corner,
    'seat': seat,
    'rug': rug,
    if (window != null) 'window': window,
    if (poster != null) 'poster': poster,
    if (paper != 'plain') 'paper': paper,
    if (floor != 'wood') 'floor': floor,
    if (items.isNotEmpty) 'items': [for (final i in items) i.toJson()],
    if (moved.isNotEmpty) 'moved': shiftToJson(moved),
  };

  factory RoomDecor.fromJson(dynamic value, HouseRoom room) {
    final base = RoomDecor.defaults(room);
    if (value is! Map) return base;
    String pick(String key, List<String> allowed, String fallback) =>
        allowed.contains(value[key]) ? value[key] as String : fallback;
    final poster = value['poster'];
    final card = poster is int && poster >= 0 ? poster : null;
    final wall = pick('wall', walls, base.wall);
    return RoomDecor(
      palette: pick('palette', palettes, base.palette),
      wall: wall == 'card' && card == null ? base.wall : wall,
      corner: pick('corner', corners, base.corner),
      seat: pick('seat', seats, base.seat),
      rug: pick('rug', rugs, base.rug),
      window: windows.contains(value['window'])
          ? value['window'] as String
          : null,
      poster: wall == 'card' ? card : null,
      paper: pick('paper', papers, base.paper),
      floor: pick('floor', floors, base.floor),
      items: HouseItem.list(value['items'], room),
      moved: shiftFromJson(value['moved']),
    );
  }
}
