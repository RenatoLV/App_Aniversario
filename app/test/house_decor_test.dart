import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/christmas_season.dart';
import 'package:nuestro_rincon/app_theme.dart';
import 'package:nuestro_rincon/cat_care_screen.dart';
import 'package:nuestro_rincon/cat_character.dart';
import 'package:nuestro_rincon/cat_room.dart';
import 'package:nuestro_rincon/home.dart';
import 'package:nuestro_rincon/house_decor_tray.dart';
import 'package:nuestro_rincon/patio_screen.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'menu_test_profiles.dart';

void main() {
  setUp(() => christmasClock = () => DateTime(2026, 12, 6));
  tearDown(() => christmasClock = DateTime.now);
  test('Old saves keep the original house and new choices survive', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = GameStore(prefs);
    final care = store.catCare;
    expect(care.toJson().containsKey('house'), isFalse);
    expect(care.decor(HouseRoom.living).wall, 'picture');
    expect(care.decor(HouseRoom.living).corner, 'tree');
    await care.decorate(
      HouseRoom.living,
      care
          .decor(HouseRoom.living)
          .withSlot(DecorSlot.wall, 'card', poster: 6)
          .withSlot(DecorSlot.window, 'none'),
    );
    final again = GameStore(prefs).catCare.decor(HouseRoom.living);
    expect((again.wall, again.poster, again.window), ('card', 6, 'none'));
    // Unknown values from another version fall back instead of failing.
    final odd = RoomDecor.fromJson({
      'palette': 'neon',
      'wall': 'card',
      'corner': 7,
    }, HouseRoom.living);
    expect((odd.palette, odd.wall, odd.corner), ('cream', 'picture', 'tree'));
    store.dispose();
  });

  for (final (size, scale) in menuProfiles) {
    testWidgets('The home door has no sign and every room can be decorated '
        'at $size x$scale', (t) async {
      final store = await prepareMenu(t, size, scale);
      store.cards[6] = 1;
      Future<void> tap(String key) async {
        final target = find.byKey(ValueKey(key));
        if (target.evaluate().isEmpty) {
          // Options further along the tray are built as it scrolls.
          await t.dragUntilVisible(
            target,
            find.descendant(
              of: find.byType(DecorTray),
              matching: find.byType(ListView),
            ),
            const Offset(-80, 0),
          );
        }
        await t.ensureVisible(target);
        await t.pump(const Duration(milliseconds: 300));
        await t.tap(target);
        await t.pump();
        await t.pump(const Duration(milliseconds: 450));
        expect(t.takeException(), isNull, reason: key);
      }

      await t.pumpWidget(RinconApp(store: store));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Patio'), findsNothing);
      expect(find.byKey(const ValueKey('home-patio-door')), findsOneWidget);
      expect(find.bySemanticsLabel('Abrir la puerta al patio'), findsOneWidget);
      // Opens at once: the double tap no longer delays the buttons.
      await t.tap(find.byKey(const ValueKey('home-decorate')));
      await t.pump();
      expect(
        find.byType(CatCareScreen, skipOffstage: false),
        findsOneWidget,
      );
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byType(DecorTray), findsOneWidget);

      await tap('room-rose');
      await tap('decor-spot-wall');
      await tap('room-poster-6');
      await tap('decor-spot-corner');
      await tap('room-books');
      await tap('decor-slot-seat');
      await tap('room-cloud');
      final living = store.catCare.decor(HouseRoom.living);
      expect(
        (living.palette, living.wall, living.poster, living.corner, living.seat),
        ('rose', 'card', 6, 'books', 'cloud'),
      );
      for (final room in ['food', 'bath', 'bedroom']) {
        await tap('care-room-$room');
        await tap('decor-slot-palette');
        await tap('room-lavender');
        for (final key in ['decor-done', 'decor-slot-palette']) {
          expect(
            t.getSize(find.byKey(ValueKey(key))).height,
            greaterThanOrEqualTo(48),
          );
        }
      }
      expect(store.catCare.decor(HouseRoom.food).palette, 'lavender');
      expect(store.catCare.decor(HouseRoom.bath).palette, 'lavender');
      expect(store.catCare.bedroom(CatKind.maru).palette, 'lavender');
      await tap('care-room-wardrobe');
      await tap('decor-slot-corner');
      await tap('room-plant');
      expect(store.catCare.decor(HouseRoom.wardrobe).corner, 'plant');
      await tap('decor-done');
      expect(find.byType(DecorTray), findsNothing);
      await t.pumpWidget(const SizedBox());
      store.dispose();
    });
  }

  testWidgets('The living room inside the house still leads to the patio', (
    t,
  ) async {
    final store = await prepareMenu(t, const Size(390, 844), 1);
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: CatCareScreen(store: store, initialRoom: HouseRoom.living),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(CatRoom), findsOneWidget);
    final door = t.getRect(find.byKey(const ValueKey('home-patio-door')));
    await t.tapAt(door.topCenter + const Offset(0, 24));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(PatioScreen), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    store.dispose();
  });
}
