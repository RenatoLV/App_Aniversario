import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/bloc_people.dart';
import 'package:nuestro_rincon/backend.dart';
import 'package:nuestro_rincon/game_leaderboard.dart';

void main() {
  testWidgets('Redibujar no repite la búsqueda y escribir la agrupa', (
    t,
  ) async {
    final asked = <String>[];
    final never = Completer<QuerySnapshot<Map<String, dynamic>>>();
    Future<void> show(String query) => t.pumpWidget(
      PeopleSearch(
        query: query,
        search: (text) {
          asked.add(text);
          return never.future;
        },
        builder: (_, _) => const SizedBox(),
      ),
    );
    await show('');
    await show('');
    expect(asked, ['']);
    for (final text in ['m', 'ma', 'mar', 'maru']) {
      await show(text);
      await t.pump(const Duration(milliseconds: 50));
    }
    await t.pump(const Duration(milliseconds: 400));
    expect(asked, ['', 'maru']);
    await t.pumpWidget(const SizedBox());
  });

  test('Los empates comparten puesto', () {
    expect(
      leaderboardPlaces([
        for (final score in [9, 7, 7, 3]) {'score': score},
      ]),
      [1, 2, 2, 4],
    );
  });

  for (final (size, scale) in [
    (const Size(320, 640), 2.0),
    (const Size(390, 844), 1.0),
  ]) {
    testWidgets('La clasificación con error ofrece Reintentar en $size', (
      t,
    ) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final scores = StreamController<HighscoreView>.broadcast();
      await t.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: GameLeaderboardDialog(
            gameId: 'football',
            title: 'Fútbol de patitas',
            scoresStream: scores.stream,
          ),
        ),
      );
      scores.addError(TimeoutException('sin red'));
      await t.pump();
      await t.pump();
      final retry = find.ancestor(
        of: find.text('Reintentar'),
        matching: find.byWidgetPredicate((w) => w is FilledButton),
      );
      await t.ensureVisible(retry);
      await t.pump();
      expect(retry.hitTestable(), findsOneWidget);
      expect(t.getSize(retry).height, greaterThanOrEqualTo(48));
      await t.tap(retry);
      await t.pump();
      scores.add((cached: false, rows: [
        for (var i = 0; i < 12; i++)
          {
            'user_id': '$i',
            'game': 'football',
            'nickname': 'Jugador con nombre $i',
            'score': 40 - i,
          },
      ]));
      await t.pump();
      await t.pump();
      expect(find.text('40 goles seguidos'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      unawaited(scores.close());
    });
  }
}
