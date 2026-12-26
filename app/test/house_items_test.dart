import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/app_theme.dart';
import 'package:nuestro_rincon/cat_care_screen.dart';
import 'package:nuestro_rincon/cat_character.dart';
import 'package:nuestro_rincon/house_items.dart';
import 'package:nuestro_rincon/house_items_art.dart';
import 'package:nuestro_rincon/house_decor_art.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'menu_test_profiles.dart';
import 'wave_two_shots.dart';

Future<int> _inked(void Function(Canvas c, Size s) paint, Size size) async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder), size);
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.ceil(), size.height.ceil());
  final bytes = (await image.toByteData())!.buffer.asUint8List();
  picture.dispose();
  image.dispose();
  var n = 0;
  for (var i = 3; i < bytes.length; i += 4) {
    if (bytes[i] > 40) n++;
  }
  return n;
}

void main() {
  if (Platform.environment['UI_SHOTS'] case final folder?) {
    testWidgets('sheet of objects', (t) async {
      await t.runAsync(() async {
        const cols = 10, side = 130.0;
        final rows = (houseItems.length / cols).ceil();
        final recorder = ui.PictureRecorder();
        final c = Canvas(recorder);
        c.drawColor(const Color(0xfffaf1e2), BlendMode.src);
        for (final (i, k) in houseItems.indexed) {
          c.save();
          c.translate(i % cols * side + 8, i ~/ cols * side + 8);
          HouseItemThumb(k.id, null).paint(c, const Size(114, 114));
          c.restore();
        }
        final image = await recorder.endRecording().toImage(
          (cols * side).toInt(),
          (rows * side).toInt(),
        );
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$folder/objetos.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    });
    for (final (room, size, scale) in [
      (HouseRoom.living, const Size(390, 844), 1.0),
      (HouseRoom.food, const Size(390, 844), 1.0),
      (HouseRoom.bath, const Size(390, 844), 1.0),
      (HouseRoom.bedroom, const Size(390, 844), 1.0),
      (HouseRoom.living, const Size(320, 640), 2.0),
    ]) {
      testWidgets('shot ${room.name} $size', (t) async {
        final store = await prepareMenu(t, size, scale), care = store.catCare;
        const pieces = [
          HouseItem('sofa', x: .32, y: .85),
          HouseItem('floorlamp', x: .08, y: .75),
          HouseItem('fairy', x: .5, y: .1),
          HouseItem('monstera', x: .68, y: .8),
          HouseItem('volantin', x: .47, y: .48),
          HouseItem('yarn', x: .55, y: .95),
          HouseItem('duck', x: .9, y: .95),
        ];
        await care.decorate(
          room,
          care
              .decor(room)
              .withSlot(DecorSlot.palette, 'mint')
              .withSlot(DecorSlot.paper, 'clouds')
              .withSlot(DecorSlot.floor, 'checks')
              .withSlot(DecorSlot.rug, 'heart')
              .withSlot(DecorSlot.seat, 'donut')
              .withSlot(DecorSlot.corner, 'tower')
              .arranged(items: pieces),
        );
        await care.decorateBedroom(
          CatKind.maru,
          care
              .bedroom(CatKind.maru)
              .copyWith(
                palette: 'night',
                paper: 'stars',
                floor: 'parquet',
                bed: 'royal',
                rug: 'rainbow',
                items: pieces,
              ),
        );
        await t.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            home: CatCareScreen(
              store: store,
              initialRoom: room,
              startDecorating: true,
              clock: () => DateTime(2026, 8, 1, 14),
            ),
          ),
        );
        await t.pump(const Duration(milliseconds: 500));
        await t.tap(find.byKey(const ValueKey('decor-slot-items')));
        await t.pump(const Duration(milliseconds: 500));
        if (scale == 2) {
          await t.tap(find.byKey(const ValueKey('item-sofa')));
          await t.pump(const Duration(milliseconds: 500));
          await t.pump(const Duration(milliseconds: 500));
        }
        await waveShot(t, 'casa-${room.name}-${size.width.toInt()}');
        await t.pumpWidget(const SizedBox());
        store.dispose();
      });
    }
  }
  test('every object is unique, drawn and has a place', () async {
    expect(houseItems.length, greaterThanOrEqualTo(70));
    expect({for (final k in houseItems) k.id}.length, houseItems.length);
    expect({for (final k in houseItems) k.label}.length, houseItems.length);
    for (final k in houseItems) {
      final size = Size(80 * k.aspect, 80);
      final n = await _inked(
        (c, s) => paintHouseItem(c, Offset.zero & s, k.id),
        size,
      );
      expect(n / (size.width * size.height), greaterThan(.12), reason: k.id);
      for (final room in HouseRoom.values) {
        final item = HouseItem.fresh(k.id, room, 3);
        final at = item.rect(const Size(300, 300));
        expect(at.top, greaterThanOrEqualTo(-1), reason: '${k.id} $room');
        expect(at.bottom, lessThanOrEqualTo(300), reason: '${k.id} $room');
        if (k.place == ItemPlace.floor) {
          expect(at.bottom, greaterThan(floorLine(room) * 300));
        }
      }
    }
  });

  test('papers, floors, rugs and seats are all drawn', () async {
    const size = Size(200, 60);
    for (final kind in RoomDecor.papers.skip(1)) {
      expect(
        await _inked(
          (c, s) => paintWallpaper(c, Offset.zero & s, kind, null),
          size,
        ),
        greaterThan(300),
        reason: kind,
      );
    }
    for (final kind in RoomDecor.floors.skip(1)) {
      expect(
        await _inked(
          (c, s) => paintHouseFloor(c, Offset.zero & s, kind, null),
          size,
        ),
        greaterThan(9000),
        reason: kind,
      );
    }
    for (final kind in RoomDecor.rugs.where((k) => k != 'none')) {
      expect(
        await _inked((c, s) => paintRug(c, Offset.zero & s, kind, null), size),
        greaterThan(4000),
        reason: kind,
      );
    }
    for (final kind in RoomDecor.seats.where((k) => k != 'none')) {
      expect(
        await _inked((c, s) => paintSeat(c, Offset.zero & s, kind, null), size),
        greaterThan(4000),
        reason: kind,
      );
    }
  });

  test('objects are saved, and broken or old saves never fail', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = GameStore(prefs), care = store.catCare;
    final living = care.decor(HouseRoom.living);
    expect(living.toJson().keys, isNot(contains('items')));
    await care.decorate(
      HouseRoom.living,
      living.arranged(
        items: const [HouseItem('sofa', x: .3, y: .9, scale: 1.2, flip: true)],
        moved: const {DecorSlot.wall: Offset(.1, .2)},
      ),
    );
    await care.decorateBedroom(
      CatKind.lady,
      care
          .bedroom(CatKind.lady)
          .copyWith(
            palette: 'mint',
            paper: 'stars',
            items: const [HouseItem('moon', x: .6, y: .3)],
          ),
    );
    final again = GameStore(prefs).catCare;
    final sofa = again.decor(HouseRoom.living).items.single;
    expect((sofa.id, sofa.x, sofa.scale, sofa.flip), ('sofa', .3, 1.2, true));
    expect(
      again.decor(HouseRoom.living).moved[DecorSlot.wall],
      const Offset(.1, .2),
    );
    expect(again.bedroom(CatKind.lady).items.single.id, 'moon');
    expect(again.bedroom(CatKind.lady).paper, 'stars');
    expect(again.bedroom(CatKind.maru).items, isEmpty);
    // Changing something else keeps what was arranged.
    expect(
      again
          .decor(HouseRoom.living)
          .withSlot(DecorSlot.rug, 'heart')
          .items
          .single
          .id,
      'sofa',
    );
    final odd = RoomDecor.fromJson({
      'items': [
        7,
        {'id': 'from-the-future', 'x': 1},
        {'id': 'yarn', 'x': 99, 'y': double.nan, 's': -4},
        for (var i = 0; i < 60; i++) {'id': 'duck', 'x': .5, 'y': .5},
      ],
      'moved': {
        'wall': {'x': 'a'},
        'door': {'x': 1, 'y': 1},
      },
      'paper': 'gold',
    }, HouseRoom.food);
    expect(odd.items.length, HouseItem.perRoom);
    expect((odd.items.first.id, odd.items.first.x), ('yarn', .96));
    expect(odd.items.first.scale, HouseItem.minScale);
    expect((odd.moved.length, odd.paper), (0, 'plain'));
    store.dispose();
  });

  test('a Lucky Palace piece is placed only once it is won', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = GameStore(prefs);
    expect(store.catCare.ownsDecor('viprug'), isFalse);
    await store.catCare.unlockDecor('sofa');
    await store.catCare.unlockDecor('viprug');
    expect(GameStore(prefs).catCare.ownsDecor('viprug'), isTrue);
    expect(GameStore(prefs).catCare.ownsDecor('sofa'), isFalse);
    store.dispose();
  });

  for (final (size, scale) in menuProfiles) {
    testWidgets('objects are added, dragged and arranged at $size x$scale', (
      t,
    ) async {
      final store = await prepareMenu(t, size, scale), care = store.catCare;
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: CatCareScreen(
            store: store,
            initialRoom: HouseRoom.living,
            startDecorating: true,
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 400));
      Future<void> tap(String key) async {
        final target = find.byKey(ValueKey(key));
        await t.ensureVisible(target);
        await t.pump(const Duration(milliseconds: 300));
        await t.tap(target);
        await t.pump();
        for (var i = 0; i < 4; i++) {
          await t.pump(const Duration(milliseconds: 200));
        }
        expect(t.takeException(), isNull, reason: key);
      }

      List<HouseItem> items() => care.decor(HouseRoom.living).items;
      await tap('decor-slot-items');
      await tap('item-armchair');
      expect(items().single.id, 'armchair');
      final before = items().single;
      final handle = find.byKey(const ValueKey('move-item-0'));
      expect(t.getSize(handle).shortestSide, greaterThanOrEqualTo(48));
      final list = t
          .stateList<ScrollableState>(find.byType(Scrollable))
          .where((s) => s.position.axis == Axis.vertical)
          .map((s) => s.position.pixels)
          .toList();
      // Straight up and sideways: the page must not scroll instead.
      final finger = await t.startGesture(t.getCenter(handle));
      await finger.moveBy(const Offset(-30, 0));
      await finger.moveBy(const Offset(-30, 4));
      await t.pump();
      expect(items().single.x, lessThan(before.x - .1));
      await finger.up();
      await t.pump();
      expect(
        t
            .stateList<ScrollableState>(find.byType(Scrollable))
            .where((s) => s.position.axis == Axis.vertical)
            .map((s) => s.position.pixels)
            .toList(),
        list,
      );
      // Written once the finger leaves.
      expect(
        GameStore(store.prefs).catCare.decor(HouseRoom.living).items.single.x,
        closeTo(items().single.x, .002),
      );
      // The same without dragging.
      final x = items().single.x;
      await tap('arrange-right');
      expect(items().single.x, closeTo(x + .04, .002));
      await tap('arrange-bigger');
      expect(items().single.scale, closeTo(1.15, .001));
      await tap('arrange-flip');
      expect(items().single.flip, isTrue);
      for (final id in ['more', 'left', 'smaller', 'front', 'remove']) {
        expect(
          t.getSize(find.byKey(ValueKey('arrange-$id'))).shortestSide,
          greaterThanOrEqualTo(48),
        );
      }
      await tap('arrange-more');
      // The picture moves too and goes back home.
      await t.ensureVisible(find.byKey(const ValueKey('move-wall')));
      await t.pump(const Duration(milliseconds: 300));
      await t.drag(
        find.byKey(const ValueKey('move-wall')),
        const Offset(-40, 10),
      );
      await t.pump();
      expect(
        care.decor(HouseRoom.living).moved[DecorSlot.wall]!.dx,
        lessThan(0),
      );
      await tap('arrange-home');
      expect(care.decor(HouseRoom.living).moved, isEmpty);
      await tap('arrange-more');
      // Families, and the pieces that must be won.
      await tap('items-group');
      await tap('items-group-casino');
      await tap('item-viprug');
      expect(items().length, 1);
      expect(find.textContaining('Se gana con premios'), findsOneWidget);
      await tap('items-group');
      await tap('items-clear');
      await tap('items-clear-yes');
      expect(items(), isEmpty);
      // Every other room arranges its own.
      for (final room in ['food', 'bath', 'bedroom']) {
        await tap('care-room-$room');
        await tap('decor-slot-items');
        if (find.byKey(const ValueKey('item-yarn')).evaluate().isEmpty) {
          await tap('items-group');
          await tap('items-group-toys');
        }
        await tap('item-yarn');
        await tap('arrange-more');
        await tap('decor-slot-floor');
        await tap('room-dark');
      }
      expect(care.decor(HouseRoom.food).items.single.id, 'yarn');
      expect(care.decor(HouseRoom.bath).floor, 'dark');
      expect(care.bedroom(CatKind.maru).items.single.id, 'yarn');
      expect(care.bedroom(CatKind.lady).items, isEmpty);
      await t.pumpWidget(const SizedBox());
      store.dispose();
    });
  }
}
