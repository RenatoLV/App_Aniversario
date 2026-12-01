import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:nuestro_rincon/marus_zombies/mz_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/home.dart';
import 'package:nuestro_rincon/marus_zombies/mz_game_screen.dart';
import 'package:nuestro_rincon/marus_zombies/mz_levels.dart';
import 'package:nuestro_rincon/marus_zombies/mz_progress.dart';
import 'package:nuestro_rincon/marus_zombies/mz_simulation.dart';
import '../../test/menu_test_profiles.dart';

void main() {
  for (final (size, scale) in [
    ...menuProfiles,
    (const Size(320, 640), 1.0),
    (const Size(320, 640), 1.3),
    (const Size(320, 640), 1.5),
    (const Size(360, 800), 1.0),
    (const Size(360, 800), 2.0),
    (const Size(360, 800), 1.3),
    (const Size(360, 800), 1.5),
    (const Size(800, 1280), 1.5),
  ]) {
    testWidgets('Inicio permite recorrer las tarjetas en $size x$scale', (
      t,
    ) async {
      final store = await prepareMenu(t, size, scale);
      await t.pumpWidget(RinconApp(store: store));
      for (final label in [
        'RETO DE PALABRAS',
        'DULCE DESAFÍO',
        'AVENTURA VERTICAL',
        'DUELO DE PATITAS',
        'EL CASINO DE MARU Y LADY',
        'LOS RASPES DE MARU Y LADY',
        'GOLF ARCADE Y CAOS GATUNO',
      ]) {
        final heading = find.text(label);
        await t.scrollUntilVisible(
          heading,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await Scrollable.ensureVisible(t.element(heading), alignment: .5);
        await t.pump();
        expect(heading.hitTestable(), findsOneWidget);
        final card = find
            .ancestor(of: heading, matching: find.byType(InkWell))
            .first;
        final icon = find
            .descendant(of: card, matching: find.byType(Icon))
            .at(1);
        final paragraph = t.renderObject<RenderParagraph>(heading);
        final lines = paragraph.getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: label.length),
        );
        expect(
          lines.length <= 2 ||
              t.getTopLeft(heading).dy >= t.getBottomLeft(icon).dy,
          isTrue,
          reason: label,
        );
        expect(paragraph.didExceedMaxLines, isFalse);
        final action = find.descendant(of: card, matching: find.text('JUGAR'));
        await Scrollable.ensureVisible(t.element(action), alignment: .5);
        await t.pump();
        expect(action.hitTestable(), findsOneWidget);
        expect(t.getSize(card).shortestSide, greaterThanOrEqualTo(48));
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      store.dispose();
    });
    testWidgets('HUD entra sin desbordes en $size x$scale', (t) async {
      final store = await prepareMenu(t, size, scale);
      await t.pumpWidget(
        MaterialApp(
          home: MzGameScreen(
            sim: MzSimulation(const MzLevel(0)),
            progress: MzProgress(store.prefs),
          ),
        ),
      );
      await t.pump();
      expect(find.byTooltip('Pausar').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      store.dispose();
    });
    testWidgets('Pausa permite continuar y volver al mapa en $size x$scale', (
      t,
    ) async {
      final store = await prepareMenu(t, size, scale);
      await t.pumpWidget(MaterialApp(home: MarusZombiesScreen(store: store)));
      final level = find.byKey(const ValueKey('mz-level-0'));
      await t.scrollUntilVisible(
        level,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pump();
      await t.tap(level);
      await t.pumpAndSettle();
      final start = find.text('¡Defender el jardín!');
      await t.ensureVisible(start);
      await t.tap(start);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      final pause = find.byTooltip('Pausar');
      await t.tap(pause);
      await t.pump();
      expect(find.text('En pausa').hitTestable(), findsOneWidget);
      final resume = find.text('Continuar').hitTestable();
      expect(resume, findsOneWidget);
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(resume);
      await t.pump();
      expect(find.text('En pausa'), findsNothing);
      await t.tap(pause);
      await t.pump();
      final leave = find.text('Guardar y volver al mapa');
      await t.ensureVisible(leave);
      await t.tap(leave);
      for (var frame = 0; frame < 6; frame++) {
        await t.pump(const Duration(milliseconds: 400));
      }
      expect(find.byType(MzGameScreen), findsNothing);
      expect(level, findsOneWidget);
      await t.pumpWidget(const SizedBox());
      store.dispose();
    });
  }
}
