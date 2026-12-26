import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/bloc_drawing.dart';
import 'package:nuestro_rincon/bomber/bomber_controls.dart';
import 'package:nuestro_rincon/bomber/bomber_match.dart';
import 'package:nuestro_rincon/bomber/bomber_simulation.dart';
import 'package:nuestro_rincon/football_screen.dart';
import 'package:nuestro_rincon/home.dart';
import 'package:nuestro_rincon/leap_screen.dart';
import 'package:nuestro_rincon/menu_swipe.dart';
import 'package:nuestro_rincon/patio_weather.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_game.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_painter.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_screen.dart';
import 'package:nuestro_rincon/sweet_screen.dart';

import 'menu_test_profiles.dart';
import 'wave_two_shots.dart';

const _sizes = [
  ('chico', Size(320, 640), 2.0),
  ('normal', Size(390, 844), 1.0),
  ('tablet', Size(1024, 768), 1.0),
];

void main() {
  for (final (name, size, scale) in _sizes) {
    testWidgets('Screens fit: $name', (t) async {
      final store = await prepareMenu(t, size, scale);
      addTearDown(store.dispose);
      final screens = <String, Widget Function()>{
        'candy': () => SweetScreen(store: store),
        'invaders': () => SpaceInvadersScreen(store: store),
        'ascenso': () => LeapScreen(store: store),
        'futbol': () =>
            FootballScreen(store: store, weather: PatioWeather(store.prefs)),
        'dibujo': () => const BlocDrawingDialog(),
        'bomber': () => BomberGameScreen(
          store: store,
          sim: BomberSimulation.training(now: 0),
        ),
      };
      for (final MapEntry(:key, :value) in screens.entries) {
        await t.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: value(),
          ),
        );
        await t.pump(const Duration(milliseconds: 400));
        expect(t.takeException(), isNull, reason: '$key $name');
        await waveShot(t, 'w7-$key-$name');
        await t.pumpWidget(const SizedBox());
      }
    });
  }

  testWidgets('A tablet on its side gets a rail instead of a bottom bar', (
    t,
  ) async {
    final store = await prepareMenu(t, const Size(1024, 768), 1);
    addTearDown(store.dispose);
    await t.pumpWidget(RinconApp(store: store));
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    for (final tab in ['Sobres', 'Colección', 'Nuestro bloc', 'Inicio']) {
      await t.tap(
        find.descendant(
          of: find.byType(NavigationRail),
          matching: find.text(tab),
        ),
      );
      await t.pump(const Duration(milliseconds: 400));
      expect(t.takeException(), isNull, reason: tab);
      await waveShot(t, 'w7-rail-$tab');
    }
    await t.pumpWidget(const SizedBox());
  });

  test(
    'Every shot between two steps is seen, and empty views are harmless',
    () {
      expect(SpaceInvadersPainter.viewOf(Size.zero).width, greaterThan(0));
      final game = SpaceInvadersGame(leadCat: SpaceCat.maru, seed: 1);
      for (var i = 0; i < 200 && game.enemies.isEmpty; i++) {
        game.step(1 / 60);
      }
      for (var i = 0; i < 120; i++) {
        game.step(1 / 60);
      }
      final enemy = game.enemies.first..hp = 1;
      final before = game.score;
      game.bullets.add(
        SpaceBullet(
          x: enemy.x,
          y: enemy.y + enemy.height,
          vx: 0,
          vy: -4000,
          fromPlayer: true,
        ),
      );
      game.step(1 / 30);
      expect(game.score, greaterThan(before));
    },
  );

  testWidgets('Only the top bar changes the tab', (t) async {
    var steps = 0;
    await t.pumpWidget(
      MaterialApp(
        home: MenuSwipe(
          onStep: (_) => steps++,
          child: const ColoredBox(color: Colors.white),
        ),
      ),
    );
    await t.flingFrom(const Offset(300, 120), const Offset(-200, 0), 1200);
    expect(steps, 0);
    await t.flingFrom(const Offset(300, 30), const Offset(-200, 0), 1200);
    expect(steps, 1);
  });

  testWidgets('A diagonal thumb asks for both directions', (t) async {
    var sent = Offset.zero;
    await t.pumpWidget(
      MaterialApp(
        home: BomberJoystick(onChanged: (v) => sent = v, color: Colors.red),
      ),
    );
    final thumb = await t.startGesture(const Offset(300, 300));
    await thumb.moveBy(const Offset(30, -28));
    expect(sent, const Offset(1, -1));
    await thumb.moveBy(const Offset(0, 27));
    expect(sent, const Offset(1, 0));
    await thumb.up();
    expect(sent, Offset.zero);
  });

  test('In a corridor a diagonal walks at full speed', () {
    double walk(Offset direction) {
      final sim = BomberSimulation.training(now: 0);
      final from = sim.positions['maru']!;
      sim.move('maru', direction, .1);
      return (sim.positions['maru']! - from).distance;
    }

    // Maru starts in the bottom left corner: only up and right are open.
    expect(walk(const Offset(-1, -1)), closeTo(walk(const Offset(0, -1)), .01));
    expect(walk(const Offset(1, 1)), closeTo(walk(const Offset(1, 0)), .01));
  });

  testWidgets('Drawing starts under the finger and ignores a second one', (
    t,
  ) async {
    await t.pumpWidget(const MaterialApp(home: BlocDrawingDialog()));
    final board = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is BlocDrawingPainter,
    );
    List<BlocStroke> strokes() =>
        (t.widget<CustomPaint>(board).painter! as BlocDrawingPainter).strokes;
    expect(t.getSize(board).width, t.getSize(board).height);
    final at = t.getCenter(board);
    final finger = await t.startGesture(at);
    await finger.moveBy(const Offset(3, 0));
    await t.pump();
    expect(strokes().single.points, hasLength(2));
    final palm = await t.startGesture(at + const Offset(60, 60), pointer: 9);
    await palm.moveBy(const Offset(20, 0));
    await t.pump();
    expect(strokes(), hasLength(1));
    await palm.up();
    await finger.up();
    // Picking a color while erasing goes back to the pencil.
    await t.tap(find.text('Goma'));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('ink-Lila')));
    await t.pump();
    await t.tapAt(at);
    await t.pump();
    expect(strokes().last.erase, isFalse);
  });

  testWidgets('With a mouse, lists can be dragged', (t) async {
    final store = await prepareMenu(t, const Size(1280, 800), 1);
    addTearDown(store.dispose);
    await t.pumpWidget(RinconApp(store: store));
    await t.pump(const Duration(seconds: 1));
    final context = t.element(find.byType(NavigationRail));
    expect(
      ScrollConfiguration.of(context).dragDevices,
      contains(PointerDeviceKind.mouse),
    );
    await t.pumpWidget(const SizedBox());
  });
}
