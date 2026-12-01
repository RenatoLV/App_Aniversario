import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nuestro_rincon/cat_care_screen.dart';
import 'package:nuestro_rincon/cat_character.dart';
import 'package:nuestro_rincon/store.dart';

void main() {
  testWidgets(
    'Unaffordable garments can be tried live, and food offers show stock and the shortfall',
    (t) async {
      t.view.physicalSize = const Size(320, 740);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      final store = GameStore(await SharedPreferences.getInstance())..coins = 3;
      await t.pumpWidget(MaterialApp(home: CatCareScreen(store: store)));
      final fridge = find.byKey(const ValueKey('care-fridge'));
      await t.ensureVisible(fridge);
      await t.tap(fridge);
      await t.pump();
      await t.pump(const Duration(milliseconds: 320));
      expect(find.text('Faltan 7 monedas'), findsOneWidget);
      expect(
        t
            .widget<TextButton>(find.byKey(const ValueKey('buy-food-kibble')))
            .onPressed,
        isNull,
      );
      await t.tap(find.text('Ropa'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      final garment = find.byKey(const ValueKey('wear-collar_bell'));
      await t.scrollUntilVisible(garment, 140);
      await t.ensureVisible(garment);
      await t.pump();
      await t.tap(garment);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('Te faltan 97 monedas'), findsOneWidget);
      expect(find.text('Probando en vivo'), findsWidgets);
      expect(
        t
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Comprar'))
            .onPressed,
        isNull,
      );
      final stageCat = t.widget<CatActor>(
        find.byKey(const ValueKey('care-cat-maru')),
      );
      expect(stageCat.outfit!.neck, 'collar_bell');
      expect(store.coins, 3);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Trying clothes on either cat never spends, unlocks or persists them',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = GameStore(prefs)..coins = 350;
      await store.catCare.equip(CatKind.maru, clothingById('beanie')!);
      await store.save();
      final before = store.catCare.toJson();
      await tester.pumpWidget(
        MaterialApp(
          home: CatCareScreen(
            store: store,
            clock: () => DateTime(2026, 10, 3, 23),
          ),
        ),
      );
      await tester.tap(find.text('Ropa'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final garment = find.byKey(const ValueKey('wear-collar_bell'));
      await tester.scrollUntilVisible(garment, 140);
      await tester.ensureVisible(garment);
      await tester.pump();
      await tester.tap(garment);
      await tester.pump(const Duration(milliseconds: 300));
      final maruStage = tester.widget<CatActor>(
        find.byKey(const ValueKey('care-cat-maru')),
      );
      expect(maruStage.outfit!.neck, 'collar_bell');
      expect(maruStage.outfit!.head, 'beanie');

      // Switch to Lady while keeping saved state untouched.
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('wardrobe-cat-lady')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.scrollUntilVisible(garment, 140);
      await tester.ensureVisible(garment);
      await tester.pump();
      await tester.tap(garment);
      await tester.pump(const Duration(milliseconds: 300));
      final ladyStage = tester.widget<CatActor>(
        find.byKey(const ValueKey('care-cat-lady')),
      );
      expect(ladyStage.cat, CatKind.lady);
      expect(ladyStage.outfit!.neck, 'collar_bell');
      expect(store.coins, 350);
      expect(store.catCare.toJson(), before);
      expect(tester.takeException(), isNull);

      // Reset clears trials without modifying storage.
      await tester.tap(find.byKey(const ValueKey('wardrobe-reset')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        tester
            .widget<CatActor>(find.byKey(const ValueKey('care-cat-lady')))
            .outfit!
            .neck,
        isNull,
      );
      final restored = GameStore(prefs);
      expect(restored.coins, 350);
      expect(restored.catCare.toJson(), before);

      // Re-select collar_bell on Lady and buy/apply it.
      await tester.scrollUntilVisible(garment, 140);
      await tester.ensureVisible(garment);
      await tester.pump();
      await tester.tap(garment);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.widgetWithText(FilledButton, 'Comprar'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(store.coins, 250);
      expect(store.catCare.ownsClothing(clothingById('collar_bell')!), isTrue);
      expect(store.catCare.outfit(CatKind.lady).neck, 'collar_bell');
      expect(store.catCare.outfit(CatKind.maru).head, 'beanie');
      expect(store.catCare.outfit(CatKind.maru).neck, isNull);
      expect(GameStore(prefs).coins, 250);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
