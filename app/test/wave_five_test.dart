import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/audio_settings_panel.dart';
import 'package:nuestro_rincon/backend.dart';
import 'package:nuestro_rincon/bomber/bomber_match.dart';
import 'package:nuestro_rincon/bomber/bomber_network.dart';
import 'package:nuestro_rincon/bomber/bomber_simulation.dart';
import 'package:nuestro_rincon/cat_care_screen.dart';
import 'package:nuestro_rincon/cat_character.dart';
import 'package:nuestro_rincon/cat_room.dart';
import 'package:nuestro_rincon/christmas_season.dart';
import 'package:nuestro_rincon/game_audio.dart';
import 'package:nuestro_rincon/game_leaderboard.dart';
import 'package:nuestro_rincon/leap.dart';
import 'package:nuestro_rincon/leap_screen.dart';
import 'package:nuestro_rincon/lucky_palace/data/local_lucky_wallet.dart';
import 'package:nuestro_rincon/lucky_palace/data/lucky_database.dart';
import 'package:nuestro_rincon/lucky_palace/scratch/scratch_local_repository.dart';
import 'package:nuestro_rincon/lucky_palace/scratch/scratch_screen.dart';
import 'package:nuestro_rincon/marus_zombies/mz_catalog.dart';
import 'package:nuestro_rincon/marus_zombies/mz_combat_audio.dart';
import 'package:nuestro_rincon/marus_zombies/mz_levels.dart';
import 'package:nuestro_rincon/marus_zombies/mz_models.dart';
import 'package:nuestro_rincon/marus_zombies/mz_screen.dart';
import 'package:nuestro_rincon/marus_zombies/mz_simulation.dart';
import 'package:nuestro_rincon/match3.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:nuestro_rincon/sweet_levels.dart';
import 'package:nuestro_rincon/wordle.dart';
import 'package:sembast/sembast_memory.dart' hide Finder;
import 'package:shared_preferences/shared_preferences.dart';

import 'celestial_test.dart' show PackRoll;
import 'lucky_repository_test.dart' show FixedStops;
import 'menu_test_profiles.dart';
import 'sweet_wave_two_test.dart' show almostWon, openGame;
import 'wave_two_shots.dart';

/// A room without Firebase: the test answers as the server.
class _Link extends BomberNetwork {
  _Link(super.id, super.sim);
  final sent = <String>[];
  Map<String, dynamic> answer = {'ok': true, 'picked': true};
  @override
  void start() {}
  @override
  Future<void> close() async {}
  @override
  Future<void> sendMotion({bool force = false}) async =>
      sent.add(force ? 'motion!' : 'motion');
  @override
  Future<Map<String, dynamic>> send(
    String action, [
    Map<String, dynamic> extra = const {},
  ]) async {
    sent.add(action);
    return answer;
  }
}

Map<String, dynamic> _duel({Map<String, dynamic> powers = const {}}) => {
  'state': {
    'status': 'playing',
    'createdAt': DateTime.now().millisecondsSinceEpoch - 9000,
    'startsAt': DateTime.now().millisecondsSinceEpoch - 4000,
    'board': makeBomberBoard(42),
    'players': {'me': kittenStats(), 'you': kittenStats()},
    'powers': powers,
  },
  'members': {
    'me': {'name': 'Uno', 'cat': 'maru'},
    'you': {'name': 'Dos', 'cat': 'lady'},
  },
  'motion': {
    'me': {'x': 1.5, 'y': 11.5, 'vx': 0, 'vy': 0},
    'you': {'x': 9.5, 'y': 1.5, 'vx': 0, 'vy': 0},
  },
};

MzSimulation _pirates() => MzSimulation(const MzLevel(24))
  ..bridges.clear()
  ..spawnIndex = const MzLevel(24).spawns.length;

double _contrast(Color a, Color b) {
  final l = [a.computeLuminance(), b.computeLuminance()]..sort();
  return (l[1] + .05) / (l[0] + .05);
}

void main() {
  tearDown(() => christmasClock = DateTime.now);

  group('Clasificaciones', () {
    test('Every compound query has its index', () {
      final file = jsonDecode(
        File('firestore.indexes.json').readAsStringSync(),
      );
      final have = {
        for (final index in file['indexes'] as List)
          '${index['collectionGroup']}: ${(index['fields'] as List).map((f) => '${f['fieldPath']} ${f['order']}').join(', ')}',
      };
      expect(
        have,
        containsAll([
          'game_scores: game ASCENDING, score DESCENDING',
          'game_scores: game ASCENDING, score ASCENDING',
          for (final collection in ['card_trades', 'bloc_requests'])
            for (final side in ['fromUid', 'toUid'])
              '$collection: $side ASCENDING, updatedAt DESCENDING',
        ]),
      );
      // The documented command must not leave the indexes behind.
      for (final path in [
        'FIREBASE.md',
        'docs/sistema/README.md',
        '../RELEASES.md',
      ]) {
        expect(
          File(path).readAsStringSync(),
          isNot(contains('firestore:rules,')),
          reason: path,
        );
      }
    });

    testWidgets('An empty cache waits for the server and then says offline', (
      t,
    ) async {
      final source = StreamController<HighscoreView>();
      addTearDown(source.close);
      final seen = <Object>[];
      final listening = Backend.confirmedHighscores(
        source.stream,
        patience: const Duration(seconds: 5),
      ).listen(seen.add, onError: seen.add);
      source.add((rows: [], cached: true));
      await t.pump(const Duration(seconds: 1));
      expect(seen, isEmpty);
      source.add((rows: [], cached: false));
      await t.pump(const Duration(seconds: 9));
      expect(seen, hasLength(1));
      unawaited(listening.cancel());

      final silent = StreamController<HighscoreView>();
      addTearDown(silent.close);
      final late = <Object>[];
      final waiting = Backend.confirmedHighscores(
        silent.stream,
        patience: const Duration(seconds: 5),
      ).listen(late.add, onError: late.add);
      silent.add((rows: [], cached: true));
      await t.pump(const Duration(seconds: 6));
      expect(late, [AccessFailure.offline]);
      unawaited(waiting.cancel());
    });

    test('A damaged document does not hide the others', () {
      final rows = rankGameScores([
        {'game': 'football', 'score': 'mucho', 'nickname': 'Roto'},
        {'game': 'football', 'score': 4},
        {'game': 'football', 'score': 9, 'nickname': 'Lady'},
      ], 'football');
      expect(rows.map((r) => r['score']), [9, 4]);
    });

    for (final (size, scale) in menuProfiles) {
      testWidgets('Retry sends the record first at $size x$scale', (t) async {
        final store = await prepareMenu(t, size, scale);
        addTearDown(store.dispose);
        final scores = StreamController<HighscoreView>.broadcast();
        final log = <String>[];
        scores.onListen = () => log.add('list');
        var signedIn = 0;
        Widget dialog({bool live = true}) => MaterialApp(
          home: GameLeaderboardDialog(
            key: ValueKey(live),
            gameId: 'football',
            title: 'Fútbol de patitas',
            scoresStream: live ? scores.stream : null,
            sendScores: () async => log.add('send'),
            onSignIn: () => signedIn++,
          ),
        );
        await t.pumpWidget(dialog());
        scores.addError(StateError('failed-precondition'));
        await t.pump();
        await t.pump();
        expect(
          find.text('No pudimos actualizar la clasificación.'),
          findsOneWidget,
        );
        log.clear();
        await t.ensureVisible(find.text('Reintentar'));
        await t.tap(find.text('Reintentar'));
        await t.pump();
        await t.pump();
        expect(log, ['send', 'list']);
        scores.add((
          rows: [
            {
              'user_id': 'a',
              'game': 'football',
              'nickname': 'Lady',
              'score': 12500,
            },
          ],
          cached: true,
        ));
        await t.pump();
        await t.pump();
        expect(find.text('12.500 goles seguidos'), findsOneWidget);
        expect(find.textContaining('sin conexión'), findsOneWidget);
        await waveShot(t, 'ranking-${size.width.toInt()}');

        await t.pumpWidget(dialog(live: false));
        await t.pump();
        final signIn = find.text('Iniciar sesión');
        await t.ensureVisible(signIn);
        await waveShot(t, 'ranking-login-${size.width.toInt()}');
        expect(
          t
              .getSize(
                find.ancestor(
                  of: signIn,
                  matching: find.byWidgetPredicate((w) => w is FilledButton),
                ),
              )
              .height,
          greaterThanOrEqualTo(48),
        );
        await t.tap(signIn);
        await t.pump();
        expect(signedIn, 1);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        unawaited(scores.close());
      });
    }
  });

  group('Sobres', () {
    test('The 25th pack can still be mythic', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      CardRarity open(int roll) {
        final store = GameStore(prefs)
          ..coins = 1000
          ..packsSinceLegendary = 24;
        store.openPack(
          random: PackRoll(roll),
          opener: CatKind.lady,
          collectionId: anniversaryCollectionId,
        );
        expect(store.packsSinceLegendary, 0);
        final rarity = store.lastOpenedRarity;
        store.dispose();
        return rarity;
      }

      expect(open(1), CardRarity.mythic);
      expect(open(3), CardRarity.legendary);
      expect(open(99), CardRarity.legendary);
    });

    test('A foil of a known card is not a repeat', () {
      PackResult draw(CardRarity rarity, CardFinish finish) =>
          PackResult(7, rarity, finish, CatKind.maru);
      expect(
        newVariants(
          {'7:common:normal': 2, '7:epic:normal': 0},
          [
            draw(CardRarity.common, CardFinish.normal),
            draw(CardRarity.common, CardFinish.gold),
            draw(CardRarity.common, CardFinish.gold),
            draw(CardRarity.epic, CardFinish.normal),
          ],
        ),
        [false, true, false, true],
      );
    });
  });

  group('Gatos dormidos', () {
    testWidgets('Only the rooms of the house show the cat asleep', (t) async {
      final store = await prepareMenu(t, const Size(390, 844), 1);
      addTearDown(store.dispose);
      final care = store.catCare;
      await care.decorateBedroom(
        CatKind.maru,
        care.bedroom(CatKind.maru).copyWith(lamp: false),
      );
      Future<bool> asleep({required bool respect}) async {
        await t.pumpWidget(
          MaterialApp(
            home: CatCareScope(
              care: care,
              child: CatActor(
                cat: CatKind.maru,
                size: 120,
                respectRest: respect,
              ),
            ),
          ),
        );
        await t.pump();
        return find
            .byWidgetPredicate(
              (w) =>
                  w is Semantics &&
                  w.properties.label == 'Maru descansa con la luz apagada',
            )
            .evaluate()
            .isNotEmpty;
      }

      expect(await asleep(respect: true), isTrue);
      expect(await asleep(respect: false), isFalse);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('A sleeping cat does not slide to its bowl', (t) async {
      final store = await prepareMenu(t, const Size(390, 844), 1);
      addTearDown(store.dispose);
      final care = store.catCare;
      for (final cat in CatKind.values) {
        await care.decorateBedroom(
          cat,
          care.bedroom(cat).copyWith(lamp: false),
        );
      }
      await t.pumpWidget(
        MaterialApp(
          home: CatCareScope(
            care: care,
            child: Scaffold(
              body: CatRoom(hungryCat: CatKind.maru, onFeedCat: (_) {}),
            ),
          ),
        ),
      );
      await t.pump();
      double left() => t
          .widget<AnimatedPositioned>(find.byKey(const ValueKey(CatKind.maru)))
          .left!;
      expect(find.byKey(const ValueKey('room-hungry-cat')), findsNothing);
      for (var i = 0; i < 12; i++) {
        expect(left(), 5);
        await t.pump(const Duration(seconds: 9));
      }
      expect(find.text('Maru y Lady duermen calentitos'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });

    for (final (size, scale) in menuProfiles) {
      testWidgets('Asleep it neither eats nor bathes at $size x$scale', (
        t,
      ) async {
        final store = await prepareMenu(t, size, scale);
        addTearDown(store.dispose);
        final care = store.catCare;
        await care.decorateBedroom(
          CatKind.maru,
          care.bedroom(CatKind.maru).copyWith(lamp: false),
        );
        final stock = care.stock(CatFood.kibble);
        await t.pumpWidget(
          MaterialApp(
            home: CatCareScreen(store: store, initialCat: CatKind.maru),
          ),
        );
        final feed = find.byKey(const ValueKey('care-feed'));
        await t.ensureVisible(feed);
        await t.pump(const Duration(milliseconds: 400));
        await t.tap(feed);
        await t.pump(const Duration(milliseconds: 400));
        expect(care.stock(CatFood.kibble), stock);
        expect(find.textContaining('está durmiendo'), findsOneWidget);
        final wake = find.byKey(const ValueKey('wake-maru'));
        await t.ensureVisible(wake);
        await t.pump(const Duration(milliseconds: 400));
        await waveShot(t, 'dormido-${size.width.toInt()}');
        await t.tap(wake);
        await t.pump(const Duration(milliseconds: 400));
        await t.ensureVisible(feed);
        await t.pump(const Duration(milliseconds: 400));
        await t.tap(feed);
        await t.pump(const Duration(milliseconds: 400));
        expect(care.stock(CatFood.kibble), stock - 1);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      });
    }
  });

  group('Ascenso', () {
    test('The rocket leaves a moment of protection', () {
      LeapGame facing(double after) {
        final game = LeapGame();
        game.platforms.clear();
        game.pickups.clear();
        game
          ..x = 180
          ..y = 80
          ..rocketTime = .02;
        game.step(.03, 0, 640);
        expect(game.boosting, isFalse);
        for (var t = 0.0; t < after; t += .02) {
          game
            ..y = 200
            ..vy = 0;
          game.step(.02, 0, 640);
        }
        game.platforms.add(
          LeapPlatform(999, game.x, game.y + 20, 80, LeapPlatformKind.storm),
        );
        game.step(.02, 0, 640);
        return game;
      }

      expect(facing(.3).over, isFalse);
      expect(facing(.3).stormsBroken, 1);
      expect(facing(1).over, isTrue);
    });

    test('It only snows in December', () {
      christmasClock = () => DateTime(2026, 12, 10);
      expect(LeapWorldPainter.snowAt(LeapGame.meadowHeight + 600), 1);
      christmasClock = () => DateTime(2027, 3, 10);
      expect(LeapWorldPainter.snowAt(LeapGame.meadowHeight + 600), 0);
    });

    testWidgets('Closing the screen gives the music back', (t) async {
      final store = await prepareMenu(t, const Size(390, 844), 1);
      addTearDown(store.dispose);
      addTearDown(() => GameAudio.instance.pauseGame(false));
      await t.pumpWidget(MaterialApp(home: LeapScreen(store: store)));
      GameAudio.instance.pauseGame(true);
      await t.pumpWidget(const SizedBox());
      expect(GameAudio.instance.gamePaused, isFalse);
    });
  });

  group('Marus vs Zombies', () {
    test('Walkers cross the water; a push still sinks them', () {
      final sim = _pirates()..spawn(MzEnemy.common, 1, x: 7.2);
      final walker = sim.invaders.single;
      while (walker.x > 5.5 && walker.alive && sim.time < 60) {
        sim.advance(.1);
      }
      expect(walker.alive, isTrue);
      expect(walker.x, lessThanOrEqualTo(5.5));
      sim.push(walker, 1);
      expect(walker.alive, isFalse);
    });

    test('A breaking plank sinks whoever walks on it, never the parrot', () {
      final sim = _pirates()
        ..bridges.add(9 + 6)
        ..spawn(MzEnemy.common, 1, x: 6.6)
        ..spawn(MzEnemy.parrot, 1, x: 6.6);
      final walker = sim.invaders.first, parrot = sim.invaders.last;
      sim.warnings.add(MzWarning(1, 6, 'bridge', sim.time));
      sim.advance(.05);
      expect(walker.alive, isFalse);
      expect(parrot.alive, isTrue);
      sim.push(parrot, 1.5);
      expect(parrot.alive, isTrue);
    });

    test('Combat sounds in the six worlds', () {
      for (final world in MzWorld.values) {
        final level = [
          for (var id = 0; id < 60; id++) MzLevel(id),
        ].firstWhere((l) => l.world == world);
        final sim = MzSimulation(level)..spawnIndex = level.spawns.length;
        final audio = MzCombatAudio();
        final row = level.rows.first;
        sim.spawn(MzEnemy.common, row, x: 5);
        audio.capture(sim);
        sim.invaders.single.hp = 0;
        sim.advance(1 / 60);
        expect(
          audio.events(sim),
          contains(GameSfx.marusDefeat),
          reason: '$world',
        );
      }
    });

    testWidgets('The map lets you change the sound', (t) async {
      final store = await prepareMenu(t, const Size(390, 844), 1);
      addTearDown(store.dispose);
      await t.pumpWidget(MaterialApp(home: MarusZombiesScreen(store: store)));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(AudioSettingsButton), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });
  });

  // One test for both sizes: the dictionary loads once per process.
  testWidgets('Wordlady: the end lets you copy in both sizes', (t) async {
    for (final (size, scale) in menuProfiles) {
      final store = await prepareMenu(t, size, scale);
      addTearDown(store.dispose);
      await store.prefs.setString(
        'wordle.v1',
        jsonEncode({
          'answer': 'GATOS',
          'guesses': ['PATAS', 'GATOS'],
          'wins': 1,
          'roundId': 'r',
        }),
      );
      String? copied;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = call.arguments['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await t.pumpWidget(MaterialApp(home: WordleScreen(store: store)));
      final copy = find.byKey(const ValueKey('wordle-copy'));
      for (var i = 0; i < 400 && copy.evaluate().isEmpty; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await t.pump(const Duration(milliseconds: 100));
      }
      await t.pump(const Duration(milliseconds: 600));
      expect(copy, findsOneWidget);
      await t.ensureVisible(copy);
      await t.pump(const Duration(milliseconds: 300));
      await waveShot(t, 'wordlady-fin-${size.width.toInt()}');
      expect(t.getSize(copy).height, greaterThanOrEqualTo(48));
      await t.tap(copy);
      await t.pump();
      await t.pump();
      expect(copied, contains('🟩'));
      expect(copied, isNot(contains('GATOS')));
      expect(find.text('Copiado, sin la palabra'), findsOneWidget);
      // Behind the result, the keyboard.
      double key(String text) => t
          .getSize(
            find
                .ancestor(of: find.text(text), matching: find.byType(InkWell))
                .first,
          )
          .width;
      expect(key('⌫'), closeTo(key('ENVIAR'), .5));
      expect(
        _contrast(const Color(0xff9e6d08), Colors.white),
        greaterThanOrEqualTo(4.5),
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    }
  });

  group('Bomber', () {
    test('A refused power goes back; the step travels first', () async {
      final sim = BomberSimulation.network('me')
        ..now = DateTime.now().millisecondsSinceEpoch
        ..receive(
          _duel(
            powers: {
              '1_11': {'type': 'yarn', 'x': 1, 'y': 11, 'availableAt': 1},
            },
          ),
        );
      sim.positions['me'] = const Offset(1.98, 11.5);
      final link = _Link('room', sim)..connected = true;
      link.answer = {'ok': true, 'picked': false};
      await link.pump();
      final at = link.sent.indexOf('pickup');
      expect(at, greaterThan(0));
      expect(link.sent[at - 1], isNot('pickup'));
      expect(link.sent.take(at), contains('motion!'));
      expect(sim.powers, contains('1_11'));
      // Not again on the very next frame.
      link.sent.clear();
      await link.pump();
      expect(link.sent, isNot(contains('pickup')));
    });

    for (final (size, scale) in menuProfiles) {
      testWidgets('Back asks before giving up at $size x$scale', (t) async {
        final store = await prepareMenu(t, size, scale);
        addTearDown(store.dispose);
        final sim = BomberSimulation.network('me');
        await t.pumpWidget(
          MaterialApp(
            home: BomberGameScreen(
              store: store,
              sim: sim,
              room: 'room',
              connect: _Link.new,
            ),
          ),
        );
        sim.receive(_duel());
        await t.pump(const Duration(milliseconds: 50));
        await t.tap(find.byIcon(Icons.arrow_back_rounded));
        await t.pump();
        await t.pump(const Duration(milliseconds: 300));
        expect(find.text('¿Rendirte?'), findsOneWidget);
        await waveShot(t, 'bomber-rendirse-${size.width.toInt()}');
        await t.tap(find.text('Seguir jugando'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 300));
        expect(find.text('¿Rendirte?'), findsNothing);
        expect(find.byType(BomberGameScreen), findsOneWidget);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 5));
      });
    }

    testWidgets('Options pause the music only against the AI', (t) async {
      final store = await prepareMenu(t, const Size(390, 844), 1);
      addTearDown(store.dispose);
      await t.pumpWidget(
        MaterialApp(
          home: BomberGameScreen(
            store: store,
            sim: BomberSimulation.training(),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 50));
      await t.tap(find.byIcon(Icons.tune_rounded));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(GameAudio.instance.gamePaused, isTrue);
      Navigator.of(t.element(find.text('Partida en pausa'))).pop();
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(GameAudio.instance.gamePaused, isFalse);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });
  });

  group('Candy', () {
    SweetGame open() {
      final game = SweetGame(seed: 5);
      game.cells = List.generate(
        81,
        (i) => SweetCell(color: (i % 9 + 2 * (i ~/ 9)) % 6),
      );
      return game;
    }

    test('A beam only breaks the frosting of its own line', () {
      final game = open();
      game.cells[40].special = SweetSpecial.row;
      for (final i in [30, 38, 48]) {
        game.cells[i]
          ..frosting = 2
          ..color = -1;
      }
      expect(game.hammer(40), isTrue);
      // Just after the beam, before any candy falls and makes a match.
      final after = game.frames
          .firstWhere((frame) => frame.phase == SweetPhase.gravity)
          .cells;
      expect(after[38].frosting, 1);
      expect(after[30].frosting, 2);
      expect(after[48].frosting, 2);
    });

    test('One wave takes the frosting or the jelly, not both', () {
      final game = open();
      game.cells[40]
        ..frosting = 1
        ..color = -1
        ..jelly = 1;
      expect(game.hammer(40), isTrue);
      expect(game.cells[40].frosting, 0);
      expect(game.cells[40].jelly, 1);
    });

    testWidgets('Winning level 20 again goes back to the farthest level', (
      t,
    ) async {
      final store = await prepareMenu(t, const Size(390, 844), 1);
      addTearDown(store.dispose);
      final (game, swap) = almostWon(sweetLevels.length);
      expect(game.move(swap[0], swap[1]), isTrue);
      expect(game.won, isTrue);
      await openGame(t, store, game, highest: 27);
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      final go = find.text('Modo infinito · nivel 27');
      expect(go, findsOneWidget);
      await t.ensureVisible(go);
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(go);
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(jsonDecode(store.prefs.getString('sweet.v1')!)['level'], 27);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 20));
    });
  });

  for (final (size, scale) in menuProfiles) {
    testWidgets('Raspes: the wallet keeps the secret at $size x$scale', (
      t,
    ) async {
      final store = await prepareMenu(t, size, scale);
      addTearDown(store.dispose);
      final db = (await t.runAsync(
        () => databaseFactoryMemory.openDatabase('ola5-${size.width}'),
      ))!;
      final repo = ScratchLocalRepository(
        LuckyDatabase(db),
        random: FixedStops([0, 0, 0, 1, 1, 2, 3, 4, 5]),
      );
      await t.pumpWidget(
        MaterialApp(
          home: ScratchScreen(repository: repo, store: store),
        ),
      );
      Future<void> settle() async {
        for (var i = 0; i < 30; i++) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await t.pump(const Duration(milliseconds: 60));
        }
      }

      Finder wallet(int chips) => find.descendant(
        of: find.byKey(const ValueKey('scratch-wallet')),
        matching: find.text('$chips'),
      );
      final primary = find.byKey(const ValueKey('scratch-primary'));
      await settle();
      expect(wallet(500), findsOneWidget);
      await t.tap(primary);
      await settle();
      expect(await t.runAsync(repo.balance), 493);
      expect(wallet(490), findsOneWidget);
      await t.tap(primary);
      await settle();
      expect(wallet(493), findsOneWidget);

      // Almost empty: say so and offer chips, without a storage error.
      await t.runAsync(
        () => repo.storage.transaction((tx) async {
          final wallet = await LocalLuckyWallet.read(tx);
          await LocalLuckyWallet.record.put(tx, {...wallet, 'balance': 4});
        }),
      );
      await t.tap(primary);
      await settle();
      expect(find.byKey(const ValueKey('scratch-error')), findsNothing);
      expect(find.text('Te faltan fichas'), findsOneWidget);
      expect(find.text('Ir a Premios'), findsOneWidget);
      final refill = find.byKey(const ValueKey('scratch-short-refill'));
      await t.ensureVisible(refill);
      await t.pump(const Duration(milliseconds: 300));
      await waveShot(t, 'raspes-sin-fichas-${size.width.toInt()}');
      await t.tap(refill);
      await settle();
      expect(await t.runAsync(repo.balance), greaterThanOrEqualTo(10));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 2));
    });
  }
}
