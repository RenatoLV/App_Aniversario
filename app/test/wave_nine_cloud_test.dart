import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/bloc_drawing.dart';
import 'package:nuestro_rincon/card_reveal_art.dart';
import 'package:nuestro_rincon/game_leaderboard.dart';
import 'package:nuestro_rincon/local_vault.dart';
import 'package:nuestro_rincon/match3.dart';
import 'package:nuestro_rincon/meme_cards.dart';
import 'package:nuestro_rincon/progress_sync.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:nuestro_rincon/trade_merge.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'menu_test_profiles.dart';

class _FullVault extends PrefsVault {
  _FullVault(super.prefs);
  bool full = false;
  @override
  Future<void> write(String key, String value) =>
      full ? throw StateError('QuotaExceededError') : super.write(key, value);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'A memory that did not fit is not called kept, nor left twice',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final vault = _FullVault(prefs);
      final store = GameStore(prefs, vault: vault);
      addTearDown(store.dispose);
      vault.full = true;
      final photo = base64Encode(Uint8List(64));
      PocketNote note() =>
          store.newNote('foto', mediaKind: 'photo')..imageBase64 = photo;
      await expectLater(store.pinNote(note()), throwsStateError);
      expect(store.notes, isEmpty);
      vault.full = false;
      await store.pinNote(note());
      expect(store.notes, hasLength(1));
    },
  );

  test('Ascenso, Fútbol and clothes count as progress', () {
    String save({
      int leap = 0,
      int goals = 0,
      List<String> clothes = const [],
    }) => jsonEncode({
      'leap.best': leap,
      'rincon.v1': jsonEncode({
        'footballGoals': goals,
        'catCare': {'ownedClothes': clothes},
      }),
    });
    final base = ProgressSummary.fromPayload(save());
    for (final better in [
      save(leap: 900),
      save(goals: 3),
      save(clothes: ['crown']),
    ]) {
      expect(ProgressSummary.fromPayload(better).advancesBeyond(base), isTrue);
    }
    expect(
      ProgressSummary.fromPayload(
        save(leap: 900),
      ).advancesBeyond(ProgressSummary.fromPayload(save(goals: 3))),
      isFalse,
    );
  });

  test('A rarity of a newer version does not break a trade', () {
    String save(Map<String, Object> core) =>
        jsonEncode({'rincon.v1': jsonEncode(core)});
    final merged = mergeTradeReceipts(
      save({
        'cardVariants': {'1:common:normal': 2, '2:prismatic:normal': 1},
      }),
      save({
        'cardVariants': {'1:common:normal': 2, '2:prismatic:normal': 1},
        'tradeReceipts': {
          't': {'outgoing': '1:common:normal', 'incoming': '3:rare:normal'},
        },
      }),
    );
    final core = jsonDecode(jsonDecode(merged)['rincon.v1'] as String) as Map;
    expect(core['cardVariants']['2:prismatic:normal'], 1);
    expect(core['cardVariants']['3:rare:normal'], 1);
  });

  test('Names read well and none is repeated', () {
    expect(memeNames.toSet(), hasLength(memeNames.length));
    expect(memeNames.where((n) => n.contains('}')), isEmpty);
    expect(leaderboardUnit('wordlady', 1), 'victoria');
    expect(leaderboardUnit('wordlady', 2), 'victorias');
  });

  test('A wrapped sweet stays wrapped until its second blast', () {
    var seen = 0;
    for (var seed = 1; seed < 60; seed++) {
      final g = SweetGame(seed: seed);
      final move = g.possibleMove;
      if (move == null) continue;
      g.cells[move[0]].special = SweetSpecial.wrapped;
      g.move(move[0], move[1]);
      final second = g.frames.indexWhere(
        (f) => f.caption.contains('Segunda explosión'),
      );
      if (second < 1) continue;
      if (g.frames[second - 1].cells.any(
        (c) => c.special == SweetSpecial.wrapped,
      )) {
        seen++;
      }
    }
    expect(seen, greaterThan(0));
  });

  testWidgets('The seal says new for a new version of an owned card', (
    t,
  ) async {
    await t.pumpWidget(
      const MaterialApp(home: Center(child: CopySeal(3, fresh: true))),
    );
    expect(find.text('NUEVA'), findsOneWidget);
  });

  for (final (size, scale) in menuProfiles) {
    testWidgets('Undoing with another finger keeps the line at $size', (
      t,
    ) async {
      final store = await prepareMenu(t, size, scale);
      addTearDown(store.dispose);
      await t.pumpWidget(const MaterialApp(home: BlocDrawingDialog()));
      await t.pump();
      final paper = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is BlocDrawingPainter,
      );
      final pen = await t.startGesture(t.getCenter(paper));
      await pen.moveBy(const Offset(10, 10));
      await t.pump();
      await t.tap(find.byIcon(Icons.undo));
      await t.pump();
      await pen.moveBy(const Offset(10, 10));
      await t.pump();
      expect(t.takeException(), isNull);
      await pen.up();
      await t.pumpWidget(const SizedBox());
    });
  }
}
