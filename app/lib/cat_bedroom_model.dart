import 'package:flutter/foundation.dart';
import 'house_decor.dart';
import 'house_items.dart';

/// Each cat keeps its own room, including after cloud restore or an upgrade.
@immutable
class CatBedroom {
  final String palette, bed, rug, decoration, paper, floor;
  final List<HouseItem> items;
  final HouseShift moved;
  final int? poster;
  final bool lamp;
  const CatBedroom({
    this.palette = 'forest',
    this.bed = 'basket',
    this.rug = 'round',
    this.decoration = 'plant',
    this.poster,
    this.lamp = true,
    this.paper = 'plain',
    this.floor = 'wood',
    this.items = const [],
    this.moved = const {},
  });

  /// The bedroom has no «Original»: its own is «Bosque».
  static final palettes = [
    for (final p in RoomDecor.palettes)
      if (p != 'cream') p,
  ];
  static final beds = [
    for (final s in RoomDecor.seats)
      if (s != 'none') s,
  ];
  static const rugs = RoomDecor.rugs, decorations = RoomDecor.corners;
  factory CatBedroom.defaults({bool lady = false}) => lady
      ? const CatBedroom(palette: 'rose', bed: 'cloud', decoration: 'toys')
      : const CatBedroom();

  CatBedroom copyWith({
    String? palette,
    String? bed,
    String? rug,
    String? decoration,
    int? poster,
    bool clearPoster = false,
    bool? lamp,
    String? paper,
    String? floor,
    List<HouseItem>? items,
    HouseShift? moved,
  }) => CatBedroom(
    palette: palette ?? this.palette,
    bed: bed ?? this.bed,
    rug: rug ?? this.rug,
    decoration: decoration ?? this.decoration,
    poster: clearPoster ? null : poster ?? this.poster,
    lamp: lamp ?? this.lamp,
    paper: paper ?? this.paper,
    floor: floor ?? this.floor,
    items: items ?? this.items,
    moved: moved ?? this.moved,
  );

  Map<String, dynamic> toJson() => {
    'palette': palette,
    'bed': bed,
    'rug': rug,
    'decoration': decoration,
    'poster': poster,
    'lamp': lamp,
    if (paper != 'plain') 'paper': paper,
    if (floor != 'wood') 'floor': floor,
    if (items.isNotEmpty) 'items': [for (final i in items) i.toJson()],
    if (moved.isNotEmpty) 'moved': shiftToJson(moved),
  };

  factory CatBedroom.fromJson(dynamic value, {bool lady = false}) {
    final fallback = CatBedroom.defaults(lady: lady);
    if (value is! Map) return fallback;
    String choice(String key, List<String> values, String initial) =>
        values.contains(value[key]) ? value[key] as String : initial;
    return CatBedroom(
      palette: choice('palette', palettes, fallback.palette),
      bed: choice('bed', beds, fallback.bed),
      rug: choice('rug', rugs, fallback.rug),
      decoration: choice('decoration', decorations, fallback.decoration),
      poster: value['poster'] is int && (value['poster'] as int) >= 0
          ? value['poster'] as int
          : null,
      lamp: value['lamp'] is bool ? value['lamp'] as bool : fallback.lamp,
      paper: choice('paper', RoomDecor.papers, fallback.paper),
      floor: choice('floor', RoomDecor.floors, fallback.floor),
      items: HouseItem.list(value['items'], HouseRoom.bedroom),
      moved: shiftFromJson(value['moved']),
    );
  }
}
