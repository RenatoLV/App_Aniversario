import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/audio_settings_panel.dart';
import 'package:nuestro_rincon/leap_screen.dart';
import 'menu_test_profiles.dart';

Future<LeapWorldPainter> _climb(WidgetTester t, Size size) async {
  final store = await prepareMenu(t, size, 1);
  await t.pumpWidget(MaterialApp(home: LeapScreen(store: store)));
  final go = find.text('¡A saltar!');
  await t.ensureVisible(go);
  await t.pump();
  await t.tap(go);
  await t.pump();
  await t.pump(const Duration(milliseconds: 16));
  return _world(t);
}

LeapWorldPainter _world(WidgetTester t) => t
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((w) => w.painter)
    .whereType<LeapWorldPainter>()
    .single;

void main() {
  group('Ascenso', () {
    for (final size in const [
      Size(1280, 620),
      Size(844, 390),
      Size(390, 844),
    ]) {
      testWidgets('the cat and the world share one scale at $size', (t) async {
        final painter = await _climb(t, size);
        final world = t.getRect(
          find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is LeapWorldPainter,
          ),
        );
        final scale = world.width / 360;
        painter.game.x = 90;
        await t.pump(const Duration(milliseconds: 1));
        final cat = t.getRect(find.byKey(const ValueKey('leap-cat')).first);
        expect(cat.width, moreOrLessEquals(60 * scale, epsilon: .5));
        expect(
          cat.center.dx,
          moreOrLessEquals(world.left + painter.game.x * scale, epsilon: 3),
        );
        await t.pumpWidget(const SizedBox());
      });
    }

    testWidgets('closing the sound panel goes back to the climb', (t) async {
      final game = (await _climb(t, const Size(390, 844))).game;
      await t.tap(find.byType(AudioSettingsButton).first);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      final clock = game.clock;
      await t.pump(const Duration(milliseconds: 200));
      expect(game.clock, clock);
      Navigator.of(t.element(find.byType(AudioSettingsPanel))).pop();
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 50));
      expect(game.clock, greaterThan(clock));
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('the tilt sensor sleeps while paused', (t) async {
      final calls = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('anivermaru/tilt'),
        (call) async {
          calls.add(call.method);
          return null;
        },
      );
      await _climb(t, const Size(390, 844));
      await t.tap(find.textContaining('Inclinación'));
      await t.pump();
      await t.pump();
      expect(calls, ['listen']);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pump();
      await t.pump();
      expect(calls, ['listen', 'cancel']);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pump();
      await t.pump();
      expect(calls, ['listen', 'cancel', 'listen']);
      await t.pumpWidget(const SizedBox());
    });
  });
}
