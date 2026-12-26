import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/app_theme.dart';
import 'package:nuestro_rincon/bloc_drawing.dart';
import 'package:nuestro_rincon/card_palette.dart';
import 'package:nuestro_rincon/card_reveal_art.dart';
import 'package:nuestro_rincon/cat_care_screen.dart';
import 'package:nuestro_rincon/cat_character.dart';
import 'package:nuestro_rincon/cat_room.dart';
import 'package:nuestro_rincon/celestial_reveal.dart';
import 'package:nuestro_rincon/christmas_decor.dart';
import 'package:nuestro_rincon/christmas_season.dart';
import 'package:nuestro_rincon/home.dart';
import 'package:nuestro_rincon/house_day_cycle.dart';
import 'package:nuestro_rincon/pack_opening.dart';
import 'package:nuestro_rincon/patio_screen.dart';
import 'package:nuestro_rincon/patio_weather.dart';
import 'package:nuestro_rincon/progress_review_dialog.dart';
import 'package:nuestro_rincon/progress_sync.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_fonts.dart';

const screens = [(Size(320, 640), 2.0), (Size(390, 844), 1.0)];
final _shots = Platform.environment['UI_SHOTS'];

Future<GameStore> prepare(WidgetTester t, Size size) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({});
  final store = GameStore(await SharedPreferences.getInstance());
  addTearDown(store.dispose);
  return store;
}

Widget app(double scale, Widget home) => RepaintBoundary(
  key: const ValueKey('shot'),
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: true),
      child: child!,
    ),
    home: home,
  ),
);

Future<void> shot(WidgetTester t, String name) async {
  final folder = _shots;
  if (folder == null) return;
  await t.runAsync(() async {
    for (final image in find.byType(Image).evaluate()) {
      await precacheImage(
        (image.widget as Image).image,
        image,
      ).timeout(const Duration(seconds: 3), onTimeout: () {});
    }
  });
  await t.pump();
  final image = await t.runAsync(
    () => captureImage(t.element(find.byKey(const ValueKey('shot')))),
  );
  final png = await t.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );
  File('$folder/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
}

Future<void> doubleTap(WidgetTester t, Offset at) async {
  await t.tapAt(at);
  await t.pump(const Duration(milliseconds: 100));
  await t.tapAt(at);
  await t.pump(const Duration(milliseconds: 100));
}

void main() {
  setUpAll(() => loadAppFonts(alias: 'Roboto'));
  tearDown(() => christmasClock = DateTime.now);

  test('Each FontWeight draws a different thickness', () {
    double width(String family, FontWeight weight) => (TextPainter(
      text: TextSpan(
        text: 'Comprar y aplicar',
        style: TextStyle(fontFamily: family, fontSize: 40, fontWeight: weight),
      ),
      textDirection: TextDirection.ltr,
    )..layout()).width;
    for (final family in ['Nunito', 'Fredoka']) {
      expect(
        {
          for (final weight in [
            FontWeight.w400,
            FontWeight.w600,
            FontWeight.w700,
          ])
            width(family, weight),
        },
        hasLength(3),
        reason: family,
      );
    }
    expect(
      width('Nunito', FontWeight.w800),
      greaterThan(width('Nunito', FontWeight.w700)),
    );
  });

  for (final (size, scale) in screens) {
    final where = '${size.width.toInt()}x${size.height.toInt()} x$scale';
    final tag = size.width.toInt();

    testWidgets('The wardrobe asks before spending $where', (t) async {
      final store = await prepare(t, size);
      store.coins = 1000;
      await t.pumpWidget(
        app(
          scale,
          CatCareScreen(store: store, initialRoom: HouseRoom.wardrobe),
        ),
      );
      await t.pump();
      final tab = find.text('Ropa');
      if (find.byKey(const ValueKey('wardrobe-apply')).evaluate().isEmpty) {
        await t.ensureVisible(tab.first);
        await t.tap(tab.first);
        await t.pump();
      }
      expect(find.text('Aplicar'), findsOneWidget);
      final star = find.byKey(const ValueKey('wear-shirt_star'));
      final list = find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first;
      await t.scrollUntilVisible(star, 160, scrollable: list);
      await t.tap(star);
      await t.pump();
      await shot(t, 'ropero-comprar-$tag');
      expect(find.text('Comprar y aplicar (150 monedas)'), findsOneWidget);
      final apply = find.byKey(const ValueKey('wardrobe-apply'));
      expect(t.getSize(apply).height, greaterThanOrEqualTo(48));
      await t.tap(apply);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await shot(t, 'ropero-confirmar-$tag');
      expect(store.coins, 1000);
      await t.tap(find.text('Volver'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(store.coins, 1000);
      expect(store.catCare.outfit(CatKind.maru).body, isNull);
      // Without enough coins the reason is on screen, next to the button.
      store.coins = 10;
      await t.tap(apply);
      await t.pump();
      await shot(t, 'ropero-error-$tag');
      expect(find.byKey(const ValueKey('wardrobe-error')), findsWidgets);
      expect(
        find.textContaining('Te faltan 140 monedas').hitTestable(),
        findsWidgets,
      );
      store.coins = 1000;
      await t.tap(apply);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.byKey(const ValueKey('wardrobe-confirm-purchase')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(store.coins, 850);
      expect(store.catCare.outfit(CatKind.maru).body, 'shirt_star');
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('A sleeping cat can be woken from the kitchen $where', (
      t,
    ) async {
      final store = await prepare(t, size);
      await store.catCare.decorateBedroom(
        CatKind.maru,
        store.catCare.bedroom(CatKind.maru).copyWith(lamp: false),
      );
      await t.pumpWidget(
        app(
          scale,
          CatCareScreen(store: store, clock: () => DateTime(2026, 10, 7, 18)),
        ),
      );
      await t.pump();
      await shot(t, 'cocina-dormido-$tag');
      final wake = find.byKey(const ValueKey('wake-maru'));
      expect(t.getSize(wake).height, greaterThanOrEqualTo(48));
      await t.ensureVisible(wake);
      await t.tap(wake);
      await t.pump();
      expect(store.catCare.resting(CatKind.maru), isFalse);
      expect(wake, findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('The patio keeps its controls apart $where', (t) async {
      final store = await prepare(t, size);
      final weather = PatioWeather(store.prefs);
      await store.catCare.decorateBedroom(
        CatKind.lady,
        store.catCare.bedroom(CatKind.lady).copyWith(lamp: false),
      );
      await t.pumpWidget(
        app(
          scale,
          PatioScreen(
            store: store,
            weather: weather,
            clock: () => DateTime(2026, 10, 7, 18),
          ),
        ),
      );
      await t.pump();
      await shot(t, 'patio-$tag');
      // Opening the patio does not turn on anybody's light.
      expect(store.catCare.resting(CatKind.lady), isTrue);
      expect(find.byType(CatActor), findsOneWidget);
      expect(
        t.getSize(find.byKey(const ValueKey('patio-city'))).height,
        greaterThanOrEqualTo(48),
      );
      final menu = t.getRect(
        find.byKey(const ValueKey('patio-atmosphere-menu')),
      );
      final places = [
        for (final name in ['Fútbol', 'Jardín', 'Golf'])
          t.getRect(
            find.ancestor(
              of: find.text(name),
              matching: find.byWidgetPredicate((w) => w is FilledButton),
            ),
          ),
      ];
      for (final place in places) {
        expect(place.top, greaterThanOrEqualTo(menu.bottom - .1));
        expect(place.height, greaterThanOrEqualTo(48));
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      weather.dispose();
    });

    testWidgets('A foil celestial says so and leaves the cats aside $where', (
      t,
    ) async {
      await prepare(t, size);
      await t.pumpWidget(
        app(
          scale,
          CelestialRevealDialog(
            cardId: celestialCatalog.first.id,
            copies: 1,
            collectionId: anniversaryCollectionId,
            finish: CardFinish.gold,
          ),
        ),
      );
      await t.pump();
      await shot(t, 'celestial-$tag');
      expect(find.textContaining('FOIL DORADA'), findsOneWidget);
      expect(find.text('NUEVA'), findsOneWidget);
      final card = t.getRect(find.byKey(const ValueKey('celestial-revealed')));
      for (final cat in ['maru', 'lady']) {
        final actor = t.getRect(find.byKey(ValueKey('celestial-$cat')));
        expect(actor.overlaps(card), isFalse, reason: cat);
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('A drawn card keeps its name clear of the seal $where', (
      t,
    ) async {
      await prepare(t, size);
      final id = anniversaryCollectionCards.reduce(
        (a, b) => cardName(b).length > cardName(a).length ? b : a,
      );
      await t.pumpWidget(
        app(
          scale,
          CardRevealDialog(
            cardId: id,
            copies: 1,
            total: 6,
            opener: CatKind.lady,
            rarity: CardRarity.legendary,
          ),
        ),
      );
      await t.pump();
      await shot(t, 'carta-$tag');
      final seal = t.getRect(find.byType(CopySeal)).deflate(5);
      expect(t.getRect(find.text(cardName(id))).overlaps(seal), isFalse);
      expect(t.getRect(find.text('La abrió Lady')).overlaps(seal), isFalse);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('Drawing tools have names, room and a way back $where', (
      t,
    ) async {
      final semantics = t.ensureSemantics();
      await prepare(t, size);
      await t.pumpWidget(
        app(
          scale,
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<Object>(
                context: context,
                builder: (_) => const BlocDrawingDialog(),
              ),
              child: const Text('Dibujar'),
            ),
          ),
        ),
      );
      await t.tap(find.text('Dibujar'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await shot(t, 'dibujo-$tag');
      expect(
        t.getSize(find.byKey(const ValueKey('ink-Lila'))),
        const Size(48, 48),
      );
      expect(find.bySemanticsLabel('Color Lila'), findsOneWidget);
      final tools = scale > 1
          ? find.byType(ChoiceChip)
          : find.byType(SegmentedButton<String>);
      for (final tool in tools.evaluate()) {
        final box = t.getRect(find.byWidget(tool.widget));
        expect(box.height, greaterThanOrEqualTo(48));
        expect(box.right, lessThanOrEqualTo(size.width));
      }
      final canvas = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is BlocDrawingPainter,
      );
      expect(t.getSize(canvas).height, greaterThan(150));
      await t.tap(canvas);
      await t.pump();
      await t.tap(find.byTooltip('Cancelar dibujo'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('¿Descartar el dibujo?'), findsOneWidget);
      await t.tap(find.text('Seguir dibujando'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(BlocDrawingDialog), findsOneWidget);
      await t.tap(find.byTooltip('Cancelar dibujo'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.text('Descartar'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(BlocDrawingDialog), findsNothing);
      expect(t.takeException(), isNull);
      semantics.dispose();
    });

    testWidgets('The main button keeps the most advanced save $where', (
      t,
    ) async {
      await prepare(t, size);
      String save(int cards) => jsonEncode({
        'rincon.v1': jsonEncode({
          'cards': {for (var i = 6; i < 6 + cards; i++) '$i': 1},
        }),
      });
      final review = ProgressReview(
        localPayload: save(9),
        remotePayload: save(2),
        revision: 1,
      );
      expect(review.local.advancesBeyond(review.remote), isTrue);
      ProgressChoice? choice;
      await t.pumpWidget(
        app(
          scale,
          Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  choice = await showProgressReview(context, review),
              child: const Text('Revisar'),
            ),
          ),
        ),
      );
      await t.tap(find.text('Revisar'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      final main = find.ancestor(
        of: find.text('Conservar este avance'),
        matching: find.byWidgetPredicate((w) => w is FilledButton),
      );
      await t.ensureVisible(main);
      await t.pump();
      await shot(t, 'recuperar-$tag');
      await t.tap(main);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.text('Usar este guardado'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 400));
      expect(choice, ProgressChoice.keepLocal);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Petting fast or changing the view does not leave home', (
    t,
  ) async {
    await prepare(t, const Size(390, 844));
    var opened = 0;
    await t.pumpWidget(
      app(1, Scaffold(body: CatRoom(onOpenCare: () => opened++))),
    );
    await t.pump();
    await doubleTap(t, t.getCenter(find.byType(CatActor).first));
    await t.pump(const Duration(seconds: 1));
    await doubleTap(
      t,
      t.getCenter(find.byKey(const ValueKey('home-window-view'))),
    );
    await t.pump(const Duration(seconds: 1));
    await doubleTap(t, t.getCenter(find.text('La casita')));
    expect(opened, 0);
    await t.pump(const Duration(seconds: 1));
    await doubleTap(
      t,
      t.getRect(find.byType(CatRoom)).bottomCenter - const Offset(0, 14),
    );
    expect(opened, 1);
    await t.pumpWidget(const SizedBox());
  });

  test('House labels stay readable at every hour', () {
    for (var minute = 0; minute < 24 * 60; minute += 5) {
      final light = HouseLight.at(DateTime(2026, 10, 7, 0, minute));
      expect(
        wcagContrastRatio(light.text, light.wallTop),
        greaterThanOrEqualTo(4.5),
        reason: '${minute ~/ 60}:${minute % 60}',
      );
    }
  });

  test('White print is readable on packs, buttons and any card', () {
    for (final volume in [0, 1]) {
      for (final color in packColors(volume)) {
        expect(
          wcagContrastRatio(Colors.white, color),
          greaterThanOrEqualTo(4.5),
        );
      }
    }
    expect(
      wcagContrastRatio(Colors.white, AppColors.green),
      greaterThanOrEqualTo(4.5),
    );
    const brightest = CardPalette(
      primary: Colors.white,
      secondary: Colors.white,
      accent: Colors.white,
    );
    for (final color in cardPrintColors(brightest)) {
      expect(wcagContrastRatio(Colors.white, color), greaterThanOrEqualTo(3));
    }
  });

  testWidgets('The collection uses a wide window and counts what exists', (
    t,
  ) async {
    final store = await prepare(t, const Size(1280, 800));
    for (final id in anniversaryCollectionCards.take(8)) {
      store.cards[id] = 1;
    }
    await t.pumpWidget(app(1, RinconHome(store: store)));
    await t.pump();
    await t.tap(find.byType(NavigationDestination).at(2));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await shot(t, 'coleccion-1280');
    expect(
      find.text(
        '8 de ${cardNames.length - sampleCardCount} recuerdos descubiertos',
      ),
      findsOneWidget,
    );
    await t.tap(find.text('Filtrar cartas'));
    await t.pump();
    final chips = t
        .widgetList<ChoiceChip>(find.byType(ChoiceChip))
        .map((chip) => (chip.label as Text).data!)
        .skip(1)
        .toList();
    expect(
      [for (final chip in chips) chip.replaceAll(RegExp(r' \d+$'), '')],
      [
        'Común',
        'Poco común',
        'Rara',
        'Épica',
        'Legendaria',
        'Mítica',
        'Celestial',
      ],
    );
    final grid = find.byType(SliverGrid, skipOffstage: false);
    await t.scrollUntilVisible(
      find.byKey(
        ValueKey('cat-card-${anniversaryCollectionCards.first}'),
        skipOffstage: true,
      ),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      (t.widget<SliverGrid>(grid.first).gridDelegate
              as SliverGridDelegateWithFixedCrossAxisCount)
          .crossAxisCount,
      5,
    );
    await shot(t, 'coleccion-cartas-1280');
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('The festive look stays in December', (t) async {
    final store = await prepare(t, const Size(390, 844));
    final snow = find.byKey(const ValueKey('christmas-entrance-snow'));
    final gift = find.byKey(
      const ValueKey('christmas-welcome-gift'),
      skipOffstage: false,
    );
    for (final (month, festive) in [(12, true), (1, false), (11, false)]) {
      christmasClock = () => DateTime(2027, month, 10);
      await t.pumpWidget(RinconApp(store: store));
      await t.pump(const Duration(milliseconds: 200));
      expect(snow, festive ? findsOneWidget : findsNothing);
      expect(
        find.byType(ChristmasTreeWidget, skipOffstage: false),
        festive ? findsWidgets : findsNothing,
      );
      await t.drag(find.byType(Scrollable).first, const Offset(0, -260));
      await t.pump();
      expect(gift, festive ? findsOneWidget : findsNothing);
      await t.pumpWidget(const SizedBox());
    }
  });
}
