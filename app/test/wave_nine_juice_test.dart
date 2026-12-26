import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/bloc_stickers.dart';
import 'package:nuestro_rincon/game_leaderboard.dart';
import 'package:nuestro_rincon/game_result.dart';
import 'package:nuestro_rincon/home.dart';
import 'package:nuestro_rincon/juice.dart';
import 'package:nuestro_rincon/leap_screen.dart';
import 'package:nuestro_rincon/lucky_palace/lucky_daily_wheel_card.dart';
import 'package:nuestro_rincon/lucky_palace/lucky_free_frame.dart';
import 'package:nuestro_rincon/marus_zombies/mz_catalog.dart';
import 'package:nuestro_rincon/marus_zombies/mz_levels.dart';
import 'package:nuestro_rincon/marus_zombies/mz_models.dart';
import 'package:nuestro_rincon/marus_zombies/mz_simulation.dart';
import 'package:nuestro_rincon/patio_garden.dart';
import 'package:nuestro_rincon/patio_screen.dart';
import 'package:nuestro_rincon/patio_weather.dart';
import 'package:nuestro_rincon/sweet_screen.dart';
import 'package:nuestro_rincon/text_search.dart';

import 'menu_test_profiles.dart';
import 'wave_two_shots.dart';
import 'wordle_test.dart' show openWordlady;

Future<void> settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 600));
  await t.pump(const Duration(milliseconds: 600));
}

void main() {
  test('La búsqueda no distingue tildes ni mayúsculas', () {
    expect(plainText(' Ñandú CÓSMICO '), 'nandu cosmico');
  });

  test('La espera de la ruleta se cuenta hasta la medianoche', () {
    expect(
      wheelWait(DateTime(2026, 12, 31, 18, 48)),
      'Próximo giro en 5 h 12 min.',
    );
    expect(
      wheelWait(DateTime(2026, 1, 1, 23, 59, 30)),
      'Próximo giro en 1 min.',
    );
    expect(wheelWait(DateTime(2026, 1, 1, 22)), 'Próximo giro en 2 h.');
  });

  test('Un empujón se desliza al dibujar y no cambia las reglas', () {
    final sim = MzSimulation(const MzLevel(1));
    final e = MzInvader(1, MzEnemy.common, sim.level.rows.first, x: 4);
    sim.push(e, 2);
    expect(e.x, 6);
    expect(e.shownX(sim.time), 4);
    expect(e.shownX(sim.time + .14), inExclusiveRange(4, 6));
    expect(e.shownX(sim.time + 1), 6);
  });

  test('El clima solo se ve al aire libre en el Ascenso', () {
    expect(LeapWorldPainter.openAir(0), 0);
    expect(LeapWorldPainter.openAir(6000), 1);
    expect(LeapWorldPainter.openAir(1e6), 0);
  });

  testWidgets('El confeti y el brillo no corren sin animaciones', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Column(
            children: [
              ConfettiOnce(),
              WanderingGlint(child: SizedBox(width: 40, height: 40)),
              PopOnRise(value: 3, child: Text('3')),
            ],
          ),
        ),
      ),
    );
    await t.pump(const Duration(seconds: 1));
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('El marco de giros gratis cuenta lo ganado', (t) async {
    Widget frame(bool on, int won) => MaterialApp(
      home: LuckyFreeFrame(on: on, won: won, child: const Text('máquina')),
    );
    await t.pumpWidget(frame(true, 1250));
    await t.pumpAndSettle();
    expect(find.text('Gratis: +1.250 fichas'), findsOneWidget);
    await t.pumpWidget(frame(false, 0));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('lucky-free-won')), findsNothing);
  });

  testWidgets('El podio se anuncia por su puesto', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Row(children: [LeaderboardPlace(1), LeaderboardPlace(7)]),
      ),
    );
    expect(find.bySemanticsLabel('Puesto 1'), findsOneWidget);
    expect(find.bySemanticsLabel('Puesto 7'), findsOneWidget);
  });

  for (final (size, scale) in menuProfiles) {
    final tag = '${size.width.toInt()}';

    testWidgets('Colección filtra faltantes y foil en $size x$scale', (
      t,
    ) async {
      final store = await prepareMenu(t, size, scale);
      store.cards.addAll({7: 1, 8: 3});
      store.cardVariants.addAll({'7:legendary:gold': 1, '8:common:normal': 3});
      await t.pumpWidget(MaterialApp(home: RinconHome(store: store)));
      await t.tap(find.text('Colección').last);
      await t.pump(const Duration(milliseconds: 400));
      final filters = find.text('Filtrar cartas');
      await t.scrollUntilVisible(
        filters,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await t.ensureVisible(filters);
      await t.pump();
      await t.tap(filters);
      await t.pump(const Duration(milliseconds: 400));
      Future<void> pick(String label) async {
        final chip = find.widgetWithText(FilterChip, label);
        // The list only builds what is near: the chips may be further up.
        for (var i = 0; i < 12 && chip.evaluate().isEmpty; i++) {
          await t.drag(find.byType(Scrollable).first, const Offset(0, 220));
          await t.pump(const Duration(milliseconds: 100));
        }
        await t.ensureVisible(chip);
        await t.pump();
        await t.tap(chip);
        await t.pump(const Duration(milliseconds: 300));
      }

      await pick('Con foil');
      expect(find.text('1 resultados'), findsOneWidget);
      await pick('Faltantes');
      expect(find.text('1 resultados'), findsNothing);
      await waveShot(t, 'coleccion-filtros-$tag');
      expect(t.takeException(), isNull);
    });

    testWidgets('Reciclar separa las legendarias en $size x$scale', (t) async {
      final store = await prepareMenu(t, size, scale);
      store.cards.addAll({7: 3, 8: 3});
      store.cardVariants.addAll({
        '7:legendary:normal': 3,
        '8:common:normal': 3,
      });
      await t.pumpWidget(MaterialApp(home: RinconHome(store: store)));
      await t.tap(find.text('Colección').last);
      await t.pump(const Duration(milliseconds: 400));
      final open = find.textContaining('Reciclar');
      await t.scrollUntilVisible(
        open,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await t.ensureVisible(open.first);
      await t.pump();
      await t.tap(open.first);
      await settle(t);
      bool on(String rarity) =>
          t
              .widget<CheckboxListTile>(find.byKey(ValueKey('recycle-$rarity')))
              .value ==
          true;
      expect(on('common'), isTrue);
      expect(on('legendary'), isFalse);
      await waveShot(t, 'reciclar-$tag');
      final confirm = find.byKey(const ValueKey('confirm-recycle'));
      await t.ensureVisible(confirm);
      await t.pump();
      await t.tap(confirm);
      await t.pump(const Duration(seconds: 1));
      expect(store.cardVariants['8:common:normal'], 1);
      expect(store.cardVariants['7:legendary:normal'], 3);
      expect(t.takeException(), isNull);
    });

    testWidgets('Opciones con el dedo en $size x$scale', (t) async {
      final store = await prepareMenu(t, size, scale);
      for (final (screen, key) in <(Widget, String)>[
        (BlockScreen(store: store), 'blocks-options'),
        (SweetScreen(store: store), 'sweet-options'),
      ]) {
        await t.pumpWidget(MaterialApp(key: UniqueKey(), home: screen));
        await settle(t);
        final button = find.byKey(ValueKey(key));
        expect(t.getSize(button).shortestSide, greaterThanOrEqualTo(48));
        await waveShot(t, '$key-$tag');
        await t.tap(button);
        await settle(t);
        expect(find.textContaining('se guarda sol'), findsOneWidget);
        expect(t.takeException(), isNull);
      }
    });

    testWidgets('Wordlady: Opciones y racha en $size x$scale', (t) async {
      final store = await prepareMenu(t, size, scale);
      await openWordlady(t, store);
      await settle(t);
      await waveShot(t, 'wordle-options-$tag');
      await t.tap(find.byKey(const ValueKey('wordle-options')));
      await settle(t);
      expect(find.textContaining('se guarda sol'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('Un triunfo se pega en el bloc en $size x$scale', (t) async {
      final store = await prepareMenu(t, size, scale);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SingleChildScrollView(
                child: GameResultCard(
                  game: ResultTheme.football,
                  victory: true,
                  title: '¡Lady ganó la tanda!',
                  detail: 'Fútbol de patitas',
                  stat: '4 de 5 goles',
                  caption: 'Las monedas ya están guardadas.',
                  again: 'Otra tanda',
                  onKeep: () => store.keepMoment('⚽ Lady ganó la tanda.'),
                  onAgain: () {},
                  onHome: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await settle(t);
      final keep = find.byType(KeepMemoryButton);
      await t.ensureVisible(keep);
      await t.pump();
      await waveShot(t, 'resultado-$tag');
      await t.tap(keep);
      await settle(t);
      expect(store.notes.map((n) => n.text), contains('⚽ Lady ganó la tanda.'));
      expect(t.takeException(), isNull);
    });

    testWidgets('Lluvia en el Patio con paraguas en $size x$scale', (t) async {
      final store = await prepareMenu(t, size, scale);
      final weather = PatioWeather(store.prefs);
      await t.pumpWidget(
        MaterialApp(
          home: PatioScreen(store: store, weather: weather),
        ),
      );
      await t.pump(const Duration(seconds: 2));
      expect(find.byType(RainUmbrella), findsNothing);
      final menu = find.byKey(const ValueKey('patio-atmosphere-menu'));
      await t.ensureVisible(menu);
      await t.pump();
      await t.tap(menu);
      await settle(t);
      await t.ensureVisible(find.text('Lluvia').last);
      await t.pump();
      await t.tap(find.text('Lluvia').last);
      await settle(t);
      await waveShot(t, 'patio-lluvia-$tag');
      expect(find.byType(RainUmbrella), findsNWidgets(2));
      final pot = find.byKey(const ValueKey('patio-catnip'));
      await t.ensureVisible(pot);
      await t.pump();
      await t.tap(pot);
      await t.pump(const Duration(milliseconds: 20));
      await t.pump(const Duration(milliseconds: 20));
      await t.pump(const Duration(milliseconds: 300));
      await waveShot(t, 'patio-riego-$tag');
      expect(store.catnipGrowth, 1);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      weather.dispose();
    });

    testWidgets('Ascenso con barra de altitud en $size x$scale', (t) async {
      final store = await prepareMenu(t, size, scale);
      await t.pumpWidget(MaterialApp(home: LeapScreen(store: store)));
      await t.pump(const Duration(seconds: 1));
      await waveShot(t, 'ascenso-$tag');
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}
