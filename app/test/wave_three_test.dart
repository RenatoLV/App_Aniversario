import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/bomber/bomber_ai.dart';
import 'package:nuestro_rincon/cat_character.dart';
import 'package:nuestro_rincon/daily_board.dart';
import 'package:nuestro_rincon/daily_goals.dart';
import 'package:nuestro_rincon/football_game.dart';
import 'package:nuestro_rincon/game.dart';
import 'package:nuestro_rincon/home.dart';
import 'package:nuestro_rincon/pack_summary.dart';
import 'package:nuestro_rincon/patio_screen.dart';
import 'package:nuestro_rincon/patio_weather.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:nuestro_rincon/wordle.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'menu_test_profiles.dart';
import 'wave_two_shots.dart';
import 'wordle_test.dart' show openWordlady;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Block Blaster', () {
    test('Fifteen shapes, every tray has a choice and fits the board', () {
      expect(BlockGame.playableShapeIds, hasLength(15));
      for (final id in BlockGame.playableShapeIds) {
        final shape = BlockGame.shapes[id];
        expect(shape.toSet(), hasLength(shape.length));
        expect(shape.every((c) => c.x < 5 && c.y < 5), isTrue);
        expect(tileColors.length, greaterThan(id + 1));
      }
      final seen = <int>{};
      for (var seed = 0; seed < 400; seed++) {
        final tray = BlockGame(random: Random(seed)).tray;
        expect(tray.toSet().length, greaterThan(1));
        seen.addAll(tray.whereType<int>());
      }
      expect(seen, BlockGame.playableShapeIds.toSet());
    });

    test('The streak waits three pieces and survives closing the app', () {
      BlockGame place(BlockGame g) {
        g.tray = [0, 1, 2];
        g.selected = 0;
        final free = g.board.indexOf(0, 8);
        g.place(free % 8, free ~/ 8);
        return g;
      }

      var g = BlockGame(random: Random(1));
      for (var x = 0; x < 7; x++) {
        g.board[x] = 1;
      }
      g.board[60] = 1;
      g.tray = [0, 1, 2];
      g.selected = 0;
      expect(g.place(7, 0), BlockGame.pieceCoins + BlockGame.lineCoins);
      expect((g.combo, g.streakLeft), (1, 3));
      place(g);
      expect((g.combo, g.streakLeft), (1, 2));
      g = BlockGame()..restore(jsonDecode(jsonEncode(g.toJson())));
      expect((g.combo, g.streakLeft), (1, 2));
      place(place(g));
      expect((g.combo, g.streakLeft), (0, 0));
    });
  });

  test('A golden ring every four shots pays 15 more', () {
    final memory = FootballKeeperMemory();
    final game = FootballGame(memory: memory);
    final targets = <double?>[];
    for (var i = 0; i < 8; i++) {
      targets.add(game.target);
      game.shoot(FootballGame.origin, const Offset(145, 250), .12);
      expect(game.target, targets.last, reason: 'it stays while flying');
      while (!game.ready) {
        game.tick(1 / 60);
      }
    }
    expect(targets.whereType<double>(), [110, 290]);
    expect([targets[3], targets[7]], [110, 290]);
    game.dispose();
  });

  test('A golden ring can be hit from the resting ball', () {
    var hits = 0;
    for (var x = 90; x <= 200; x += 5) {
      final game = FootballGame()..attempts = 3;
      game.shoot(FootballGame.origin, Offset(x.toDouble(), 250), .12);
      while (!game.ready) {
        if (game.hitTarget) {
          hits++;
          expect(game.reward, game.goalCoins + FootballGame.targetCoins);
          break;
        }
        game.tick(1 / 60);
      }
      game.dispose();
    }
    expect(hits, greaterThan(0));
  });

  test('A harder Bomber rival pays more', () {
    expect(BomberLevel.values.map((l) => l.winCoins), [90, 150, 220]);
  });

  test('The catnip needs three days and pays once', () async {
    SharedPreferences.setMockInitialValues({});
    final store = GameStore(await SharedPreferences.getInstance());
    var day = DateTime(2026, 12, 26);
    store.clock = () => day;
    final before = store.coins;
    expect(await store.waterCatnip(), isFalse);
    expect(await store.waterCatnip(), isFalse);
    expect(store.catnipGrowth, 1);
    day = DateTime(2026, 12, 29);
    await store.waterCatnip();
    final again = GameStore(store.prefs)..clock = () => day;
    expect((again.catnipGrowth, again.canWaterCatnip), (2, false));
    day = DateTime(2026, 12, 30);
    expect(await again.waterCatnip(), isTrue);
    expect((again.catnipGrowth, again.coins), (0, before + 60));
    store.dispose();
    again.dispose();
  });

  group('Wordlady', () {
    test('The daily word is stable, visits all and is always valid', () {
      final day = DateTime(2026, 12, 26);
      expect(wordleAnswers.length, inInclusiveRange(600, 700));
      expect(
        wordleDailyAnswer(day),
        wordleDailyAnswer(DateTime(2026, 12, 26, 23)),
      );
      final seen = {
        for (var i = 0; i < wordleAnswers.length; i++)
          wordleDailyAnswer(DateTime(2026, 12, 26 + i)),
      };
      expect(seen, wordleAnswers);
    });

    test('Every answer is in the bundled vocabulary', () async {
      final words = (await rootBundle.loadString(
        'assets/wordle_expanded.txt',
      )).split('\n').map((w) => w.trim()).toSet();
      // These four are only Chilean; the game adds every answer itself.
      expect(wordleAnswers.difference(words), {
        'PALTA',
        'LUCAS',
        'CABRO',
        'PEUCO',
      });
    });

    test('Statistics tolerate a damaged save and the share hides the word', () {
      final stats = WordleStats({
        'streak': 'x',
        'in': [1, 2],
      });
      stats
        ..add(won: true, tries: 3)
        ..add(won: true, tries: 6)
        ..add(won: false, tries: 6);
      expect((stats.streak, stats.best, stats.played), (0, 2, 3));
      expect(WordleStats(stats.toJson()).wonIn, [0, 0, 1, 0, 0, 1]);
      final text = wordleShare(['CASAS', 'GATOS'], 'GATOS');
      expect(text, startsWith('Wordlady · 2/6\n'));
      expect(text, isNot(contains('GATOS')));
    });

    for (final (size, scale) in menuProfiles) {
      testWidgets('The daily word parks the free round at $size x$scale', (
        t,
      ) async {
        final store = await prepareMenu(t, size, scale);
        final now = DateTime(2026, 12, 26, 12);
        store.clock = () => now;
        await store.prefs.setString(
          'wordle.v1',
          jsonEncode({
            'answer': 'PALTA',
            'guesses': ['GATOS'],
            'wins': 4,
            'roundId': 'free',
          }),
        );
        await openWordlady(t, store);
        await t.pump();
        await waveShot(t, 'wordlady-${size.width.toInt()}');
        Map<String, dynamic> saved() =>
            jsonDecode(store.prefs.getString('wordle.v1')!)
                as Map<String, dynamic>;
        Future<void> write(String word) async {
          for (final letter in word.split('')) {
            await t.sendKeyEvent(
              LogicalKeyboardKey(letter.toLowerCase().codeUnitAt(0)),
              character: letter,
            );
          }
          await t.sendKeyEvent(LogicalKeyboardKey.enter);
          await t.pump(const Duration(seconds: 2));
        }

        await write('GATOS');
        expect(
          find.text('Esa palabra ya la probaste.').hitTestable(),
          findsOneWidget,
        );
        await t.pump();
        // Whatever the text size, the row being written is on screen.
        final next = find.byWidgetPredicate(
          (w) =>
              w is AnimatedContainer &&
              ((w.decoration as BoxDecoration?)?.border as Border?)
                      ?.top
                      .width ==
                  3,
        );
        await t.sendKeyEvent(LogicalKeyboardKey.backspace);
        await t.pump();
        await t.pump();
        expect(next.hitTestable(), findsOneWidget);
        await waveShot(t, 'wordlady-typing-${size.width.toInt()}');
        expect(saved()['guesses'], ['GATOS']);

        final daily = find.byKey(const ValueKey('wordle-daily'));
        await t.ensureVisible(daily);
        await t.tap(daily);
        await t.pump();
        final today = wordleDailyAnswer(now);
        expect(saved()['answer'], today);
        expect(saved()['parked']['guesses'], ['GATOS']);
        expect(wordleDailyDone(store.prefs, now), isFalse);
        final before = store.coins;
        if (!today.contains('Ñ')) {
          await write(today);
          expect(store.coins, before + GameStore.wordleDailyCoins);
          expect(wordleDailyDone(store.prefs, now), isTrue);
          expect(saved()['wins'], 5);
          await t.pump(const Duration(seconds: 3));
          await waveShot(t, 'wordlady-win-${size.width.toInt()}');
          final again = find.text('Otra palabra').last;
          await t.ensureVisible(again);
          await t.tap(again);
          await t.pump(const Duration(seconds: 1));
          expect(saved()['answer'], 'PALTA');
          expect(saved()['guesses'], ['GATOS']);
          expect(daily, findsNothing);
          await t.tap(find.byKey(const ValueKey('wordle-stats')));
          await t.pump();
          await t.pump(const Duration(seconds: 1));
          expect(find.text('Tus palabras'), findsOneWidget);
          await waveShot(t, 'wordlady-stats-${size.width.toInt()}');
        }
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      });
    }
  });

  for (final (size, scale) in menuProfiles) {
    final name = size.width.toInt();

    testWidgets('Today and achievements fit at $size x$scale', (t) async {
      GameStore.dailyGoalsEnabled = true;
      addTearDown(() => GameStore.dailyGoalsEnabled = false);
      final store = await prepareMenu(t, size, scale);
      store.clock = () => DateTime(2026, 12, 26, 12);
      await t.pumpWidget(RinconApp(store: store));
      await t.pump(const Duration(seconds: 1));
      final board = find.byKey(const ValueKey('daily-board'));
      await t.scrollUntilVisible(
        board,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pump(const Duration(seconds: 1));
      for (final goal in DailyGoal.of(store.daily.day)) {
        final row = find.byKey(ValueKey('daily-${goal.name}'));
        expect(row, findsOneWidget);
        expect(t.getSize(row).height, greaterThanOrEqualTo(48));
      }
      await waveShot(t, 'today-$name');
      final open = find.byKey(const ValueKey('home-achievements'));
      await t.ensureVisible(open);
      await t.pump();
      await t.tap(open);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.byType(AchievementsScreen), findsOneWidget);
      await waveShot(t, 'achievements-$name');
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      store.dispose();
    });

    testWidgets('The ten cards summary fits at $size x$scale', (t) async {
      final store = await prepareMenu(t, size, scale);
      var again = 0;
      final results = [
        for (var i = 0; i < 10; i++)
          PackResult(
            anniversaryCollectionCards[i],
            CardRarity.values[i % 6],
            CardFinish.values[i % CardFinish.values.length],
            CatKind.lady,
          ),
      ];
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TenPackSummary(
              results: results,
              copies: const [1, 2, 1, 3, 1, 1, 4, 1, 2, 1],
              colorOf: rarityColor,
              nextPrice: 700,
              canRepeat: true,
              onCard: (_) {},
              onAlbum: () {},
              onRepeat: () => again++,
            ),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('6 nuevas · 4 repetidas'), findsOneWidget);
      await waveShot(t, 'ten-$name');
      final repeat = find.byKey(const ValueKey('open-ten-again'));
      await t.scrollUntilVisible(repeat, 200);
      await t.ensureVisible(repeat);
      await t.tap(repeat);
      expect(again, 1);
      expect(t.takeException(), isNull);
      store.dispose();
    });

    testWidgets('Recycling asks first at $size x$scale', (t) async {
      final store = await prepareMenu(t, size, scale);
      final id = anniversaryCollectionCards.first;
      store
        ..cards[id] = 4
        ..cardVariants['$id:rare:normal'] = 4;
      await t.pumpWidget(RinconApp(store: store));
      await t.pump();
      await t.tap(find.text('Colección'));
      await t.pump(const Duration(seconds: 1));
      final button = find.byKey(const ValueKey('recycle-cards'));
      await t.ensureVisible(button);
      await t.pump();
      await waveShot(t, 'collection-$name');
      final before = store.coins;
      await t.tap(button);
      await t.pump(const Duration(seconds: 1));
      expect(store.coins, before);
      await waveShot(t, 'recycle-$name');
      await t.tap(find.byKey(const ValueKey('confirm-recycle')));
      await t.pump(const Duration(seconds: 1));
      expect(store.coins, before + 24);
      expect(store.cards[id], 1);
      expect(button, findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      store.dispose();
    });

    testWidgets('The patio plays at $size x$scale', (t) async {
      final store = await prepareMenu(t, size, scale);
      store.clock = () => DateTime(2026, 12, 26, 12);
      final weather = PatioWeather(store.prefs);
      await t.pumpWidget(
        MaterialApp(
          home: PatioScreen(
            store: store,
            weather: weather,
            clock: () => DateTime(2026, 12, 26, 12),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 1500));
      final ball = find.byKey(const ValueKey('patio-ball'));
      await t.ensureVisible(ball);
      await t.pump();
      await waveShot(t, 'patio-$name');
      await t.tap(ball);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await waveShot(t, 'patio-pass-$name');
      await t.pump(const Duration(milliseconds: 500));
      await t.pump();
      expect(find.textContaining('Pases: 1'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('patio-catnip')));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Hierba gatera: 1 de 3 riegos'), findsOneWidget);
      // The cats never cover a way into a game.
      for (final id in ['football', 'marus-zombies', 'uncanny-golf']) {
        final way = find.byKey(ValueKey('patio-$id'));
        await t.ensureVisible(way);
        await t.pump();
        if (id == 'football') await waveShot(t, 'patio-games-$name');
        expect(way.hitTestable(), findsOneWidget, reason: id);
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      weather.dispose();
      store.dispose();
    });
  }
}
