import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nuestro_rincon/cat_care_screen.dart';
import 'package:nuestro_rincon/cat_character.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:nuestro_rincon/wardrobe_studio.dart';

void main() {
  testWidgets(
    'WardrobeStudio displays all 6 categories, Lucky Palace protection, 360 rotation and back navigation',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = GameStore(prefs)..coins = 1000;
      await store.catCare.equip(CatKind.lady, clothingById('collar_heart')!);

      await tester.pumpWidget(
        MaterialApp(
          home: CatCareScreen(
            store: store,
            initialCat: CatKind.lady,
            clock: () => DateTime(2026, 10, 3, 23),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Ropa'));
      await tester.pump(const Duration(milliseconds: 320));
      expect(find.byType(WardrobeStudio), findsOneWidget);

      // Verify all 6 requested category tabs are rendered.
      for (final label in const [
        'Todo',
        'Accesorios',
        'Collares',
        'Gorros',
        'Cara',
        'Poleras',
      ]) {
        expect(find.text(label), findsOneWidget);
      }

      // Switch to Gorros and verify glasses/shirt are filtered out cleanly.
      await tester.tap(find.byKey(const ValueKey('wardrobe-tab-head')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byKey(const ValueKey('wear-beanie')), findsOneWidget);
      expect(find.byKey(const ValueKey('wear-glasses')), findsNothing);

      // Try on Lucky Palace exclusive item (unowned): live preview works, Apply cannot unlock it.
      await tester.tap(find.byKey(const ValueKey('wear-casino_crown')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Probando en vivo'), findsWidgets);
      expect(find.text('Lucky Palace'), findsWidgets);
      expect(
        tester
            .widget<CatActor>(find.byKey(const ValueKey('care-cat-lady')))
            .outfit!
            .head,
        'casino_crown',
      );
      await tester.tap(find.byKey(const ValueKey('wardrobe-apply')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        store.catCare.ownsClothing(clothingById('casino_crown')!),
        isFalse,
      );
      expect(store.catCare.outfit(CatKind.lady).head, isNull);
      expect(find.byKey(const ValueKey('wardrobe-error')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Clear trial without losing underlying equipped collar_heart.
      await tester.tap(find.byKey(const ValueKey('wardrobe-clear-try')));
      await tester.pump(const Duration(milliseconds: 250));
      final afterClear = tester.widget<CatActor>(
        find.byKey(const ValueKey('care-cat-lady')),
      );
      expect(afterClear.outfit!.head, isNull);
      expect(afterClear.outfit!.neck, 'collar_heart');

      // Rotate Frente -> Perfil -> Espalda -> arrow turn.
      await tester.tap(find.byKey(const ValueKey('turn-profile')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(
        tester
            .widget<CatActor>(find.byKey(const ValueKey('care-cat-lady')))
            .turn,
        closeTo(0.48, 0.05),
      );
      await tester.tap(find.byKey(const ValueKey('turn-back')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(
        tester
            .widget<CatActor>(find.byKey(const ValueKey('care-cat-lady')))
            .turn,
        closeTo(1.0, 0.05),
      );
      await tester.tap(find.byKey(const ValueKey('turn-front')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(
        tester
            .widget<CatActor>(find.byKey(const ValueKey('care-cat-lady')))
            .turn,
        closeTo(0.0, 0.05),
      );

      // Back to La casita preserves Lady and collar_heart.
      await tester.tap(find.byKey(const ValueKey('wardrobe-back')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(WardrobeStudio), findsNothing);
      expect(store.catCare.outfit(CatKind.lady).neck, 'collar_heart');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'WardrobeStudio renders without overflow on 320x640 x2.0 and 390x844 x1.0 with reduced motion',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = GameStore(prefs)..coins = 500;

      for (final (size, scale, reduced) in const [
        (Size(320, 640), 2.0, false),
        (Size(390, 844), 1.0, false),
        (Size(320, 640), 2.0, true),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                size: size,
                textScaler: TextScaler.linear(scale),
                disableAnimations: reduced,
              ),
              child: child!,
            ),
            home: CatCareScreen(
              key: ValueKey('$size-$scale-$reduced'),
              store: store,
              initialCat: CatKind.lady,
            ),
          ),
        );
        await tester.pump();
        final ropaTab = find.byKey(const ValueKey('care-room-wardrobe'));
        await tester.ensureVisible(ropaTab);
        await tester.pump();
        await tester.tap(ropaTab);
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(WardrobeStudio), findsOneWidget);

        // Tap an unowned garment so the mobile selected dock is active too.
        final bell = find.byKey(const ValueKey('wear-collar_bell'));
        await tester.scrollUntilVisible(
          bell,
          120,
          scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
        );
        await tester.ensureVisible(bell);
        await tester.pump();
        await tester.tap(bell);
        await tester.pump();
        final ex = tester.takeException();
        expect(ex, isNull, reason: 'At $size x$scale (reduced=$reduced): $ex');
      }
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
