import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/block_blaster_stage.dart';
import 'package:nuestro_rincon/game.dart';
import 'package:nuestro_rincon/home.dart';
import 'package:nuestro_rincon/store.dart';

import 'menu_test_profiles.dart';
import 'wave_two_shots.dart';

Future<void> _open(WidgetTester t, GameStore store) async {
  await t.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: BlockScreen(store: store),
    ),
  );
  await t.pump(const Duration(seconds: 1));
}

BlockGhost? _ghost(WidgetTester t) => t
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((w) => w.painter)
    .whereType<BlockBoardPainter>()
    .single
    .ghost;

/// Every cell taken except [free].
List<int> _full(Set<int> free) => [
  for (var i = 0; i < 64; i++) free.contains(i) ? 0 : 3,
];

/// One gap of two cells; filling it finishes nothing and ends the game.
void _lastMove(GameStore store) {
  store.game
    ..board = [
      for (var i = 0; i < 64; i++) i < 2 ? 0 : ((i + i ~/ 8).isEven ? 3 : 0),
    ]
    ..tray = [1, 4, 4]
    ..combo = 0;
}

void main() {
  test('A new deal always has a piece with room while one exists', () {
    for (var seed = 0; seed < 60; seed++) {
      // Only the two-block piece fits in this gap.
      final game = BlockGame(random: Random(seed))..board = _full({0, 1});
      game.refill();
      expect(game.over, isFalse, reason: 'seed $seed: ${game.tray}');
      expect(game.tray.whereType<int>(), hasLength(3));
    }
    final stuck = BlockGame(random: Random(1))..board = _full({0});
    stuck.refill();
    expect(stuck.over, isTrue);
  });

  testWidgets('The first mouse drag starts under the cursor', (t) async {
    final store = await prepareMenu(t, const Size(390, 844), 1);
    store.game
      ..board = List.filled(64, 0)
      ..tray = [1, 2, 3];
    await _open(t, store);
    final tile = find.byKey(const ValueKey('tile-35'));
    final step = t.getSize(tile).width;
    final from = t.getCenter(find.byKey(const ValueKey('block-piece-0')));
    final mouse = await t.createGesture(kind: ui.PointerDeviceKind.mouse);
    await mouse.addPointer(location: from);
    addTearDown(mouse.removePointer);
    await t.pump();
    // A quick hand presses and moves before the next frame.
    await mouse.down(from);
    await mouse.moveBy(const Offset(0, -25));
    await t.pump();
    await mouse.moveTo(t.getCenter(tile) + Offset(step / 2, 0));
    await t.pump();
    await mouse.up();
    await t.pump(const Duration(milliseconds: 1200));
    expect(store.game.board[35], greaterThan(0));
    expect(store.game.board[36], greaterThan(0));
    await t.pumpWidget(const SizedBox());
    store.dispose();
  });

  testWidgets('A chosen piece shows its ghost under the mouse', (t) async {
    final store = await prepareMenu(t, const Size(390, 844), 1);
    store.game
      ..board = List.filled(64, 0)
      ..tray = [2, 1, 3];
    await _open(t, store);
    await t.tap(find.byKey(const ValueKey('block-piece-0')));
    await t.pump();
    final mouse = await t.createGesture(kind: ui.PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(t.getCenter(find.byKey(const ValueKey('tile-18'))));
    await t.pump();
    expect(_ghost(t)?.cells, {18, 19, 20});
    // Past the edge: the piece ends where the finger is.
    await mouse.moveTo(t.getCenter(find.byKey(const ValueKey('tile-23'))));
    await t.pump();
    expect(_ghost(t)?.cells, {21, 22, 23});
    await mouse.moveTo(Offset.zero);
    await t.pump();
    expect(_ghost(t), isNull);
    await t.tap(find.byKey(const ValueKey('tile-23')));
    await t.pump();
    expect(
      [
        for (final i in [21, 22, 23]) store.game.board[i],
      ],
      [3, 3, 3],
    );
    await t.pump(const Duration(seconds: 2));
    await t.pumpWidget(const SizedBox());
    store.dispose();
  });

  for (final (size, scale) in menuProfiles) {
    testWidgets('A tie is no record and the way out is in sight '
        '${size.width.toInt()}', (t) async {
      final store = await prepareMenu(t, size, scale);
      _lastMove(store);
      store.game.score = 480;
      // Two blocks are worth 20: exactly the record.
      store.best = 500;
      await _open(t, store);
      await t.ensureVisible(find.byKey(const ValueKey('block-piece-0')));
      await t.tap(find.byKey(const ValueKey('block-piece-0')));
      await t.pump();
      await t.ensureVisible(find.byKey(const ValueKey('tile-0')));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('tile-0')));
      await t.pump();
      expect(store.game.score, 500);
      expect(store.game.over, isTrue);
      await t.pump(const Duration(seconds: 2));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('Nuevo récord'), findsNothing);
      expect(find.textContaining('Récord: 500'), findsOneWidget);
      await waveShot(t, 'block-fin-${size.width.toInt()}');
      Navigator.pop(t.element(find.byType(Dialog)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      final again = find.text('NUEVA PARTIDA');
      await t.drag(find.byType(Scrollable).first, const Offset(0, -900));
      await t.pump(const Duration(milliseconds: 400));
      expect(t.getRect(again).bottom, lessThanOrEqualTo(size.height));
      await waveShot(t, 'block-salida-${size.width.toInt()}');
      await t.tap(again);
      await t.pump(const Duration(seconds: 1));
      expect(store.game.score, 0);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      store.dispose();
    });
  }

  testWidgets('A real record is still announced', (t) async {
    final store = await prepareMenu(t, const Size(390, 844), 1);
    _lastMove(store);
    store.game.score = 490;
    store.best = 500;
    await _open(t, store);
    await t.tap(find.byKey(const ValueKey('block-piece-0')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('tile-0')));
    await t.pump(const Duration(seconds: 2));
    await t.pump(const Duration(milliseconds: 400));
    expect(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.textContaining('Nuevo récord'),
      ),
      findsOneWidget,
    );
    await t.pumpWidget(const SizedBox());
    store.dispose();
  });

  testWidgets('Wide screens open wide, unless you chose otherwise', (t) async {
    for (final choice in [null, false, true]) {
      final store = await prepareMenu(t, const Size(1280, 800), 1);
      if (choice != null) await store.prefs.setBool('ui.blocks.wide', choice);
      await _open(t, store);
      final board = t.getSize(find.byKey(const ValueKey('block-board-area')));
      expect(board.width > 520, choice ?? true, reason: '$choice');
      if (choice == null) await waveShot(t, 'block-ancho');
      await t.pumpWidget(const SizedBox());
      store.dispose();
    }
  });
}
