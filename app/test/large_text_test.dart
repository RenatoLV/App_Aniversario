import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/cat_care_screen.dart';
import 'package:nuestro_rincon/cat_character.dart';
import 'package:nuestro_rincon/leap_screen.dart';
import 'package:nuestro_rincon/marus_zombies/mz_catalog.dart';
import 'package:nuestro_rincon/marus_zombies/mz_painter.dart';
import 'package:nuestro_rincon/marus_zombies/mz_widgets.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:nuestro_rincon/wordle.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Small phone with 200 % text and a common one with normal text.
const screens = [(Size(320, 640), 2.0), (Size(390, 844), 1.0)];

Future<GameStore> prepare(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final store = GameStore(await SharedPreferences.getInstance());
  addTearDown(store.dispose);
  return store;
}

Widget app(double scale, Widget home) => MaterialApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: true),
    child: child!,
  ),
  home: home,
);

void main() {
  for (final (size, scale) in screens) {
    final where = 'at ${size.width.toInt()}x${size.height.toInt()} x$scale';

    testWidgets('Wordlady keeps letters inside their squares $where', (
      tester,
    ) async {
      final store = await prepare(tester, size);
      await tester.runAsync(() async {
        await tester.pumpWidget(app(scale, WordleScreen(store: store)));
        for (
          var i = 0;
          i < 400 &&
              find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump();
        }
      });
      expect(tester.takeException(), isNull);
      final send = find.text('ENVIAR');
      await tester.scrollUntilVisible(send, 120);
      await tester.ensureVisible(send);
      await tester.pump();
      final key = tester.getRect(
        find.ancestor(of: send, matching: find.byType(InkWell)),
      );
      final letters = tester.getRect(send);
      expect(key.height, greaterThanOrEqualTo(48));
      expect(letters.left, greaterThanOrEqualTo(key.left - .1));
      expect(letters.right, lessThanOrEqualTo(key.right + .1));
      await Scrollable.ensureVisible(
        tester.element(find.text('Q')),
        alignment: .5,
      );
      await tester.pump();
      await tester.tap(find.text('Q'));
      await tester.pump();
      final typed = find.descendant(
        of: find.byType(AspectRatio),
        matching: find.text('Q'),
      );
      await tester.scrollUntilVisible(typed, -120);
      final square = tester.getRect(
        find.ancestor(of: typed, matching: find.byType(AspectRatio)),
      );
      expect(tester.getRect(typed).height, lessThanOrEqualTo(square.height));
      expect(tester.takeException(), isNull);
    });

    testWidgets('The wardrobe has full-size controls $where', (tester) async {
      final semantics = tester.ensureSemantics();
      final store = await prepare(tester, size);
      await tester.pumpWidget(
        app(scale, CatCareScreen(store: store, initialCat: CatKind.lady)),
      );
      await tester.pump();
      await tester.ensureVisible(find.text('Ropa').first);
      await tester.tap(find.text('Ropa').first);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      for (final id in [
        'wardrobe-cat-maru',
        'wardrobe-cat-lady',
        'wardrobe-tab-head',
        'care-undress',
      ]) {
        final box = tester.getRect(find.byKey(ValueKey(id)));
        expect(box.height, greaterThanOrEqualTo(48), reason: id);
        expect(box.width, greaterThanOrEqualTo(48), reason: id);
      }
      expect(
        tester.getSemantics(find.byKey(const ValueKey('wardrobe-cat-lady'))),
        matchesSemantics(
          label: 'Lady',
          isSelected: true,
          hasSelectedState: true,
          isButton: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('Leap keeps the banner below the score $where', (tester) async {
      final store = await prepare(tester, size);
      await tester.pumpWidget(app(scale, LeapScreen(store: store)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      final score = tester.getRect(find.textContaining('récord').first);
      final banner = tester.getRect(find.byType(AnimatedOpacity).first);
      expect(banner.top, greaterThanOrEqualTo(score.bottom));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('A seed card reads its price once $where', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        app(scale, const Center(child: MzSeedCard(cat: MzCat.launcher))),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(MzCatPortrait)).height,
        greaterThan(40),
      );
      expect(
        find.bySemanticsLabel(RegExp('${mzCats[MzCat.launcher]!.cost}')),
        findsOneWidget,
      );
      semantics.dispose();
    });
  }

  testWidgets('Opening the house in the bath already runs the water', (
    tester,
  ) async {
    final store = await prepare(tester, const Size(390, 844));
    await tester.pumpWidget(
      MaterialApp(
        home: CatCareScreen(store: store, initialRoom: HouseRoom.bath),
      ),
    );
    await tester.pump();
    expect(tester.hasRunningAnimations, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
