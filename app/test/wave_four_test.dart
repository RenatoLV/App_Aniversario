import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/audio_settings_panel.dart';
import 'package:nuestro_rincon/bomber/bomber_match.dart';
import 'package:nuestro_rincon/bomber/bomber_simulation.dart';
import 'package:nuestro_rincon/cat_care_screen.dart';
import 'package:nuestro_rincon/cat_character.dart';
import 'package:nuestro_rincon/cat_selector.dart';
import 'package:nuestro_rincon/coin_badge.dart';
import 'package:nuestro_rincon/football_screen.dart';
import 'package:nuestro_rincon/game_audio.dart';
import 'package:nuestro_rincon/game_pause_sheet.dart';
import 'package:nuestro_rincon/home.dart';
import 'package:nuestro_rincon/leap_screen.dart';
import 'package:nuestro_rincon/marus_zombies/mz_game_screen.dart';
import 'package:nuestro_rincon/marus_zombies/mz_levels.dart';
import 'package:nuestro_rincon/marus_zombies/mz_progress.dart';
import 'package:nuestro_rincon/marus_zombies/mz_simulation.dart';
import 'package:nuestro_rincon/patio_screen.dart';
import 'package:nuestro_rincon/patio_weather.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_screen.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:nuestro_rincon/sweet_screen.dart';

import 'menu_test_profiles.dart';
import 'wave_two_shots.dart';
import 'wordle_test.dart' show openWordlady;

/// The same tree as the app: the cats' clothes come from above.
Future<void> open(WidgetTester t, GameStore s, Widget screen) async {
  await t.pumpWidget(
    CatCareScope(
      care: s.catCare,
      child: MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => screen),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('abrir'));
  await settle(t);
}

/// These screens never stop moving, so pumpAndSettle would wait forever.
Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> close(WidgetTester t, GameStore s) async {
  await t.pumpWidget(const SizedBox());
  await s.save();
  await t.pump(const Duration(seconds: 1));
  s.dispose();
}

void expectBigEnough(WidgetTester t, List<String> keys) {
  for (final key in keys) {
    final size = t.getSize(find.byKey(ValueKey(key)));
    expect(size.width, greaterThanOrEqualTo(48), reason: key);
    expect(size.height, greaterThanOrEqualTo(48), reason: key);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Coins are written the Chilean way', () {
    expect(coinsText(0), '0 monedas');
    expect(coinsText(1), '1 moneda');
    expect(coinsText(999), '999 monedas');
    expect(coinsText(1250), '1.250 monedas');
    expect(chileanNumber(1234567), '1.234.567');
  });

  test('What people read uses one Chilean vocabulary', () {
    final foreign = RegExp(
      r'\b[Cc]ostes?\b|[Pp]ajarita|[Gg]afas|Papá Noel|[Pp]ortería|[Pp]ortero'
      r'|[Bb]alón|Churú|[Cc]alabacita|[Pp]uls(a|ar|ado)\b|compañias|🪙',
    );
    final found = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          for (final line in file.readAsLinesSync())
            if (!line.trimLeft().startsWith('//') &&
                line.contains(RegExp('[\'"]')) &&
                foreign.hasMatch(line))
              '${file.path}: ${line.trim()}',
    ];
    expect(found, isEmpty);
  });

  test('The speaker tells real silence, also with the volume at zero', () {
    final audio = GameAudio.instance;
    final (effects, music) = (audio.effectsVolume, audio.musicVolume);
    addTearDown(() {
      audio
        ..effectsVolume = effects
        ..musicVolume = music
        ..musicEnabled = true;
    });
    expect(AudioSettingsButton.silent, isFalse);
    audio.effectsVolume = 0;
    expect(AudioSettingsButton.silent, isFalse);
    audio.musicVolume = 0;
    expect(AudioSettingsButton.silent, isTrue);
    audio.musicVolume = .3;
    audio.musicEnabled = false;
    expect(AudioSettingsButton.silent, isTrue);
  });

  testWidgets('A pack tells what it unlocked as soon as it closes', (t) async {
    final s = await prepareMenu(t, const Size(390, 844), 1);
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    // Any new card, or none, leaves at least fifty.
    for (final id in cardNames.keys.skip(20).take(50)) {
      s.cards[id] = 1;
    }
    s.coins = 100;
    await t.pumpWidget(RinconApp(store: s));
    await t.tap(find.text('Sobres'));
    await settle(t);
    expect(find.textContaining('Colección: 50 cartas'), findsNothing);
    final buy = find.textContaining('Abrir sobre · ');
    await t.ensureVisible(buy);
    await t.tap(buy);
    await settle(t);
    expect(find.byType(CardRevealDialog), findsOneWidget);
    Navigator.pop(t.element(find.byType(CardRevealDialog)));
    await settle(t);
    expect(find.textContaining('Colección: 50 cartas'), findsOneWidget);
    expect(s.achievementUnlocked('cards:50'), isTrue);
    await close(t, s);
  });

  for (final (size, scale) in menuProfiles) {
    final name = size.width.toInt();
    group('At $size x$scale', () {
      Future<void> pausedFine(WidgetTester t, String game) async {
        expect(find.text('Partida en pausa'), findsOneWidget);
        expect(find.byType(GamePauseActions), findsOneWidget);
        await waveShot(t, 'pausa-$game-$name');
        expectBigEnough(t, ['pause-resume', 'pause-exit']);
        for (final key in ['pause-exit', 'pause-resume']) {
          await t.ensureVisible(find.byKey(ValueKey(key)));
          await t.pump();
          expect(find.byKey(ValueKey(key)).hitTestable(), findsOneWidget);
        }
        expect(t.takeException(), isNull);
      }

      testWidgets('Football pauses with the shared sheet', (t) async {
        final s = await prepareMenu(t, size, scale);
        final w = PatioWeather(s.prefs);
        await open(t, s, FootballScreen(store: s, weather: w));
        await waveShot(t, 'futbol-$name');
        expect(t.takeException(), isNull);
        await t.tap(find.byKey(const ValueKey('goal-pause')));
        await settle(t);
        await pausedFine(t, 'futbol');
        await t.tap(find.byKey(const ValueKey('pause-resume')));
        await settle(t);
        expect(find.byType(GamePauseSheet), findsNothing);
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(t);
        expect(find.byType(GamePauseSheet), findsOneWidget);
        await t.ensureVisible(find.byKey(const ValueKey('pause-exit')));
        await t.tap(find.byKey(const ValueKey('pause-exit')));
        await settle(t);
        expect(find.byType(FootballScreen), findsNothing);
        await close(t, s);
        w.dispose();
      });

      testWidgets('Ascenso starts, pauses and restarts', (t) async {
        final s = await prepareMenu(t, size, scale);
        await open(t, s, LeapScreen(store: s));
        await waveShot(t, 'ascenso-$name');
        await t.ensureVisible(find.byKey(const ValueKey('cat-lady')));
        await t.tap(find.byKey(const ValueKey('cat-lady')));
        await t.pump();
        expect(
          t.widget<CatSelector>(find.byType(CatSelector)).selected,
          CatKind.lady,
        );
        await t.sendKeyEvent(LogicalKeyboardKey.enter);
        await settle(t);
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(t);
        await pausedFine(t, 'ascenso');
        final restart = find.byKey(const ValueKey('pause-restart'));
        await t.ensureVisible(restart);
        await t.tap(restart);
        await settle(t);
        expect(find.byType(GamePauseSheet), findsNothing);
        await close(t, s);
      });

      testWidgets('Miau Invaders shares sheet, cats and speaker', (t) async {
        final s = await prepareMenu(t, size, scale);
        await open(t, s, SpaceInvadersScreen(store: s));
        await waveShot(t, 'invaders-$name');
        expect(find.byType(AudioSettingsButton), findsNWidgets(2));
        await t.ensureVisible(find.byKey(const ValueKey('cat-lady')));
        await t.tap(find.byKey(const ValueKey('cat-lady')));
        await t.pump();
        expect(s.prefs.getString('space.cat'), 'lady');
        final go = find.text('¡Despegar!');
        await t.ensureVisible(go);
        await t.tap(go);
        await settle(t);
        await waveShot(t, 'invaders-juego-$name');
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(t);
        await pausedFine(t, 'invaders');
        await close(t, s);
      });

      testWidgets('Zombies asks before restarting', (t) async {
        final s = await prepareMenu(t, size, scale);
        final sim = MzSimulation(const MzLevel(0));
        await open(t, s, MzGameScreen(sim: sim, progress: MzProgress(s.prefs)));
        await t.tap(find.byTooltip('Pausar'));
        await settle(t);
        await pausedFine(t, 'zombies');
        final restart = find.byKey(const ValueKey('pause-restart'));
        await t.ensureVisible(restart);
        await t.tap(restart);
        await settle(t);
        expect(find.text('¿Reiniciar este nivel?'), findsOneWidget);
        await t.tap(find.text('Reiniciar'));
        await settle(t);
        final now = t.state(find.byType(MzGameScreen)) as dynamic;
        expect(now.sim, isNot(same(sim)));
        expect(now.sim.paused, isFalse);
        expect(find.byType(GamePauseSheet), findsNothing);
        expect(t.takeException(), isNull);
        await close(t, s);
      });

      testWidgets('Bomber has the same exits in its options', (t) async {
        final s = await prepareMenu(t, size, scale);
        await open(
          t,
          s,
          BomberGameScreen(sim: BomberSimulation.training(now: 0), store: s),
        );
        await t.tap(find.byTooltip('Opciones y cómo jugar'));
        await settle(t);
        expect(find.byKey(const ValueKey('pause-restart')), findsOneWidget);
        await pausedFine(t, 'bomber');
        final leave = find.byKey(const ValueKey('pause-exit'));
        await t.ensureVisible(leave);
        await t.tap(leave);
        await settle(t);
        expect(find.byType(BomberGameScreen), findsNothing);
        await close(t, s);
      });

      testWidgets('Games without a clock open options with Esc', (t) async {
        final s = await prepareMenu(t, size, scale);
        Future<void> options(String game) async {
          await t.sendKeyEvent(LogicalKeyboardKey.escape);
          await settle(t);
          expect(find.text('Opciones'), findsOneWidget, reason: game);
          await waveShot(t, 'opciones-$game-$name');
          expect(t.takeException(), isNull);
          await t.sendKeyEvent(LogicalKeyboardKey.escape);
          await settle(t);
          expect(find.text('Opciones'), findsNothing, reason: game);
        }

        await open(t, s, BlockScreen(store: s));
        await options('bloques');
        await t.pumpWidget(const SizedBox());
        await open(t, s, SweetScreen(store: s));
        await options('candy');
        await waveShot(t, 'candy-$name');
        await t.pumpWidget(const SizedBox());
        await openWordlady(t, s);
        await options('wordlady');
        await waveShot(t, 'wordlady4-$name');
        await close(t, s);
      });

      testWidgets('Casita and patio show the shared pieces', (t) async {
        final s = await prepareMenu(t, size, scale);
        s.coins = 12345;
        await open(t, s, CatCareScreen(store: s));
        await waveShot(t, 'casita-$name');
        await t.ensureVisible(find.byKey(const ValueKey('cat-lady')));
        await t.pump();
        await waveShot(t, 'casita-gatos-$name');
        expectBigEnough(t, ['cat-maru', 'cat-lady']);
        await t.pumpWidget(const SizedBox());
        final w = PatioWeather(s.prefs);
        await open(t, s, PatioScreen(store: s, weather: w));
        await waveShot(t, 'patio4-$name');
        expect(find.text('12.345'), findsOneWidget);
        expect(t.takeException(), isNull);
        await close(t, s);
        w.dispose();
      });
    });
  }

  testWidgets('Restarting Ascenso keeps the record of the run it ends', (
    t,
  ) async {
    final s = await prepareMenu(t, const Size(390, 844), 1);
    await open(t, s, LeapScreen(store: s));
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    // Long enough for the first jump to score.
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(t);
    await t.tap(find.byKey(const ValueKey('pause-restart')));
    await settle(t);
    expect(s.prefs.getInt('leap.best') ?? 0, greaterThan(0));
    await close(t, s);
  });

  testWidgets('Restarting Zombies pays both runs, each one once', (t) async {
    final s = await prepareMenu(t, const Size(390, 844), 1);
    final progress = MzProgress(s.prefs);
    final sim = MzSimulation(const MzLevel(0));
    await open(t, s, MzGameScreen(sim: sim, progress: progress));
    final screen = t.state(find.byType(MzGameScreen)) as dynamic;
    sim.kills = 3;
    await t.tap(find.byTooltip('Pausar'));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('pause-restart')));
    await settle(t);
    await t.tap(find.text('Reiniciar'));
    await settle(t);
    expect(progress.coinsEarned, 3 * MzProgress.coinsPerKill);
    screen.sim.kills = 1;
    await t.tap(find.byTooltip('Pausar'));
    await settle(t);
    expect(progress.coinsEarned, 4 * MzProgress.coinsPerKill);
    await close(t, s);
  });

  testWidgets('Keyboard hints show on a computer and never on a phone', (
    t,
  ) async {
    final s = await prepareMenu(t, const Size(1280, 800), 1);
    for (final (platform, hints) in [
      (TargetPlatform.android, findsNothing),
      (TargetPlatform.iOS, findsNothing),
      (TargetPlatform.windows, findsOneWidget),
    ]) {
      debugDefaultTargetPlatformOverride = platform;
      await open(t, s, BlockScreen(store: s));
      expect(find.textContaining('Esc: opciones'), hints);
      if (platform == TargetPlatform.windows) await waveShot(t, 'pc-bloques');
      await t.pumpWidget(const SizedBox());
    }
    debugDefaultTargetPlatformOverride = null;
    expect(t.takeException(), isNull);
    await close(t, s);
  });

  testWidgets('A wide window uses its room without breaking', (t) async {
    final s = await prepareMenu(t, const Size(1440, 900), 1);
    s.coins = 12345;
    for (final id in cardNames.keys.skip(10).take(24)) {
      s.cards[id] = 2;
    }
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    await t.pumpWidget(RinconApp(store: s));
    await settle(t);
    await waveShot(t, 'pc-inicio');
    for (final (tab, shot) in [
      ('Sobres', 'pc-sobres'),
      ('Colección', 'pc-coleccion'),
      ('Nuestro bloc', 'pc-bloc'),
    ]) {
      await t.tap(find.text(tab).last);
      await settle(t);
      await waveShot(t, shot);
      expect(t.takeException(), isNull, reason: tab);
    }
    await t.pumpWidget(const SizedBox());
    final w = PatioWeather(s.prefs);
    for (final (shot, screen) in [
      ('pc-futbol', FootballScreen(store: s, weather: w)),
      ('pc-patio', PatioScreen(store: s, weather: w)),
      ('pc-invaders', SpaceInvadersScreen(store: s)),
      ('pc-ascenso', LeapScreen(store: s)),
      ('pc-candy', SweetScreen(store: s)),
      ('pc-casita', CatCareScreen(store: s)),
    ]) {
      await open(t, s, screen);
      await waveShot(t, shot);
      expect(t.takeException(), isNull, reason: shot);
      await t.pumpWidget(const SizedBox());
    }
    debugDefaultTargetPlatformOverride = null;
    await close(t, s);
    w.dispose();
  });
}
