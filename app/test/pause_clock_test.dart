import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_screen.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('A paused game rests and resumes without a time jump', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = GameStore(await SharedPreferences.getInstance());
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(800, 600),
            disableAnimations: true,
          ),
          child: SpaceInvadersScreen(store: store),
        ),
      ),
    );
    await tester.pump();
    await tester.ensureVisible(find.text('¡Despegar!'));
    await tester.tap(find.text('¡Despegar!'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.tap(find.byTooltip('Pausar'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });
}
