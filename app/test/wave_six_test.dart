import 'dart:convert';
import 'dart:io';
import 'dart:ui' show PictureRecorder;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/app_state.dart';
import 'package:nuestro_rincon/cat_care_art.dart';
import 'package:nuestro_rincon/bomber/bomber_match.dart';
import 'package:nuestro_rincon/bomber/bomber_simulation.dart';
import 'package:nuestro_rincon/cat_care_screen.dart';
import 'package:nuestro_rincon/cat_character.dart';
import 'package:nuestro_rincon/football_screen.dart';
import 'package:nuestro_rincon/lucky_palace/casino_balance_badge.dart';
import 'package:nuestro_rincon/lucky_palace/data/local_lucky_wallet.dart';
import 'package:nuestro_rincon/lucky_palace/data/lucky_mirror.dart';
import 'package:nuestro_rincon/marus_zombies/mz_game_screen.dart';
import 'package:nuestro_rincon/marus_zombies/mz_levels.dart';
import 'package:nuestro_rincon/marus_zombies/mz_painter.dart';
import 'package:nuestro_rincon/marus_zombies/mz_progress.dart';
import 'package:nuestro_rincon/marus_zombies/mz_simulation.dart';
import 'package:nuestro_rincon/patio_weather.dart';
import 'package:nuestro_rincon/sprite_cache.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'menu_test_profiles.dart';

/// One frame of a 120 Hz screen.
const _frame = Duration(microseconds: 8333);

void main() {
  testWidgets('Bomber keeps real time on a 120 Hz screen', (t) async {
    final store = await prepareMenu(t, const Size(390, 844), 1);
    addTearDown(store.dispose);
    final sim = BomberSimulation.training();
    await t.pumpWidget(
      MaterialApp(
        home: BomberGameScreen(store: store, sim: sim),
      ),
    );
    await t.pump(_frame);
    final from = sim.now;
    for (var i = 0; i < 600; i++) {
      await t.pump(_frame);
    }
    // Five seconds; rounding every frame lost two tenths of them.
    expect(sim.now - from, closeTo(5000, 20));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Zombies does not repaint frames where nothing happened', (
    t,
  ) async {
    final store = await prepareMenu(t, const Size(844, 390), 1);
    addTearDown(store.dispose);
    final sim = MzSimulation(const MzLevel(1));
    await t.pumpWidget(
      MaterialApp(
        home: MzGameScreen(
          sim: sim,
          progress: MzProgress(store.prefs),
          store: store,
        ),
      ),
    );
    await t.pump(_frame);
    final board = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is MzBoardPainter,
    );
    var paints = 0, steps = 0;
    (t.widget<CustomPaint>(board).painter! as MzBoardPainter).addListener(
      () => paints++,
    );
    for (var i = 0; i < 120; i++) {
      final before = sim.time;
      await t.pump(_frame);
      if (sim.time != before) steps++;
    }
    expect(steps, inInclusiveRange(55, 62));
    expect(paints, lessThanOrEqualTo(steps + 1));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Football rests between shots', (t) async {
    final store = await prepareMenu(t, const Size(390, 844), 1);
    addTearDown(store.dispose);
    await t.pumpWidget(
      MaterialApp(
        home: FootballScreen(store: store, weather: PatioWeather(store.prefs)),
      ),
    );
    await t.pump(const Duration(seconds: 1));
    final state = t.state<State<FootballScreen>>(find.byType(FootballScreen));
    expect((state as dynamic).ticker as Ticker, isA<Ticker>());
    expect(((state as dynamic).ticker as Ticker).muted, isTrue);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('The bath is still until somebody washes', (t) async {
    final store = await prepareMenu(t, const Size(390, 844), 1);
    addTearDown(store.dispose);
    await t.pumpWidget(
      MaterialApp(
        home: CatCareScreen(store: store, initialRoom: HouseRoom.bath),
      ),
    );
    double phase() => t
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<BathScenePainter>()
        .single
        .phase;
    await t.pump(const Duration(milliseconds: 300));
    final rest = phase();
    await t.pump(const Duration(milliseconds: 300));
    expect(phase(), rest);
    // Soap on the cat: now there is foam to move.
    final cat = t.getCenter(find.byType(CatActor).first);
    final hand = await t.startGesture(cat);
    await hand.moveBy(const Offset(30, 0));
    await hand.moveBy(const Offset(-30, 10));
    await t.pump(const Duration(milliseconds: 50));
    final washing = phase();
    await t.pump(const Duration(milliseconds: 300));
    expect(phase(), isNot(washing));
    await hand.up();
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('The menu shows chips without opening the casino', (t) async {
    SharedPreferences.setMockInitialValues({
      'lucky.menu.v1': jsonEncode({'chips': 320, 'wheel': '2026-01-02'}),
    });
    final prefs = await SharedPreferences.getInstance();
    LuckyMirror.restore(prefs);
    await t.pumpWidget(
      const MaterialApp(home: Scaffold(body: CasinoBalanceBadge())),
    );
    expect(find.text('320'), findsOneWidget);
    expect(LuckyMirror.changes.value!.wheelDay, '2026-01-02');
    // Whoever opens the casino keeps the copy up to date.
    await t.runAsync(() async {
      final db = await databaseFactoryMemory.openDatabase('mirror');
      LuckyMirror.watch(db);
      await LocalLuckyWallet.record.put(db, {'balance': 75});
      await LuckyMirror.wheel.put(db, {'day': '2026-01-03'});
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await t.pump();
    expect(find.text('75'), findsOneWidget);
    expect(jsonDecode(prefs.getString('lucky.menu.v1')!), {
      'chips': 75,
      'wheel': '2026-01-03',
    });
    await t.pumpWidget(const SizedBox());
  });

  test('The vocabulary needs no cleaning at run time', () {
    final words = const LineSplitter()
        .convert(File('assets/wordle_expanded.txt').readAsStringSync())
        .where((word) => word.isNotEmpty);
    expect(words.length, greaterThan(8000));
    expect(words.where((w) => !RegExp(r'^[A-ZÑ]{5}$').hasMatch(w)), isEmpty);
  });

  testWidgets('Nothing asks the cloud while the app is behind', (t) async {
    expect(appOnScreen, isTrue);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
    expect(appOnScreen, isFalse);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
    expect(appOnScreen, isTrue);
  });

  testWidgets('Repeated drawings are painted once and stay in their budget', (
    t,
  ) async {
    final cache = SpriteCache(maxBytes: 200000);
    var drawn = 0;
    void frame(int kinds) {
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      cache.begin(canvas);
      for (var i = 0; i < kinds; i++) {
        cache.paint(canvas, i, const Rect.fromLTWH(0, 0, 40, 40), (c) {
          drawn++;
          c.drawCircle(const Offset(20, 20), 18, Paint());
        });
      }
      recorder.endRecording().dispose();
    }

    for (var i = 0; i < 10; i++) {
      frame(3);
    }
    expect(drawn, 3);
    frame(30);
    expect(cache.bytes, lessThanOrEqualTo(200000));
    cache.clear();
    expect(cache.length, 0);
  });
}
