import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/cat_character.dart';
import 'package:nuestro_rincon/home.dart';
import 'package:nuestro_rincon/pack_opening.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Both wrappers stay legible and contained throughout opening', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final width in [320.0, 760.0]) {
      await tester.binding.setSurfaceSize(Size(width, 700));
      for (final volume in [0, 1]) {
        for (final t in [0.0, .15, .35, .55, .75, .95, 1.0]) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(24),
                  child: PackOpeningStage(
                    animation: AlwaysStoppedAnimation(t),
                    volume: volume,
                    opening: t > 0,
                    cat: volume == 0 ? CatKind.maru : CatKind.lady,
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(
            tester.takeException(),
            isNull,
            reason: 'width=$width volume=$volume t=$t',
          );
          final stage = tester.getRect(
            find.byKey(const ValueKey('pack-stage')),
          );
          final emblem = tester.getRect(
            find.byKey(const ValueKey('pack-emblem')),
          );
          final title = tester.getRect(find.text('MOMAZOS'));
          expect(
            stage.contains(emblem.topLeft) &&
                stage.contains(emblem.bottomRight),
            isTrue,
          );
          expect(
            stage.contains(title.topLeft) && stage.contains(title.bottomRight),
            isTrue,
          );
          // Printed text and the paw must never inherit a perspective matrix.
          for (final transform in tester.widgetList<Transform>(
            find.ancestor(
              of: find.text('MOMAZOS'),
              matching: find.byType(Transform),
            ),
          )) {
            expect(transform.transform.entry(3, 2), 0);
          }
        }
      }
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Skipping the wrapper finishes the same purchase exactly once', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = GameStore(await SharedPreferences.getInstance())..coins = 100;
    await t.pumpWidget(RinconApp(store: store));
    await t.tap(find.text('Sobres'));
    await t.pump();
    final buy = find.text('Abrir sobre · 20 monedas');
    await t.ensureVisible(buy);
    await t.tap(buy);
    await t.pump();
    await t.pump(const Duration(milliseconds: 180));
    final skip = find.byKey(const ValueKey('skip-wrapper'));
    await t.ensureVisible(skip);
    await t.tap(skip);
    await t.pump();
    expect(store.coins, 80);
    expect(store.totalCards, 1);
    expect(find.byType(CardRevealDialog), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
    expect(store.coins, 80);
    expect(store.totalCards, 1);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Switching volumes and opening with reduced motion takes no animation time',
    (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      SharedPreferences.setMockInitialValues({});
      final store = GameStore(await SharedPreferences.getInstance());
      await t.pumpWidget(RinconApp(store: store));
      await t.tap(find.text('Sobres'));
      await t.pump();
      final arrow = find.byTooltip('Ver volumen siguiente');
      await t.ensureVisible(arrow);
      await t.tap(arrow);
      await t.pump();
      expect(find.text('MOMAZOS VOL. 2'), findsOneWidget);
      final buy = find.text('Abrir sobre · 20 monedas');
      await Scrollable.ensureVisible(t.element(buy), alignment: .45);
      await t.pump();
      await t.tap(buy);
      await t.pump();
      final reward = t.widget<CardRevealDialog>(find.byType(CardRevealDialog));
      expect(reward.collectionId, anniversaryCollectionV2Id);
      expect(find.byKey(const ValueKey('reward-card-back')), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'At 200% text the printed pack stays intact and the reward can grow',
    (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PackOpeningStage(
              volume: 1,
              opening: true,
              cat: CatKind.lady,
              animation: AlwaysStoppedAnimation(.55),
            ),
          ),
        ),
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: CardRevealDialog(
              cardId: 0,
              copies: 2,
              total: 8,
              opener: CatKind.maru,
              rarity: CardRarity.epic,
              finish: CardFinish.gold,
            ),
          ),
        ),
      );
      await t.pump(const Duration(seconds: 2));
      final album = find.text('Ver en el álbum');
      await t.ensureVisible(album);
      await t.pump();
      expect(album.hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('Opening locks the chosen volume and awards exactly one card', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = GameStore(await SharedPreferences.getInstance());
    final coins = store.coins;
    final cards = store.totalCards;
    await tester.pumpWidget(RinconApp(store: store));
    await tester.tap(find.text('Sobres'));
    await tester.pump();
    final carousel = find.byType(PageView);
    await tester.ensureVisible(carousel);
    await tester.drag(carousel, const Offset(-500, 0));
    await tester.pump(const Duration(seconds: 2));
    expect(
      tester.widget<PackOpeningStage>(find.byType(PackOpeningStage)).volume,
      1,
    );
    await tester.scrollUntilVisible(
      find.text('Abrir sobre · 20 monedas'),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    await Scrollable.ensureVisible(
      tester.element(find.text('Abrir sobre · 20 monedas')),
      alignment: .5,
    );
    await tester.pump();
    await tester.tap(find.text('Abrir sobre · 20 monedas'));
    await tester.pump();
    expect(
      tester.widget<PackOpeningStage>(find.byType(PackOpeningStage)).volume,
      1,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.ancestor(
              of: find.text('¡Brillando tu sorpresa…!'),
              matching: find.byWidgetPredicate(
                (widget) => widget is FilledButton,
              ),
            ),
          )
          .onPressed,
      isNull,
    );
    await tester.pump(const Duration(milliseconds: 1600));
    expect(store.coins, coins);
    await tester.pump(const Duration(milliseconds: 1600));
    expect(store.coins, coins - 20);
    expect(store.totalCards, cards + 1);
    final reveal = tester.widget<CardRevealDialog>(
      find.byType(CardRevealDialog),
    );
    expect(reveal.collectionId, anniversaryCollectionV2Id);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
