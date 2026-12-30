import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/cat_bedroom.dart';
import 'package:nuestro_rincon/cat_character.dart';
import 'package:nuestro_rincon/cat_mover.dart';
import 'package:nuestro_rincon/cat_room.dart';
import 'package:nuestro_rincon/patio_screen.dart';
import 'menu_test_profiles.dart';
import 'wave_two_shots.dart';

Finder _cat(CatKind kind) =>
    find.byWidgetPredicate((w) => w is CatActor && w.cat == kind);

Future<void> _open(WidgetTester t, {bool reduced = false}) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(390, 844),
          disableAnimations: reduced,
        ),
        child: const Scaffold(
          body: Padding(padding: EdgeInsets.all(12), child: CatRoom()),
        ),
      ),
    ),
  );
  await t.pump(const Duration(milliseconds: 100));
}

Future<TestGesture> _lift(WidgetTester t, Offset by) async {
  final finger = await t.startGesture(t.getCenter(_cat(CatKind.maru)));
  await t.pump(const Duration(milliseconds: 600));
  await finger.moveBy(by);
  await t.pump(const Duration(milliseconds: 200));
  return finger;
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 150; i++) {
    await t.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  group('CatFall', () {
    /// Seconds until it is still, checking that it never leaves its room.
    double land(CatFall fall, {double fps = 60}) {
      var time = 0.0;
      while (!fall.still && time < 6) {
        fall.advance(1 / fps, left: 100, right: 100, up: 200);
        expect(fall.at.dy, inInclusiveRange(-200, 0));
        expect(fall.at.dx, inInclusiveRange(-100, 100));
        time += 1 / fps;
      }
      return time;
    }

    test('cae acelerando, rebota y queda quieto', () {
      final fall = CatFall()..at = const Offset(0, -150);
      final steps = <double>[];
      for (var i = 0; i < 10; i++) {
        final before = fall.at.dy;
        fall.advance(1 / 60, left: 100, right: 100, up: 200);
        steps.add(fall.at.dy - before);
      }
      expect(steps.last, greaterThan(steps.first * 3));
      expect(land(fall), inInclusiveRange(.2, 2));
      expect(fall.at, Offset.zero);
    });

    test('conserva el impulso del dedo y no sale de la pieza', () {
      final soft = CatFall()
        ..at = const Offset(0, -100)
        ..release(const Offset(200, 0));
      land(soft);
      expect(soft.at.dx, greaterThan(30));
      final hard = CatFall()
        ..at = const Offset(0, -100)
        ..release(const Offset(9000, -9000));
      expect(land(hard), lessThan(3));
    });

    test('cae igual a 60 y a 120 Hz', () {
      CatFall drop() => CatFall()
        ..at = const Offset(0, -150)
        ..release(const Offset(150, -200));
      final slow = drop(), fast = drop();
      final a = land(slow), b = land(fast, fps: 120);
      expect(a, closeTo(b, .05));
      expect(slow.at.dx, closeTo(fast.at.dx, 2));
    });
  });

  testWidgets('Un gato soltado en el aire cae al piso', (t) async {
    await _open(t);
    final floor = t.getCenter(_cat(CatKind.maru)).dy;
    final finger = await _lift(t, const Offset(60, -120));
    final held = t.getCenter(_cat(CatKind.maru)).dy;
    expect(held, lessThan(floor - 90));
    await finger.up();
    await t.pump(const Duration(milliseconds: 16));
    await t.pump(const Duration(milliseconds: 120));
    final falling = t.getCenter(_cat(CatKind.maru)).dy;
    expect(falling, greaterThan(held));
    expect(falling, lessThan(floor - 10), reason: 'cae, no se teletransporta');
    for (var i = 0; i < 120; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(t.getCenter(_cat(CatKind.maru)).dy, closeTo(floor, 4));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Sin animaciones queda en el piso al tiro', (t) async {
    await _open(t, reduced: true);
    final floor = t.getCenter(_cat(CatKind.maru)).dy;
    final finger = await _lift(t, const Offset(60, -120));
    await finger.up();
    await t.pump();
    expect(t.getCenter(_cat(CatKind.maru)).dy, closeTo(floor, 1));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('En la sala se puede volver a tomar donde cayó', (t) async {
    await _open(t);
    final start = t.getCenter(_cat(CatKind.maru));
    await (await _lift(t, const Offset(110, -120))).up();
    await _settle(t);
    final landed = t.getCenter(_cat(CatKind.maru));
    expect(landed.dx, greaterThan(start.dx + 60));
    final again = await _lift(t, const Offset(0, -90));
    expect(t.getCenter(_cat(CatKind.maru)).dy, lessThan(landed.dy - 60));
    // Android can take the finger away in the middle of a drag.
    await again.cancel();
    await _settle(t);
    expect(t.getCenter(_cat(CatKind.maru)).dy, closeTo(landed.dy, 4));
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  for (final (size, scale) in menuProfiles) {
    for (final place in ['sala', 'patio', 'dormitorio']) {
      testWidgets('Cae en $place a $size x$scale', (t) async {
        final store = await prepareMenu(t, size, scale);
        final body = switch (place) {
          'sala' => const Scaffold(
            body: SingleChildScrollView(child: CatRoom()),
          ),
          'patio' => PatioScreen(store: store),
          _ => Scaffold(
            body: SingleChildScrollView(
              child: CatBedroomScene(store: store, cat: CatKind.maru),
            ),
          ),
        };
        await t.pumpWidget(
          MaterialApp(debugShowCheckedModeBanner: false, home: body),
        );
        await t.pump(const Duration(seconds: 2));
        final cat = _cat(CatKind.maru);
        await t.ensureVisible(cat);
        await t.pump(const Duration(seconds: 1));
        // Measured inside the scene: the list around it can still scroll.
        final scene = find
            .ancestor(of: find.byType(CatMover), matching: find.byType(Stack))
            .first;
        double y() => t.getCenter(cat).dy - t.getTopLeft(scene).dy;
        final floor = y();
        final finger = await _lift(t, const Offset(30, -70));
        expect(y(), lessThan(floor - 50));
        await waveShot(t, 'gato-$place-${size.width.toInt()}-aire');
        await finger.up();
        await _settle(t);
        expect(y(), closeTo(floor, 6));
        await waveShot(t, 'gato-$place-${size.width.toInt()}-piso');
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      });
    }
  }
}
