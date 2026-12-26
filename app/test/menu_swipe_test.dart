import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/menu_swipe.dart';

void main() {
  testWidgets('Horizontal header gestures change menus, body drags do not', (
    tester,
  ) async {
    final steps = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: MenuSwipe(
          onStep: steps.add,
          child: const Scaffold(body: SizedBox.expand()),
        ),
      ),
    );
    await tester.flingFrom(const Offset(230, 60), const Offset(-120, 5), 500);
    await tester.flingFrom(const Offset(90, 60), const Offset(120, 5), 500);
    expect(steps, [1, -1]);
    await tester.flingFrom(const Offset(230, 300), const Offset(-120, 5), 500);
    await tester.flingFrom(const Offset(230, 60), const Offset(-30, 5), 500);
    expect(steps, [1, -1]);
  });
  testWidgets('Scrolling fast from the header never changes the menu', (
    tester,
  ) async {
    final steps = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: MenuSwipe(
          onStep: steps.add,
          child: const Scaffold(body: SizedBox.expand()),
        ),
      ),
    );
    await tester.flingFrom(const Offset(200, 140), const Offset(0, 240), 1800);
    await tester.flingFrom(const Offset(200, 160), const Offset(0, -150), 1800);
    await tester.flingFrom(
      const Offset(200, 140),
      const Offset(200, 200),
      1800,
    );
    expect(steps, isEmpty);
  });
}
