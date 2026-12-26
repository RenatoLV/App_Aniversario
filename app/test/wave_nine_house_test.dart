import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nuestro_rincon/cat_care_art.dart';
import 'package:nuestro_rincon/cat_care_screen.dart';
import 'package:nuestro_rincon/cat_character.dart';
import 'package:nuestro_rincon/christmas_decor.dart';
import 'package:nuestro_rincon/christmas_season.dart';
import 'package:nuestro_rincon/house_day_cycle.dart';
import 'package:nuestro_rincon/house_decor_art.dart';
import 'package:nuestro_rincon/patio_art.dart';
import 'package:nuestro_rincon/patio_screen.dart';
import 'package:nuestro_rincon/patio_weather.dart';
import 'package:nuestro_rincon/store.dart';
import 'menu_test_profiles.dart';

PatioWeather _weather(GameStore store) => PatioWeather(
  store.prefs,
  client: MockClient(
    (_) async => http.Response(
      jsonEncode({
        'current': {
          'weather_code': 2,
          'temperature_2m': 17,
          'wind_speed_10m': 8,
        },
      }),
      200,
    ),
  ),
);

PatioBackdrop _sky(WidgetTester t) => t
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((w) => w.painter)
    .whereType<PatioBackdrop>()
    .first;

Future<GameStore> _care(
  WidgetTester t,
  HouseRoom room, {
  Map<String, dynamic>? cats,
}) async {
  final store = await prepareMenu(t, const Size(390, 1000), 1);
  addTearDown(store.dispose);
  if (cats != null) store.catCare.restore(cats);
  await t.pumpWidget(
    MaterialApp(
      home: CatCareScreen(store: store, initialRoom: room),
    ),
  );
  await t.pump(const Duration(milliseconds: 100));
  return store;
}

void main() {
  tearDown(() => christmasClock = DateTime.now);

  testWidgets('The patio sky follows the weather as soon as it arrives', (
    t,
  ) async {
    final store = await prepareMenu(t, const Size(390, 844), 1);
    addTearDown(store.dispose);
    final weather = _weather(store);
    await t.pumpWidget(
      MaterialApp(
        home: PatioScreen(store: store, weather: weather),
      ),
    );
    await t.runAsync(weather.refresh);
    await t.pump();
    expect(weather.conditions, isNotNull);
    expect(_sky(t).conditions, weather.conditions);
    await t.pumpWidget(const SizedBox());
    weather.dispose();
  });

  testWidgets('Clothes changed elsewhere show on the patio at once', (t) async {
    final store = await prepareMenu(t, const Size(390, 844), 1);
    addTearDown(store.dispose);
    final weather = _weather(store);
    await t.pumpWidget(
      MaterialApp(
        home: PatioScreen(store: store, weather: weather),
      ),
    );
    await t.pump(const Duration(milliseconds: 50));
    await store.catCare.applyOutfit(CatKind.maru, const CatOutfit());
    await t.pump();
    final before = t
        .widgetList<CatActor>(find.byType(CatActor))
        .firstWhere((a) => a.cat == CatKind.maru);
    expect(before.outfit, const CatOutfit());
    final item = clothingById('shirt_stripes')!;
    await store.catCare.equip(CatKind.maru, item);
    await t.pump();
    final after = t
        .widgetList<CatActor>(find.byType(CatActor))
        .firstWhere((a) => a.cat == CatKind.maru);
    expect(after.outfit!.at(item.slot), item.id);
    await t.pumpWidget(const SizedBox());
    weather.dispose();
  });

  testWidgets('Little trees outside the living room blink in December', (
    t,
  ) async {
    christmasClock = () => DateTime(2025, 12, 10);
    Widget corner() => MaterialApp(
      home: Center(
        child: HouseCorner(
          kind: 'tree',
          accent: Colors.teal,
          width: 80,
          height: 110,
          light: HouseLight.at(DateTime(2025, 12, 10, 12)),
        ),
      ),
    );
    await t.pumpWidget(corner());
    expect(
      t
          .widget<ChristmasTreeWidget>(find.byType(ChristmasTreeWidget))
          .continuous,
      isTrue,
    );
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Too many caresses stop adding happiness', (t) async {
    var pets = 0;
    await t.pumpWidget(
      MaterialApp(
        home: Center(
          child: CatActor(cat: CatKind.maru, size: 120, onPet: () => pets++),
        ),
      ),
    );
    for (var i = 0; i < 9; i++) {
      await t.tap(find.byType(CatActor));
      await t.pump(const Duration(milliseconds: 60));
    }
    expect(pets, 5);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('A little soap never makes a whole bath', (t) async {
    final store = await _care(
      t,
      HouseRoom.bath,
      cats: {
        'maru': {'food': 50, 'clean': 20},
      },
    );
    await t.tap(find.byKey(const ValueKey('bath-soap')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('care-pelaje')));
    await t.pump(const Duration(milliseconds: 50));
    await t.tap(find.byKey(const ValueKey('bath-shower')));
    await t.pump();
    final center = t.getCenter(find.byKey(const ValueKey('care-pelaje')));
    final hand = await t.startGesture(center);
    for (var i = 0; i < 60; i++) {
      await hand.moveTo(center + Offset(-60 + 120 * (i % 20) / 19, -40));
      await t.pump(const Duration(milliseconds: 100));
    }
    await hand.up();
    await t.pump();
    expect(store.catCare.needs(CatKind.maru).clean, 20);
    expect(find.textContaining('ponle más jabón'), findsWidgets);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('A tap with the shower does not leave it running', (t) async {
    await _care(t, HouseRoom.bath);
    await t.tap(find.byKey(const ValueKey('bath-shower')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('care-pelaje')));
    await t.pump(const Duration(milliseconds: 700));
    double phase() => t
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<BathScenePainter>()
        .single
        .phase;
    final rest = phase();
    await t.pump(const Duration(milliseconds: 300));
    expect(phase(), rest);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('The food shelf can be dragged to the cat', (t) async {
    final store = await _care(
      t,
      HouseRoom.food,
      cats: {
        'maru': {'food': 20, 'clean': 80},
      },
    );
    final chip = find.byKey(const ValueKey('shelf-kibble'));
    await t.ensureVisible(chip);
    await t.pump();
    final stock = store.catCare.stock(CatFood.kibble);
    final finger = await t.startGesture(t.getCenter(chip));
    await finger.moveBy(const Offset(0, -30));
    await t.pump(); // The room scrolls until the cat is in reach.
    await t.pump(const Duration(milliseconds: 300));
    await finger.moveTo(t.getCenter(find.byType(DragTarget<CatFood>)));
    await t.pump();
    await finger.up();
    await t.pump();
    await t.pump(const Duration(seconds: 3));
    expect(store.catCare.stock(CatFood.kibble), stock - 1);
    await t.pumpWidget(const SizedBox());
  });
}
