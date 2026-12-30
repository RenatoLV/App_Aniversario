import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'cat_character.dart';
import 'cat_mover.dart';
import 'cat_room.dart';
import 'christmas_decor.dart';
import 'house_decor_art.dart';
import 'house_items.dart';
import 'house_items_layer.dart';
import 'store.dart';
import 'house_day_cycle.dart';
import 'patio_weather.dart';
import 'paw_background.dart';

Color bedroomColor(String palette) =>
    decorAccent(palette) ?? const Color(0xff83ad98);

class CatBedroomScene extends StatelessWidget {
  final GameStore store;
  final CatKind cat;
  final DateTime Function()? clock;
  final Widget? overlay;

  /// Lets the objects be dragged, like in the living room.
  final Widget Function(Map<DecorSlot, Rect> fixed)? itemsEditor;
  final PatioWeather? weather;
  const CatBedroomScene({
    super.key,
    required this.store,
    required this.cat,
    this.clock,
    this.overlay,
    this.itemsEditor,
    this.weather,
  });

  @override
  Widget build(BuildContext context) {
    final room = store.catCare.bedroom(cat);
    final name = cat == CatKind.maru ? 'Maru' : 'Lady';
    final poster = room.poster;
    return HouseDayCycle(
      clock: clock,
      builder: (context, light) => LayoutBuilder(
        builder: (context, bounds) {
          final width = bounds.maxWidth;
          final height = (width * .85).clamp(310.0, 430.0);
          final catSize = math.min(224.0, width * .56);
          final scene = Size(width, height);
          final cornerAt = shifted(
            Rect.fromLTWH(8, height * .56, width * .2, height * .34),
            room.moved[DecorSlot.corner],
            scene,
          );
          final pictureAt = shifted(
            Rect.fromLTWH(width * .09, height * .23, width * .21, height * .30),
            room.moved[DecorSlot.wall],
            scene,
          );
          return ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: SizedBox(
              height: height,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: CustomPaint(painter: _BedroomPainter(room, light)),
                    ),
                  ),
                  // The glass of the window that _BedroomPainter frames.
                  Positioned(
                    left: width * 278 / 400,
                    top: height * 70 / 340,
                    width: width * 81 / 400,
                    height: height * 110 / 340,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: HouseWindowView(
                        key: const ValueKey('bedroom-window'),
                        light: light,
                        weather: weather,
                        scene: store.prefs.getInt('home.windowScene') ?? 0,
                      ),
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
                      kind: room.decoration,
                      accent: bedroomColor(room.palette),
                      width: width * .2,
                      height: height * .34,
                      light: light,
                      treeKey: const ValueKey('bedroom-christmas-tree'),
                    ),
                  ),
                  Positioned(
                    left: 18,
                    top: 18,
                    child: Text(
                      name,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                        color: room.lamp ? light.text : Colors.white,
                      ),
                    ),
                  ),
                  Positioned.fromRect(
                    rect: pictureAt,
                    child: HouseWallArt(
                      kind: poster == null ? 'paw' : 'card',
                      poster: poster,
                      ownsPoster: (store.cards[poster] ?? 0) > 0,
                    ),
                  ),
                  Positioned.fill(
                    child: HouseItemsView(
                      room.items,
                      accent: bedroomColor(room.palette),
                      night: math.max(light.night, room.lamp ? 0 : .9),
                    ),
                  ),
                  Positioned(
                    left: (width - catSize) / 2,
                    bottom: height * .085,
                    child: CatMover(
                      left: (width - catSize) / 2,
                      right: (width - catSize) / 2,
                      up: height * .915 - catSize,
                      enabled: room.lamp,
                      shadow: catSize * .68,
                      builder: (context, held, _) => CatActor(
                        cat: cat,
                        size: catSize,
                        showLabel: false,
                        showShadow: false,
                        movable: true,
                        held: held,
                        sleeping: !room.lamp,
                        onPet: () => store.catCare.pet(cat),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedContainer(
                        key: const ValueKey('bedroom-darkness'),
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 650),
                        color: room.lamp
                            ? Colors.transparent
                            : const Color(0x990f142b),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 14,
                    bottom: 14,
                    child: FilledButton.icon(
                      key: const ValueKey('bedroom-light-toggle'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        backgroundColor: const Color(0xe631594c),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => store.catCare.decorateBedroom(
                        cat,
                        room.copyWith(lamp: !room.lamp),
                      ),
                      icon: Icon(
                        room.lamp
                            ? Icons.bedtime_rounded
                            : Icons.lightbulb_rounded,
                      ),
                      label: Text(room.lamp ? 'Apagar luz' : 'Encender luz'),
                    ),
                  ),
                  if (itemsEditor != null)
                    Positioned.fill(
                      child: itemsEditor!({
                        DecorSlot.wall: pictureAt,
                        if (room.decoration != 'none')
                          DecorSlot.corner: cornerAt,
                      }),
                    )
                  else if (overlay != null)
                    Positioned.fill(child: overlay!),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BedroomPainter extends CustomPainter {
  final CatBedroom room;
  final HouseLight light;
  const _BedroomPainter(this.room, this.light);

  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 400, size.height / 340);
    final accent = bedroomColor(room.palette);
    final wall = light.tint(
      Color.lerp(accent, const Color(0xfffff8eb), .82)!,
      const Color(0xff303249),
    );
    final bounds = const Rect.fromLTWH(0, 0, 400, 340);
    c.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [wall, Color.lerp(wall, accent, .2)!],
        ).createShader(bounds),
    );
    if (room.paper == 'plain') {
      const PawPatternPainter(
        spacing: 90,
        opacity: .08,
        pawScale: .8,
      ).paint(c, const Size(400, 250));
    } else {
      paintWallpaper(
        c,
        const Rect.fromLTWH(0, 0, 400, 250),
        room.paper,
        accent,
        night: light.night,
      );
    }
    Paint ink(Color color, [double? width]) => Paint()
      ..color = color
      ..style = width == null ? PaintingStyle.fill : PaintingStyle.stroke
      ..strokeWidth = width ?? 1
      ..strokeCap = StrokeCap.round;
    void box(Rect at, Color color, [double radius = 10]) => c.drawRRect(
      RRect.fromRectAndRadius(at, Radius.circular(radius)),
      ink(color),
    );
    final floor = light.tint(const Color(0xffcda984), const Color(0xff665965));
    c.drawRect(const Rect.fromLTWH(0, 250, 400, 90), ink(floor));
    for (var y = 264.0; y < 340; y += 23) {
      c.drawLine(
        Offset(0, y),
        Offset(400, y),
        ink(const Color(0xff987962).withValues(alpha: .3), 1),
      );
    }
    for (var x = 25.0; x < 400; x += 72) {
      c.drawLine(
        Offset(x, 250),
        Offset(x - 18, 340),
        ink(const Color(0xff987962).withValues(alpha: .25), 1),
      );
    }
    paintHouseFloor(
      c,
      const Rect.fromLTWH(0, 250, 400, 90),
      room.floor,
      accent,
      night: light.night,
    );
    box(const Rect.fromLTWH(270, 62, 98, 128), const Color(0xfff4e4cd), 14);
    box(
      const Rect.fromLTWH(278, 70, 82, 110),
      light.tint(const Color(0xffb8dfea), const Color(0xff303b63)),
      9,
    );
    for (final x in [263.0, 359.0]) {
      box(Rect.fromLTWH(x, 58, 13, 137), accent, 5);
    }
    if (room.rug != 'round' && room.rug != 'paw') {
      paintRug(c, const Rect.fromLTWH(74, 269, 252, 59), room.rug, accent);
    } else {
      c.drawOval(
        const Rect.fromLTWH(74, 269, 252, 59),
        ink(Color.lerp(accent, Colors.white, .4)!),
      );
      c.drawOval(
        const Rect.fromLTWH(83, 275, 234, 44),
        ink(accent.withValues(alpha: .3), 1.5),
      );
      if (room.rug == 'paw') {
        const PawPatternPainter(spacing: 70, opacity: .25, pawScale: .55).paint(
          c
            ..save()
            ..translate(84, 279),
          const Size(215, 25),
        );
      }
      if (room.rug == 'paw') c.restore();
    }
    final bed = const Rect.fromLTWH(116, 244, 174, 65);
    if (!const ['basket', 'cloud', 'star'].contains(room.bed)) {
      paintSeat(c, bed.inflate(6), room.bed, accent);
    } else if (room.bed == 'basket') {
      box(bed, const Color(0xffb68c63), 24);
      for (var y = 254.0; y < 305; y += 9) {
        c.drawLine(
          Offset(122, y),
          Offset(284, y),
          ink(const Color(0xffd2ad80), 2),
        );
      }
      c.drawOval(
        const Rect.fromLTWH(127, 239, 153, 48),
        ink(Color.lerp(accent, Colors.white, .52)!),
      );
    } else {
      box(
        bed,
        Color.lerp(accent, Colors.white, .48)!,
        room.bed == 'cloud' ? 32 : 22,
      );
      c.drawOval(
        const Rect.fromLTWH(129, 245, 147, 44),
        ink(accent.withValues(alpha: .65)),
      );
      if (room.bed == 'cloud') {
        for (var i = 0; i < 5; i++) {
          c.drawCircle(
            Offset(136 + i * 30.0, 294),
            14,
            ink(Color.lerp(accent, Colors.white, .55)!),
          );
        }
      }
      if (room.bed == 'star') {
        for (var i = 0; i < 6; i++) {
          final x = 134 + i * 26.0;
          c.drawCircle(Offset(x, 296), 3, ink(const Color(0xffffedb4)));
          c.drawLine(
            Offset(x - 5, 296),
            Offset(x + 5, 296),
            ink(const Color(0xffffedb4), 1),
          );
          c.drawLine(
            Offset(x, 291),
            Offset(x, 301),
            ink(const Color(0xffffedb4), 1),
          );
        }
      }
    }
    box(const Rect.fromLTWH(322, 224, 61, 58), const Color(0xffa27b63), 9);
    box(const Rect.fromLTWH(317, 216, 71, 14), const Color(0xffd1b094), 5);
    c.drawLine(
      const Offset(352, 214),
      const Offset(352, 181),
      ink(const Color(0xff9e7d66), 4),
    );
    box(const Rect.fromLTWH(338, 173, 28, 13), const Color(0xffc6a484), 5);
    c.drawPath(
      Path()
        ..moveTo(328, 177)
        ..lineTo(338, 148)
        ..lineTo(365, 148)
        ..lineTo(377, 177)
        ..close(),
      ink(room.lamp ? const Color(0xffffd894) : accent),
    );
    if (room.lamp) {
      c.drawCircle(
        const Offset(352, 177),
        57,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xffffce7a).withValues(alpha: .24),
              const Color(0xffffce7a).withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: Offset(352, 177), radius: 57)),
      );
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_BedroomPainter old) =>
      room != old.room || light != old.light;
}
