import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nuestro_rincon/cat_care_screen.dart';
import 'package:nuestro_rincon/cat_character.dart';
import 'package:nuestro_rincon/game_result.dart';
import 'package:nuestro_rincon/home.dart';
import 'package:nuestro_rincon/store.dart';

void main() {
  testWidgets(
    'GameResultCard displays distinct variations without overflow at 320x640 x2 and 390x844',
    (tester) async {
      for (final (size, scale) in const [
        (Size(320, 640), 2.0),
        (Size(390, 844), 1.0),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        for (var v = 0; v < 4; v++) {
          await tester.pumpWidget(
            MediaQuery(
              data: MediaQueryData(
                size: size,
                textScaler: TextScaler.linear(scale),
              ),
              child: MaterialApp(
                home: Scaffold(
                  body: Center(
                    child: GameResultCard(
                      game: ResultTheme.values[v],
                      victory: v.isEven,
                      variant: v,
                      title: v.isEven ? '¡Victoria $v!' : '¡Casi $v!',
                      detail: 'Ronda de prueba $v',
                      stat: v == 3 ? '227 puntos · 1 moneda' : '150 puntos',
                      caption: 'Tus monedas ya están guardadas.',
                      again: 'Otra vez',
                      word: v == 2 ? 'PIANO' : null,
                      onAgain: () {},
                      onHome: () {},
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 500));
          expect(tester.takeException(), isNull);
        }
      }

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GameResultCard(
              game: ResultTheme.sweet,
              victory: true,
              variant: 0,
              title: '¡Dulce!',
              detail: 'Nivel 1',
              stat: '100 puntos',
              caption: 'Bien hecho',
              again: 'Seguir',
              onAgain: () {},
              onHome: () {},
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('¡Patitas brillantes!'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GameResultCard(
              game: ResultTheme.sweet,
              victory: true,
              variant: 1,
              title: '¡Dulce!',
              detail: 'Nivel 1',
              stat: '100 puntos',
              caption: 'Bien hecho',
              again: 'Seguir',
              onAgain: () {},
              onHome: () {},
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('¡Súper dúo!'), findsOneWidget);
    },
  );

  testWidgets('CardRevealDialog varies backdrop and mood while keeping opener label', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final (id, opener, expectedName) in const [
      (0, CatKind.maru, 'La abrió Maru'),
      (1, CatKind.lady, 'La abrió Lady'),
      (2, CatKind.maru, 'La abrió Maru'),
      (3, CatKind.lady, 'La abrió Lady'),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CardRevealDialog(
              cardId: id,
              copies: id + 1,
              total: 5,
              opener: opener,
              rarity: CardRarity.rare,
              finish: CardFinish.silver,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text(expectedName), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('CatActor reacts distinctly per tap and gets angry on rapid pokes then cools down', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: CatActor(cat: CatKind.maru, size: 150, movable: true),
          ),
        ),
      ),
    );

    final angrySemantics = find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          (widget.properties.label?.contains('está enojado') ?? false),
    );
    expect(angrySemantics, findsNothing);

    final catCenter = tester.getCenter(find.byType(CatActor));
    for (var i = 0; i < 6; i++) {
      await tester.tapAt(catCenter);
      await tester.pump(const Duration(milliseconds: 120));
    }
    expect(angrySemantics, findsOneWidget);
    expect(tester.takeException(), isNull);

    // Cooldown restores calm mood without leaving stray exceptions.
    await tester.pump(const Duration(seconds: 12));
    expect(angrySemantics, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('CatCareScreen supports new feeding styles and 4 bath tools cleanly', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = GameStore(prefs);
    store.catCare.restore({
      'maru': {'food': 15, 'clean': 35, 'happy': 41},
    });

    for (final (size, scale) in const [
      (Size(320, 640), 2.0),
      (Size(390, 844), 1.0),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(scale),
          ),
          child: MaterialApp(
            home: CatCareScreen(store: store, initialCat: CatKind.maru),
          ),
        ),
      );
      await tester.pump();
      final handChip = find.byKey(const ValueKey('feed-style-hand'));
      expect(handChip, findsOneWidget);
      expect(
        find.byKey(const ValueKey('feed-style-toss')),
        findsOneWidget,
      );
      await Scrollable.ensureVisible(tester.element(handChip), alignment: .8);
      await tester.pump();
      await tester.tap(handChip);
      await tester.pump();
      expect(tester.takeException(), isNull);
    }

    // Exercise sponge + towel bath path to cleanliness 100.
    await Scrollable.ensureVisible(
      tester.element(find.text('Baño')),
      alignment: .2,
    );
    await tester.pump();
    await tester.tap(find.text('Baño'));
    await tester.pump();
    final sponge = find.byKey(const ValueKey('bath-sponge'));
    await Scrollable.ensureVisible(tester.element(sponge), alignment: .8);
    await tester.pump();
    await tester.tap(sponge);
    await tester.pump();

    final fur = find.byKey(const ValueKey('care-pelaje'));
    await Scrollable.ensureVisible(tester.element(fur), alignment: .25);
    await tester.pump();
    final center = tester.getCenter(fur);
    final rubFinger = await tester.startGesture(center);
    for (var i = 0; i < 8; i++) {
      await rubFinger.moveTo(center + Offset(i.isEven ? 45 : -45, 0));
      await tester.pump(const Duration(milliseconds: 40));
    }
    await rubFinger.up();
    await tester.pump();

    final towel = find.byKey(const ValueKey('bath-towel'));
    await Scrollable.ensureVisible(tester.element(towel), alignment: .8);
    await tester.pump();
    await tester.tap(towel);
    await tester.pump();

    await Scrollable.ensureVisible(tester.element(fur), alignment: .25);
    await tester.pump();
    final furCenter = tester.getCenter(fur);
    final dryFinger = await tester.startGesture(furCenter);
    for (var i = 0; i < 36; i++) {
      await dryFinger.moveTo(
        furCenter + Offset(-45 + 90 * (i % 12) / 11, 0),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await dryFinger.up();
    await tester.pump(const Duration(seconds: 1));
    expect(store.catCare.needs(CatKind.maru).clean, 100);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
