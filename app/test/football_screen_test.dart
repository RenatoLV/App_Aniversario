import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/football_game.dart';
import 'package:nuestro_rincon/football_screen.dart';
import 'package:nuestro_rincon/patio_weather.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// `--dart-define=FOOTBALL_CAPTURE=<folder>` writes PNGs for visual review.
const captureTo = String.fromEnvironment('FOOTBALL_CAPTURE');

Future<void> capture(WidgetTester tester, String name) async {
  if (captureTo.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('shot')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$captureTo/$name.png').writeAsBytes(png!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    if (captureTo.isEmpty) return;
    final fonts =
        '${Platform.environment['FLUTTER_ROOT'] ?? 'C:/src/flutter'}'
        '/bin/cache/artifacts/material_fonts';
    for (final (family, file) in [
      ('Roboto', 'Roboto-Regular.ttf'),
      ('MaterialIcons', 'MaterialIcons-Regular.otf'),
    ]) {
      final bytes = File('$fonts/$file').readAsBytesSync();
      final loader = FontLoader(family)
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
    }
  });

  for (final (size, scale) in [
    (const Size(320, 640), 2.0),
    (const Size(390, 844), 1.0),
  ]) {
    testWidgets('Curved goal, repeated corner and read shot at $size x$scale', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = GameStore(prefs);
      final weather = PatioWeather(prefs);
      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('shot'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(fontFamily: 'Roboto'),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: FootballScreen(store: store, weather: weather),
          ),
        ),
      );
      await tester.pump();
      final finder = find.byKey(const ValueKey('goal-field'));
      final field = tester.getRect(finder);
      final tag = '${size.width.toInt()}';
      expect(field.width, greaterThan(200)); // Playable even at 200 % text.
      final game =
          (tester
                      .widget<CustomPaint>(
                        find.byWidgetPredicate(
                          (w) =>
                              w is CustomPaint && w.painter is FootballPainter,
                        ),
                      )
                      .painter
                  as FootballPainter)
              .game;
      Offset at(Offset p) =>
          field.topLeft +
          Offset(p.dx / 400 * field.width, p.dy / 580 * field.height);

      Future<void> frames(int n) async {
        for (var i = 0; i < n; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
      }

      Future<void> swipe({double bulge = 0, String? shot}) async {
        const end = Offset(124, 250);
        final gesture = await tester.startGesture(at(FootballGame.origin));
        for (var i = 1; i <= 8; i++) {
          await tester.pump(const Duration(milliseconds: 15));
          final p = Offset.lerp(FootballGame.origin, end, i / 8)!;
          await gesture.moveTo(
            at(p + Offset(bulge * math.sin(math.pi * i / 8), 0)),
          );
        }
        await tester.pump();
        if (shot != null) await capture(tester, '$tag-$shot-aim');
        await gesture.up();
        await frames(9);
        if (shot != null) await capture(tester, '$tag-$shot-flight');
        for (var i = 0; i < 300 && game.result == null; i++) {
          await frames(1);
        }
        await tester.pump();
        if (shot != null) await capture(tester, '$tag-$shot-result');
      }

      await capture(tester, '$tag-start');
      final before = store.coins;
      await swipe(bulge: -45, shot: 'curve');
      expect(find.text('¡Golazo con curva! +25 monedas'), findsOneWidget);
      expect(store.coins, before + 25);
      await frames(90);
      expect(game.ready, isTrue);

      // The same corner again pays half and says why.
      await swipe();
      expect(
        find.text('¡Gol! +12 · Cambia de esquina y gana más'),
        findsOneWidget,
      );
      expect(store.coins, before + 37);

      var read = false;
      for (var n = 0; n < 60 && !read; n++) {
        await frames(90);
        await swipe(shot: 'read');
        read = game.anticipated && game.result == FootballResult.save;
      }
      expect(read, isTrue);
      expect(find.textContaining('te leyó!'), findsOneWidget);
      expect(tester.getRect(finder), field); // Messages never move the pitch.
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await store.save();
      weather.dispose();
      store.dispose();
    });
  }
}
