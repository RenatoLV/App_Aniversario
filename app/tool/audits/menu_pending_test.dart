import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/cat_care_screen.dart';
import 'package:nuestro_rincon/home.dart';
import '../../test/menu_test_profiles.dart';
import '../../test/wordle_test.dart' show openWordlady;

/// Comprobaciones exploratorias pendientes de diseño para seguimiento manual.
void main() {
  for (final (size, scale) in menuProfiles) {
    testWidgets(
      'Vista diaria ofrece Block Blaster al entrar en $size x$scale',
      (t) async {
        final store = await prepareMenu(t, size, scale);
        await t.pumpWidget(RinconApp(store: store));
        await t.pump();
        expect(find.text('Jugar Block Blaster').hitTestable(), findsOneWidget);
        await t.pumpWidget(const SizedBox());
        store.dispose();
      },
    );
    testWidgets('Casita muestra la nevera al entrar en $size x$scale', (
      t,
    ) async {
      final store = await prepareMenu(t, size, scale);
      await t.pumpWidget(MaterialApp(home: CatCareScreen(store: store)));
      await t.pump();
      expect(
        find.byKey(const ValueKey('care-fridge')).hitTestable(),
        findsOneWidget,
      );
      await t.pumpWidget(const SizedBox());
      store.dispose();
    });
    testWidgets('Wordlady ofrece teclas de 48 × 48 en $size x$scale', (
      t,
    ) async {
      final store = await prepareMenu(t, size, scale);
      await openWordlady(t, store);
      final key = find
          .ancestor(of: find.text('Q'), matching: find.byType(InkWell))
          .first;
      await t.scrollUntilVisible(
        find.text('Q'),
        180,
        scrollable: find.byType(Scrollable).last,
      );
      expect(t.getSize(key).shortestSide, greaterThanOrEqualTo(48));
      await t.pumpWidget(const SizedBox());
      store.dispose();
    });
  }
}
