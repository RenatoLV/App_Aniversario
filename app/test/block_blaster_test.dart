import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/block_blaster_stage.dart';
import 'package:nuestro_rincon/game.dart';
import 'package:nuestro_rincon/home.dart';
import 'package:nuestro_rincon/store.dart';

import 'menu_test_profiles.dart';

const _shots = String.fromEnvironment('BLOCK_SHOTS');

/// Rows [rows] miss only their first two cells, where a two-block piece goes.
void _almost(BlockGame game, List<int> rows, {int score = 0}) {
  game
    ..board = [
      for (var i = 0; i < 64; i++)
        rows.contains(i ~/ 8) && i % 8 > 1 ? 2 + i % 6 : 0,
    ]
    ..tray = [1, 4, 6]
    ..score = score
    ..combo = 0;
}

Future<void> _show(WidgetTester t, GameStore store, {bool still = false}) =>
    t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: still),
          child: child!,
        ),
        home: BlockScreen(store: store),
      ),
    );

Future<void> _drop(WidgetTester t, int slot, int cell) async {
  await t.tap(find.byKey(ValueKey('block-piece-$slot')));
  await t.pump();
  await t.tap(find.byKey(ValueKey('tile-$cell')));
  await t.pump();
}

void main() {
  test('A piece snaps to the nearest free spot, and only if it is close', () {
    final game = BlockGame()..board = List.filled(64, 0);
    expect(BlockGhost.snap(game, 1, 2.4, 3.3), 3 * 8 + 2);
    game.board[3 * 8 + 2] = 1;
    // (2, 3) is taken: the next one is (3, 3).
    expect(BlockGhost.snap(game, 1, 2.6, 3.1), 3 * 8 + 3);
    expect(BlockGhost.snap(game, 1, -1.5, 3), isNull);
  });

  test('The preview lights the lines that the piece would finish', () {
    final game = BlockGame();
    _almost(game, [5]);
    expect(BlockGhost(game, 1, 0, 5).lines, {for (var i = 40; i < 48; i++) i});
    expect(BlockGhost(game, 1, 0, 2).lines, isEmpty);
  });

  test('Points change the stage of the board', () {
    expect(blockStageOf(0), 0);
    expect(blockStageOf(999), 0);
    expect(blockStageOf(1000), 1);
    expect(blockStageOf(99999), blockStages.length - 1);
  });

  // The whole board used to shake sideways for 1.1 s on every piece.
  testWidgets('Placing a piece never moves the board', (t) async {
    final store = await prepareMenu(t, const Size(390, 844), 1);
    store.game
      ..board = List.filled(64, 0)
      ..tray = [1, 2, 3];
    await _show(t, store);
    final inner = find.byKey(const ValueKey('tile-0'));
    final home = t.getTopLeft(inner);
    await _drop(t, 0, 20);
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 40));
      expect(t.getTopLeft(inner), home);
    }
    expect(t.binding.transientCallbackCount, lessThan(20));
    await t.pumpWidget(const SizedBox());
    store.dispose();
  });

  testWidgets('A double clear pushes the board briefly, unless reduced', (
    t,
  ) async {
    for (final still in [false, true]) {
      final store = await prepareMenu(t, const Size(390, 844), 1);
      _almost(store.game, [4, 5]);
      store.game.tray = [4, 1, 1];
      await _show(t, store, still: still);
      final inner = find.byKey(const ValueKey('tile-0'));
      final home = t.getTopLeft(inner);
      await _drop(t, 0, 32);
      expect(store.game.lastClearedCount, 2);
      var most = 0.0;
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 40));
        most = [most, (t.getTopLeft(inner) - home).distance]
            .reduce((a, b) => a > b ? a : b);
      }
      expect(most, still ? 0 : inInclusiveRange(.5, 4));
      await t.pump(const Duration(milliseconds: 200));
      expect(t.getTopLeft(inner), home);
      await t.pumpWidget(const SizedBox());
      store.dispose();
    }
  });

  testWidgets('Every scene paints and fits on both phones', (t) async {
    if (_shots.isNotEmpty) await t.runAsync(_loadFonts);
    for (final (size, scale) in menuProfiles) {
      for (final (name, rows, piece, cell, score, times) in [
        ('coloca', <int>[], 6, 34, 120, [60, 300]),
        ('una', [5], 1, 40, 300, [160, 300, 520]),
        ('dos', [4, 5], 4, 32, 940, [160, 320, 560]),
        ('tres', [3, 4, 5], 3, 24, 2300, [200, 560, 1000, 1600]),
      ]) {
        final store = await prepareMenu(t, size, scale);
        _almost(store.game, rows, score: score);
        if (name == 'tres') {
          for (final row in rows) {
            store.game.board[row * 8 + 1] = 5;
          }
        }
        store.game.tray = [piece, 4, 6];
        store.best = 5000;
        await _show(t, store);
        await t.pump(const Duration(seconds: 1));
        expect(
          t.getSize(find.byKey(const ValueKey('block-piece-0'))).shortestSide,
          greaterThanOrEqualTo(48),
        );
        await t.ensureVisible(find.byKey(const ValueKey('block-piece-0')));
        await t.pump();
        await t.tap(find.byKey(const ValueKey('block-piece-0')));
        await t.pump();
        await t.ensureVisible(find.byKey(ValueKey('tile-$cell')));
        await t.pump();
        await t.tap(find.byKey(ValueKey('tile-$cell')));
        await t.pump();
        expect(store.game.lastClearedCount, rows.length);
        var at = 0;
        for (final ms in times) {
          await t.pump(Duration(milliseconds: ms - at));
          at = ms;
          expect(t.takeException(), isNull);
          await _capture(t, '$name-${size.width.round()}-$ms');
        }
        await t.pump(const Duration(seconds: 3));
        await t.pumpWidget(const SizedBox());
        store.dispose();
      }
    }
  });

  testWidgets('Dragging shows the ghost and the promised line', (t) async {
    final store = await prepareMenu(t, const Size(390, 844), 1);
    _almost(store.game, [5], score: 5200);
    store.game.combo = 3;
    store.best = 9000;
    await _show(t, store);
    await t.pump(const Duration(seconds: 1));
    final tile = find.byKey(const ValueKey('tile-40'));
    final step = t.getSize(tile).width;
    final gesture = await t.startGesture(
      t.getCenter(find.byKey(const ValueKey('block-piece-0'))),
    );
    await t.pump();
    await gesture.moveBy(const Offset(0, -30));
    await t.pump();
    await gesture.moveTo(
      t.getCenter(tile) + Offset(step / 2 + 6, step / 2 + 44),
    );
    await t.pump(const Duration(milliseconds: 200));
    await _capture(t, 'arrastre');
    await gesture.up();
    await t.pump();
    expect(store.game.lastClearedRows, [5]);
    expect(find.text('Racha x4'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    await t.pumpWidget(const SizedBox());
    store.dispose();
  });

  testWidgets('Without moves the board goes grey and then says so', (t) async {
    final store = await prepareMenu(t, const Size(390, 844), 1);
    // Checkerboard with one gap of two cells.
    store.game
      ..board = [
        for (var i = 0; i < 64; i++) (i + i ~/ 8).isEven || i == 1 ? 3 : 0,
      ]
      ..tray = [1, 4, 4];
    store.game.board[0] = 0;
    store.game.board[1] = 0;
    await _show(t, store);
    await _drop(t, 0, 0);
    expect(store.game.over, isTrue);
    await t.pump(const Duration(milliseconds: 700));
    expect(find.text('Otra partida'), findsNothing);
    await _capture(t, 'fin');
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Otra partida'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    store.dispose();
  });
}

Future<void> _loadFonts() async {
  final manifest = await rootBundle.loadStructuredData(
    'FontManifest.json',
    (s) async => s,
  );
  for (final match in RegExp(
    r'"family":"([^"]+)","fonts":\[(.*?)\]\}',
  ).allMatches(manifest)) {
    final loader = FontLoader(match[1]!);
    for (final asset in RegExp(r'"asset":"([^"]+)"').allMatches(match[2]!)) {
      loader.addFont(rootBundle.load(asset[1]!));
    }
    await loader.load();
  }
}

Future<void> _capture(WidgetTester t, String name) async {
  if (_shots.isEmpty) return;
  final view = t.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  await t.runAsync(() async {
    final image = await layer.toImage(view.paintBounds);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_shots/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    image.dispose();
  });
}
