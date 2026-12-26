import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nuestro_rincon/christmas_season.dart';
import 'package:nuestro_rincon/block_blaster_background.dart';
import 'package:nuestro_rincon/cat_bedroom.dart';
import 'package:nuestro_rincon/cat_care.dart';
import 'package:nuestro_rincon/cat_care_screen.dart';
import 'package:nuestro_rincon/cat_room.dart';
import 'package:nuestro_rincon/christmas_decor.dart';
import 'package:nuestro_rincon/home.dart';
import 'package:nuestro_rincon/house_day_cycle.dart';
import 'package:nuestro_rincon/leap.dart';
import 'package:nuestro_rincon/leap_screen.dart';
import 'package:nuestro_rincon/patio_art.dart';
import 'package:nuestro_rincon/sweet_screen.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:nuestro_rincon/wordle.dart';

Future<Uint8List> _renderPainter(CustomPainter painter, Size size) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  painter.paint(canvas, size);
  expect(canvas.getSaveCount(), 1);
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.round(), size.height.round());
  final bytes = await image.toByteData();
  final result = Uint8List.fromList(bytes!.buffer.asUint8List());
  image.dispose();
  picture.dispose();
  return result;
}

void main() {
  setUp(() => christmasClock = () => DateTime(2026, 12, 6));
  tearDown(() => christmasClock = DateTime.now);
  test(
    'Santa hat and beard are unlocked as welcome gifts on fresh and restored saves',
    () async {
      final hat = clothingById('santa_hat');
      final beard = clothingById('santa_beard');
      expect(hat, isNotNull);
      expect(beard, isNotNull);
      expect(hat!.slot, ClothingSlot.head);
      expect(beard!.slot, ClothingSlot.eyes);

      final fresh = CatCare();
      expect(fresh.ownsClothing(hat), isTrue);
      expect(fresh.ownsClothing(beard), isTrue);

      final restored = CatCare();
      restored.restore({
        'ownedClothes': ['collar_heart', 'beanie'],
      });
      expect(restored.ownsClothing(hat), isTrue);
      expect(restored.ownsClothing(beard), isTrue);
    },
  );

  test(
    'ChristmasTreePainter twinkles across phases without leaking canvas state',
    () async {
      final day = HouseLight.at(DateTime(2026, 12, 6, 12));
      final night = HouseLight.at(DateTime(2026, 12, 6, 23));
      final frameA = await _renderPainter(
        ChristmasTreePainter(phase: 0.05, light: day),
        const Size(120, 160),
      );
      final frameB = await _renderPainter(
        ChristmasTreePainter(phase: 0.31, light: day),
        const Size(120, 160),
      );
      final frameNight = await _renderPainter(
        ChristmasTreePainter(phase: 0.31, light: night),
        const Size(120, 160),
      );
      expect(listEquals(frameA, frameB), isFalse);
      expect(listEquals(frameB, frameNight), isFalse);
    },
  );

  testWidgets(
    'Welcome gift equips Santa hat & beard and renders cleanly at 320x640 x2.0 and 390x844',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      for (final (size, scale, reduced) in [
        (const Size(320, 640), 2.0, true),
        (const Size(390, 844), 1.0, false),
      ]) {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final store = GameStore(prefs);
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: TextScaler.linear(scale),
              disableAnimations: reduced,
            ),
            child: RinconApp(store: store),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byKey(const ValueKey('christmas-room-tree')), findsOneWidget);
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('christmas-welcome-gift')),
          160,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.byKey(const ValueKey('christmas-welcome-gift')), findsOneWidget);

        final equipBtn = find.byKey(const ValueKey('christmas-equip-santa-gift'));
        final dismissBtn = find.byKey(
          const ValueKey('christmas-dismiss-santa-gift'),
        );
        await tester.scrollUntilVisible(
          equipBtn,
          160,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump();
        expect(tester.getSize(equipBtn).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(dismissBtn).height, greaterThanOrEqualTo(48));

        await tester.tap(equipBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        for (final cat in CatKind.values) {
          expect(store.catCare.outfit(cat).head, 'santa_hat');
          expect(store.catCare.outfit(cat).eyes, 'santa_beard');
        }
        expect(tester.takeException(), isNull);

        await tester.scrollUntilVisible(
          dismissBtn,
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump();
        await tester.tap(dismissBtn);
        await tester.pump();
        expect(
          find.byKey(const ValueKey('christmas-welcome-gift')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        store.dispose();
      }
    },
  );

  testWidgets(
    'Cat houses and mini-games include Christmas tree and festive decorations',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final store = GameStore(await SharedPreferences.getInstance());

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: CatRoom(ownedCards: const [])),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('christmas-room-tree')), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(MaterialApp(home: CatCareScreen(store: store)));
      await tester.pump();
      expect(find.byKey(const ValueKey('care-christmas-tree')), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CatBedroomScene(store: store, cat: CatKind.maru),
            ),
          ),
        ),
      );
      await tester.pump();
      // The tree no longer covers the plant: it is one of the corner choices.
      expect(
        find.byKey(const ValueKey('bedroom-christmas-tree')),
        findsNothing,
      );
      await store.catCare.decorateBedroom(
        CatKind.maru,
        store.catCare.bedroom(CatKind.maru).copyWith(decoration: 'tree'),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CatBedroomScene(store: store, cat: CatKind.maru),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey('bedroom-christmas-tree')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: BlockBlasterBackground(child: SizedBox())),
        ),
      );
      await tester.pump();
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is ChristmasGarlandPainter,
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.runAsync(() async {
        await tester.pumpWidget(MaterialApp(home: WordleScreen(store: store)));
        final timeout = Stopwatch()..start();
        while (find.byType(CircularProgressIndicator).evaluate().isNotEmpty &&
            timeout.elapsed < const Duration(seconds: 10)) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump();
        }
      });
      await tester.pump();
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is ChristmasGarlandPainter,
        ),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(MaterialApp(home: SweetScreen(store: store)));
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      store.dispose();
    },
  );

  test(
    'PatioBackdrop snowman & tree and LeapWorldPainter winter snow animate without canvas leaks',
    () async {
      final night = HouseLight.at(DateTime(2026, 12, 6, 22));
      final patioA = await _renderPainter(
        PatioBackdrop(light: night, phase: 0.1, cloudPhase: 0.1),
        const Size(400, 580),
      );
      final patioB = await _renderPainter(
        PatioBackdrop(light: night, phase: 0.45, cloudPhase: 0.25),
        const Size(400, 580),
      );
      expect(listEquals(patioA, patioB), isFalse);

      final gameA = LeapGame()..clock = 0.2;
      final gameB = LeapGame()
        ..clock = 1.4
        ..camera = 1500
        ..y = 1650;
      final leapA = await _renderPainter(
        LeapWorldPainter(gameA, CatKind.maru),
        const Size(360, 640),
      );
      final leapB = await _renderPainter(
        LeapWorldPainter(gameB, CatKind.lady),
        const Size(360, 640),
      );
      expect(listEquals(leapA, leapB), isFalse);
    },
  );

  testWidgets(
    'BlockScreen fits on a single mobile viewport without vertical scroll',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({});
      final store = GameStore(await SharedPreferences.getInstance());
      for (final size in [const Size(390, 844), const Size(320, 640)]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(MaterialApp(home: BlockScreen(store: store)));
        await tester.pump();

        expect(find.text('¡Zarpazo listo!'), findsNothing);
        expect(find.byKey(const ValueKey('block-board-area')).hitTestable(), findsOneWidget);
        expect(find.text('NUEVA PARTIDA').hitTestable(), findsOneWidget);
        await tester.drag(find.byType(ListView).first, const Offset(0, -180));
        await tester.pump();
        final scroll = tester.widget<ListView>(find.byType(ListView).first);
        expect(scroll.physics, isA<NeverScrollableScrollPhysics>());
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox());
      store.dispose();
    },
  );

  test(
    'LeapGame cycles five distinct coin pickup animations in LeapWorldPainter',
    () async {
      final game = LeapGame();
      game.pickups.clear();
      for (var i = 0; i < 5; i++) {
        game.pickups.add(
          LeapPickup(game.x, game.y + 20, LeapPickupKind.coin, value: i == 4 ? 10 : 1),
        );
        game.step(0.016, 0, 640);
      }
      expect(game.coinBursts.length, 5);
      expect(game.coinBursts.map((b) => b.variant).toSet(), {0, 1, 2, 3, 4});

      final frames = <Uint8List>[];
      for (var v = 0; v < 5; v++) {
        final preview = LeapGame()..clock = 0.30;
        preview.pickups.clear();
        preview.coinBursts.add(
          LeapCoinBurst(x: 180, y: 300, at: 0.05, value: 5, variant: v),
        );
        frames.add(
          await _renderPainter(
            LeapWorldPainter(preview, CatKind.maru),
            const Size(360, 640),
          ),
        );
      }
      for (var i = 1; i < frames.length; i++) {
        expect(listEquals(frames[0], frames[i]), isFalse);
      }
    },
  );
}
