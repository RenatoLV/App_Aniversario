import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/lucky_palace/art/lucky_cabinet_art.dart';
import 'package:nuestro_rincon/lucky_palace/data/local_lucky_repository.dart';
import 'package:nuestro_rincon/lucky_palace/data/lucky_daily_wheel.dart';
import 'package:nuestro_rincon/lucky_palace/data/lucky_database.dart';
import 'package:nuestro_rincon/lucky_palace/data/lucky_prize_repository.dart';
import 'package:nuestro_rincon/lucky_palace/lucky_console_controls.dart';
import 'package:nuestro_rincon/lucky_palace/lucky_palace_screen.dart';
import 'package:nuestro_rincon/lucky_palace/lucky_prize_screen.dart';
import 'package:nuestro_rincon/cat_character.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'lucky_prizes_test.dart' show playTickets, ready;
import 'lucky_repository_test.dart' show FixedStops;

const _capture = String.fromEnvironment('LUCKY_CAPTURE');
const _boundary = ValueKey('casino-show');

Future<void> shot(WidgetTester t, String name) async {
  if (_capture.isEmpty) return;
  await t.runAsync(() async {
    final image = await t
        .renderObject<RenderRepaintBoundary>(find.byKey(_boundary))
        .toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(_capture).createSync(recursive: true);
    File('$_capture/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Widget app(Widget home, {double scale = 1, bool reduced = false}) =>
    RepaintBoundary(
      key: _boundary,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Nunito'),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: reduced,
          ),
          child: child!,
        ),
        home: home,
      ),
    );

void phone(WidgetTester t, Size size) {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

String hud(WidgetTester t, String key) =>
    t.widget<LuckyResourceValue>(find.byKey(ValueKey(key))).value;

LuckyCabinetPainter reels(WidgetTester t) => t
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((w) => w.painter)
    .whereType<LuckyCabinetPainter>()
    .firstWhere((p) => p.foreground);

void main() {
  setUpAll(() async {
    for (final family in ['Fredoka', 'Nunito']) {
      await (FontLoader(
        family,
      )..addFont(rootBundle.load('assets/fonts/$family.ttf'))).load();
    }
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the balance and free spins never spoil a spinning result', (
    t,
  ) async {
    phone(t, const Size(390, 844));
    final db = (await t.runAsync(
      () => databaseFactoryMemory.openDatabase('show-spoiler'),
    ))!;
    final repo = LocalLuckyRoundRepository(
      LuckyDatabase(db),
      random: FixedStops([14, 6, 3, 9, 10]),
    );
    await t.pumpWidget(app(LuckyPalaceScreen(localRepository: repo)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('lucky-spin')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 16)); // First clock tick.
    await t.pump(const Duration(milliseconds: 1500));
    expect(hud(t, 'lucky-wallet'), '475'); // Only the price is visible.
    expect(hud(t, 'lucky-free-count'), '0');
    expect(reels(t).frame.referenceCost, 25);
    await shot(t, 'spin');
    await t.pump(const Duration(milliseconds: 1500));
    expect(reels(t).frame.tensionColumn, isNotNull);
    expect(hud(t, 'lucky-free-count'), '0');
    await shot(t, 'suspense');
    await t.pumpAndSettle();
    expect(hud(t, 'lucky-wallet'), '495');
    expect(hud(t, 'lucky-free-count'), '12');
    await t.pumpWidget(const SizedBox());
    await t.runAsync(db.close);
  });

  testWidgets('big prize celebration', (t) async {
    phone(t, const Size(390, 844));
    final db = (await t.runAsync(
      () => databaseFactoryMemory.openDatabase('show-big'),
    ))!;
    final repo = LocalLuckyRoundRepository(
      LuckyDatabase(db),
      random: FixedStops([6, 11, 8, 5, 13]),
    );
    await t.pumpWidget(app(LuckyPalaceScreen(localRepository: repo)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('lucky-spin')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 16)); // First clock tick.
    await t.pump(const Duration(milliseconds: 3800));
    await shot(t, 'big-1');
    await t.pump(const Duration(milliseconds: 1000));
    await shot(t, 'big-2');
    expect(reels(t).frame.legendaryWin, true);
    await t.pump(const Duration(milliseconds: 1500));
    await shot(t, 'big-3');
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.runAsync(db.close);
  });

  for (final reduced in [false, true]) {
    testWidgets('automatic run plays ten confirmed rounds, reduced $reduced', (
      t,
    ) async {
      phone(t, const Size(390, 844));
      final db = (await t.runAsync(
        () => databaseFactoryMemory.openDatabase('show-auto-$reduced'),
      ))!;
      final repo = LocalLuckyRoundRepository(
        LuckyDatabase(db),
        random: FixedStops([0, 1, 1, 1, 3]),
      );
      await t.pumpWidget(
        app(LuckyPalaceScreen(localRepository: repo), reduced: reduced),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('lucky-auto')));
      for (var i = 0; i < 130; i++) {
        await t.pump(const Duration(milliseconds: 600));
      }
      await t.pumpAndSettle();
      expect((await t.runAsync(repo.history))!.length, 10);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.runAsync(db.close);
    });
  }

  testWidgets('automatic run stops on free spins and when leaving the app', (
    t,
  ) async {
    phone(t, const Size(390, 844));
    final db = (await t.runAsync(
      () => databaseFactoryMemory.openDatabase('show-auto-stop'),
    ))!;
    final repo = LocalLuckyRoundRepository(
      LuckyDatabase(db),
      random: FixedStops([14, 6, 3, 9, 10, 0, 1, 1, 1, 3]),
    );
    await t.pumpWidget(app(LuckyPalaceScreen(localRepository: repo)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('lucky-auto')));
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 600));
    }
    expect((await t.runAsync(repo.history))!.length, 1);
    await t.tap(find.byKey(const ValueKey('lucky-auto')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump(const Duration(seconds: 5));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 600));
    }
    expect((await t.runAsync(repo.history))!.length, 2);
    await t.pumpWidget(const SizedBox());
    await t.runAsync(db.close);
  });

  for (final (size, scale) in [
    (const Size(320, 640), 2.0),
    (const Size(390, 844), 1.0),
  ]) {
    testWidgets('wheel, stats and prize ceremony fit $size x$scale', (t) async {
      phone(t, size);
      final tag = '${size.width.toInt()}';
      final db = (await t.runAsync(
        () => databaseFactoryMemory.openDatabase('show-shop-$tag'),
      ))!;
      final storage = LuckyDatabase(db);
      await t.runAsync(() => playTickets(storage, 10));
      final before = (await t.runAsync(
        () => LuckyPrizeRepository(storage, 'guest').progress(),
      ))!.balance;
      final store = GameStore(await SharedPreferences.getInstance());
      await t.pumpWidget(
        app(
          LuckyPrizeScreen(
            storage: storage,
            store: store,
            wheel: LuckyDailyWheel(storage, random: FixedStops([5])),
          ),
          scale: scale,
        ),
      );
      await ready(t);
      final spin = find.byKey(const ValueKey('lucky-wheel-spin'));
      await Scrollable.ensureVisible(t.element(spin), alignment: .9);
      await t.pump();
      expect(t.getSize(spin).height, greaterThanOrEqualTo(48));
      await shot(t, 'shop-$tag');
      await t.tap(spin);
      await ready(t);
      expect(find.text('Girando…'), findsOneWidget);
      expect(find.text('$before fichas'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 1000));
      await t.pump(const Duration(milliseconds: 3000));
      await ready(t);
      await shot(t, 'wheel-$tag');
      expect(find.text('¡Ganaste 250 fichas!'), findsOneWidget);
      expect(find.text('${before + 250} fichas'), findsOneWidget);
      expect(spin, findsNothing);
      await t.pump(const Duration(seconds: 2));
      expect(t.takeException(), isNull);

      final stats = find.text('Tus jugadas');
      await Scrollable.ensureVisible(t.element(stats), alignment: .2);
      await t.pump();
      await t.tap(stats);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Boletos raspados'), findsOneWidget);
      await shot(t, 'stats-$tag');
      expect(t.takeException(), isNull);

      final charm = find.byKey(const ValueKey('prize-charm'));
      await Scrollable.ensureVisible(t.element(charm), alignment: .5);
      await t.pump();
      await t.tap(charm);
      await ready(t);
      await ready(t);
      expect(find.byKey(const ValueKey('lucky-prize-reveal')), findsOneWidget);
      await shot(t, 'reveal-$tag');
      expect(t.takeException(), isNull);
      await t.ensureVisible(find.text('Vestir ahora'));
      await t.tap(find.text('Vestir ahora'));
      await ready(t);
      for (final cat in CatKind.values) {
        final outfit = store.catCare.outfit(cat);
        expect(outfit.neck, isNotNull);
      }
      await t.pumpWidget(const SizedBox());
      store.dispose();
      await t.runAsync(db.close);
    });
  }

  testWidgets('cabinet controls fit 320 x 640 at 200 percent', (t) async {
    phone(t, const Size(320, 640));
    final db = (await t.runAsync(
      () => databaseFactoryMemory.openDatabase('show-compact'),
    ))!;
    final storage = LuckyDatabase(db);
    final store = GameStore(await SharedPreferences.getInstance());
    await t.pumpWidget(
      app(
        LuckyPalaceScreen(
          localRepository: LocalLuckyRoundRepository(storage),
          store: store,
        ),
        scale: 2,
      ),
    );
    await ready(t);
    for (final key in ['lucky-auto', 'lucky-prizes', 'lucky-details']) {
      final size = t.getSize(find.byKey(ValueKey(key)));
      expect(size.height, greaterThanOrEqualTo(48), reason: key);
      expect(size.width, greaterThanOrEqualTo(48), reason: key);
    }
    await shot(t, 'cabinet-320');
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    store.dispose();
    await t.runAsync(db.close);
  });
}
