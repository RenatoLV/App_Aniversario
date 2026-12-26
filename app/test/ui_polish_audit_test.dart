import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nuestro_rincon/app_theme.dart';
import 'package:nuestro_rincon/card_media.dart';
import 'package:nuestro_rincon/cat_room.dart';
import 'package:nuestro_rincon/home.dart';
import 'package:nuestro_rincon/home_catalog.dart';
import 'package:nuestro_rincon/house_day_cycle.dart';
import 'package:nuestro_rincon/lucky_palace/casino_balance_badge.dart';
import 'package:nuestro_rincon/marus_zombies/mz_screen.dart';
import 'package:nuestro_rincon/patio_art.dart';
import 'package:nuestro_rincon/patio_screen.dart';
import 'package:nuestro_rincon/patio_weather.dart';
import 'package:nuestro_rincon/wordle.dart';

import 'menu_test_profiles.dart';

void main() {
  test('App palette and all game cards satisfy WCAG AA contrast ratios', () {
    expect(
      wcagContrastRatio(AppColors.ink, AppColors.cream),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      wcagContrastRatio(AppColors.inkMuted, AppColors.cream),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      wcagContrastRatio(AppColors.inkMuted, AppColors.surface),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      wcagContrastRatio(Colors.white, AppColors.green),
      greaterThanOrEqualTo(4.5),
    );

    for (final game in homeGameCatalog) {
      for (final stop in game.colors) {
        expect(
          wcagContrastRatio(Colors.white, stop),
          greaterThanOrEqualTo(4.5),
          reason: '${game.title} white text on $stop',
        );
        expect(
          wcagContrastRatio(game.accent, stop),
          greaterThanOrEqualTo(4.5),
          reason: '${game.title} accent eyebrow on $stop',
        );
        final scrimSurface = Color.alphaBlend(AppColors.scrimDark, stop);
        expect(
          wcagContrastRatio(Colors.white, scrimSurface),
          greaterThanOrEqualTo(4.5),
          reason: '${game.title} leaderboard pill contrast on $stop',
        );
      }
      expect(
        wcagContrastRatio(AppColors.ink, game.accent),
        greaterThanOrEqualTo(4.5),
        reason: '${game.title} CTA ink on accent',
      );
    }
  });

  testWidgets(
    'Coins text scales freely without FittedBox across 100% and 200%',
    (t) async {
      Future<double> measureCoinsHeight(Size size, double scale) async {
        final store = await prepareMenu(t, size, scale);
        store.coins = 1234;
        await t.pumpWidget(RinconApp(store: store));
        await t.pump();
        final badge = find.byKey(const ValueKey('home-coins-badge'));
        expect(badge, findsOneWidget);
        expect(
          find.ancestor(of: badge, matching: find.byType(FittedBox)),
          findsNothing,
        );
        final coinsText = find.descendant(
          of: badge,
          matching: find.text('1.234'),
        );
        final height = t.getSize(coinsText).height;
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        store.dispose();
        return height;
      }

      final normalHeight = await measureCoinsHeight(const Size(390, 844), 1.0);
      final scaledHeight = await measureCoinsHeight(const Size(320, 640), 2.0);
      expect(scaledHeight, greaterThan(normalHeight * 1.5));

      // Large coin balance at 320x640 x2.0 must also render without overflow.
      final richStore = await prepareMenu(t, const Size(320, 640), 2.0);
      richStore.coins = 50000;
      await t.pumpWidget(RinconApp(store: richStore));
      await t.pump();
      expect(find.text('50.000'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      richStore.dispose();
    },
  );

  testWidgets(
    'CardMedia emoji thumbnail scales safely inside tight boxes at 200%',
    (t) async {
      final store = await prepareMenu(t, const Size(320, 640), 2.0);
      await t.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 90,
                height: 90,
                child: CardMedia(cardId: 0, thumbnail: true),
              ),
            ),
          ),
        ),
      );
      await t.pump();
      expect(t.getSize(find.byType(CardMedia)).width, 90);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      store.dispose();
    },
  );

  testWidgets(
    'HomeGameGrid drops to 1 column when textScale >= 1.35 on 390px phone',
    (t) async {
      final store = await prepareMenu(t, const Size(390, 844), 1.4);
      await t.pumpWidget(RinconApp(store: store));
      await t.pump();
      final blocksCard = find.byKey(const ValueKey('game-card-blocks-v1'));
      final wordleCard = find.byKey(const ValueKey('game-card-wordlady'));
      await t.scrollUntilVisible(
        blocksCard,
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await t.scrollUntilVisible(
        wordleCard,
        160,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        t.getTopLeft(wordleCard).dy,
        greaterThan(t.getTopLeft(blocksCard).dy),
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      store.dispose();
    },
  );

  for (final (size, scale) in menuProfiles) {
    testWidgets(
      'Las 4 pestañas principales, barra superior y Más opciones pasan en $size x$scale',
      (t) async {
        final store = await prepareMenu(t, size, scale);
        store.cards[6] = 1;
        await t.pumpWidget(RinconApp(store: store));
        await t.pump();

        // NavigationBar has distinct selected icons on every destination.
        final navBar = t.widget<NavigationBar>(find.byType(NavigationBar));
        expect(navBar.destinations.length, 4);
        for (final dest in navBar.destinations.cast<NavigationDestination>()) {
          expect(
            dest.selectedIcon,
            isNotNull,
            reason: 'Missing selectedIcon on ${dest.label}',
          );
        }

        // AppBar icon targets meet 48x48 and have tooltips.
        for (final tooltip in ['Sonido y música', 'Más opciones']) {
          final button = find.byTooltip(tooltip);
          expect(button.hitTestable(), findsOneWidget);
          expect(
            t
                .getSize(
                  find.ancestor(of: button, matching: find.byType(IconButton)),
                )
                .shortestSide,
            greaterThanOrEqualTo(48),
          );
        }

        // Minimum font size on Inicio is >= 12.
        for (final text in t.widgetList<Text>(find.byType(Text))) {
          final fontSize = text.style?.fontSize;
          if (fontSize != null) {
            expect(
              fontSize,
              greaterThanOrEqualTo(12),
              reason: 'Text "${text.data}" < 12px',
            );
          }
        }

        // Adaptive grid: 2 columns on 390x844 x1.0, 1 column on 320x640 x2.0.
        final blocksCard = find.byKey(const ValueKey('game-card-blocks-v1'));
        final wordleCard = find.byKey(const ValueKey('game-card-wordlady'));
        await t.scrollUntilVisible(
          blocksCard,
          160,
          scrollable: find.byType(Scrollable).first,
        );
        await t.pump();
        if (scale == 1.0 && size.width >= 340) {
          expect(
            t.getTopLeft(wordleCard).dy,
            moreOrLessEquals(t.getTopLeft(blocksCard).dy, epsilon: 2),
          );
          expect(
            t.getTopLeft(wordleCard).dx,
            greaterThan(t.getTopLeft(blocksCard).dx),
          );
        } else {
          await t.scrollUntilVisible(
            wordleCard,
            160,
            scrollable: find.byType(Scrollable).first,
          );
          expect(
            t.getTopLeft(wordleCard).dy,
            greaterThan(t.getTopLeft(blocksCard).dy),
          );
        }

        // Open Más opciones sheet and navigate to Logros dialog without overflow.
        await t.tap(find.byTooltip('Más opciones'));
        await t.pumpAndSettle();
        expect(find.byType(CasinoBalanceBadge), findsWidgets);
        await t.tap(find.text('Logros y recompensas'));
        await t.pumpAndSettle();
        expect(find.widgetWithText(AppBar, 'Logros'), findsOneWidget);
        await t.pageBack();
        await t.pumpAndSettle();

        // Visit all 4 main tabs cleanly with zero exceptions.
        for (final label in ['Sobres', 'Colección', 'Nuestro bloc', 'Inicio']) {
          await t.tap(find.text(label).last);
          await t.pump();
          await t.pump(const Duration(milliseconds: 250));
          expect(
            t.takeException(),
            isNull,
            reason: 'Tab $label threw at $size x$scale',
          );
        }

        await t.pumpWidget(const SizedBox());
        store.dispose();
      },
    );
  }

  testWidgets(
    'Inicio recuerda el último juego y expone Marus vs Zombies y Fútbol',
    (t) async {
      final store = await prepareMenu(t, const Size(390, 844), 1.0);
      await t.pumpWidget(RinconApp(store: store));
      await t.pump();

      // Launch Wordlady from grid and return -> Seguir jugando updates.
      final wordleCard = find.byKey(const ValueKey('game-card-wordlady'));
      await t.scrollUntilVisible(
        wordleCard,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await Scrollable.ensureVisible(t.element(wordleCard), alignment: .5);
      await t.pump();
      await t.tap(wordleCard);
      await t.pump();
      await t.pump(const Duration(milliseconds: 350));
      expect(find.byType(WordleScreen), findsOneWidget);
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await t.pump();
      await t.pump(const Duration(milliseconds: 350));

      final continueCard = find.byKey(const ValueKey('home-continue-card'));
      await t.scrollUntilVisible(
        continueCard,
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('SEGUIR JUGANDO'), findsOneWidget);
      expect(find.text('Última partida: Wordlady'), findsOneWidget);

      // Patio favorites are now directly discoverable on Inicio.
      final footballCard = find.byKey(const ValueKey('game-card-football'));
      final zombiesCard = find.byKey(const ValueKey('game-card-marus-zombies'));
      await t.scrollUntilVisible(
        footballCard,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      expect(footballCard, findsOneWidget);
      expect(zombiesCard, findsOneWidget);

      await t.scrollUntilVisible(
        zombiesCard,
        -120,
        scrollable: find.byType(Scrollable).first,
      );
      await Scrollable.ensureVisible(t.element(zombiesCard), alignment: .5);
      await t.pump();
      await t.tap(zombiesCard);
      await t.pump();
      await t.pump(const Duration(milliseconds: 350));
      expect(find.byType(MarusZombiesScreen), findsOneWidget);
      expect(t.takeException(), isNull);

      await t.pumpWidget(const SizedBox());
      store.dispose();
    },
  );

  testWidgets(
    'Ventana cambia de paisaje y refleja día/noche y climas sin errores',
    (t) async {
      for (final (size, scale) in menuProfiles) {
        final store = await prepareMenu(t, size, scale);
        var code = 63; // lluvia
        var hour = 12;
        final weather = PatioWeather(
          store.prefs,
          client: MockClient(
            (_) async => http.Response(
              jsonEncode({
                'current': {
                  'weather_code': code,
                  'temperature_2m': 14,
                  'wind_speed_10m': 16,
                },
              }),
              200,
            ),
          ),
        );
        await weather.refresh(force: true);

        var chosenScene = 0;
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CatRoom(
                  weather: weather,
                  clock: () => DateTime(2026, 10, 3, hour),
                  onOpenPatio: () {},
                  onWindowSceneChanged: (i) => chosenScene = i,
                ),
              ),
            ),
          ),
        );
        await t.pump();

        final windowTap = find.byKey(const ValueKey('home-window-view'));
        expect(windowTap, findsOneWidget);
        for (var step = 1; step <= WindowScene.values.length; step++) {
          await t.tap(windowTap);
          await t.pump();
          expect(chosenScene, step % WindowScene.values.length);
        }

        // Exercise fog, storm, snow and night scenes across both viewport profiles.
        for (final nextCode in [45, 95, 73, 0]) {
          code = nextCode;
          hour = nextCode == 0 ? 23 : 18;
          await weather.refresh(force: true);
          await t.pump(const Duration(milliseconds: 500));
          expect(t.takeException(), isNull);
        }

        await t.pumpWidget(const SizedBox());
        weather.dispose();
        store.dispose();
      }
    },
  );

  testWidgets(
    'Patio permite previsualizar día, atardecer, noche, nubes, lluvia y niebla',
    (t) async {
      final store = await prepareMenu(t, const Size(390, 844), 1.0);
      final weather = PatioWeather(
        store.prefs,
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'current': {
                'weather_code': 0,
                'temperature_2m': 20,
                'wind_speed_10m': 6,
              },
            }),
            200,
          ),
        ),
      );
      await weather.refresh(force: true);

      await t.pumpWidget(
        MaterialApp(
          home: PatioScreen(
            store: store,
            weather: weather,
            clock: () => DateTime(2026, 10, 3, 12),
          ),
        ),
      );
      await t.pump();

      PatioBackdrop backdrop() =>
          t
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) => w is CustomPaint && w.painter is PatioBackdrop,
                    ),
                  )
                  .painter
              as PatioBackdrop;

      for (final (label, expectedSky, expectedPeriod) in [
        ('Lluvia', PatioSky.rain, HousePeriod.day),
        ('Niebla', PatioSky.fog, HousePeriod.day),
        ('Nublado', PatioSky.cloudy, HousePeriod.day),
        ('Atardecer', PatioSky.clear, HousePeriod.dusk),
        ('Noche estrellada', PatioSky.clear, HousePeriod.night),
        ('Clima real', PatioSky.clear, HousePeriod.day),
      ]) {
        await t.tap(find.byKey(const ValueKey('patio-atmosphere-menu')));
        await t.pump();
        await t.pump(const Duration(milliseconds: 300));
        await t.tap(find.text(label).last);
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        final painter = backdrop();
        expect(painter.conditions?.sky ?? PatioSky.clear, expectedSky);
        expect(painter.light.period, expectedPeriod);
        expect(t.takeException(), isNull);
      }

      await t.pumpWidget(const SizedBox());
      weather.dispose();
      store.dispose();
    },
  );
}
