import 'dart:async';

import 'package:flutter/material.dart';
import 'backend.dart';
import 'coin_badge.dart';

List<Map<String, dynamic>> rankGameScores(
  List<Map<String, dynamic>> scores,
  String gameId,
) {
  // One damaged document must not hide everybody else's record.
  final rows = scores
      .where((row) => row['game'] == gameId && row['score'] is num)
      .toList();
  rows.sort((a, b) {
    final rank = (b['score'] as num).compareTo(a['score'] as num);
    if (rank != 0) return rank;
    return _name(a).toLowerCase().compareTo(_name(b).toLowerCase());
  });
  return rows;
}

String _name(Map<String, dynamic> row) => switch (row['nickname']) {
  final String name when name.isNotEmpty => name,
  _ => 'Jugador',
};

/// Con el mismo puntaje se comparte el puesto: 1, 2, 2, 4.
List<int> leaderboardPlaces(List<Map<String, dynamic>> ranked) {
  final places = <int>[];
  for (var i = 0; i < ranked.length; i++) {
    final tied = i > 0 && ranked[i]['score'] == ranked[i - 1]['score'];
    places.add(tied ? places[i - 1] : i + 1);
  }
  return places;
}

String leaderboardUnit(String gameId) => switch (gameId) {
  'wordlady' || 'bomber-miau' => 'victorias',
  'marus-zombies' => 'estrellas',
  'football' => 'goles seguidos',
  _ => 'puntos',
};

class GameLeaderboardDialog extends StatefulWidget {
  final String gameId, title;
  final Stream<HighscoreView>? scoresStream;

  /// Envía el récord local; conviene esperarlo antes de pedir el puesto.
  final Future<Object?> Function()? sendScores;
  final VoidCallback? onSignIn;
  const GameLeaderboardDialog({
    super.key,
    required this.gameId,
    required this.title,
    this.scoresStream,
    this.sendScores,
    this.onSignIn,
  });

  @override
  State<GameLeaderboardDialog> createState() => _GameLeaderboardDialogState();
}

class _GameLeaderboardDialogState extends State<GameLeaderboardDialog> {
  late Future<void> _sent = _send();
  late Stream<HighscoreView>? _scores = _watch();
  late Future<({int score, int place})?> _own = _rank();
  int _tries = 0;

  /// Without a connection the list has its own error; never wait for long.
  Future<void> _send() async {
    try {
      await widget.sendScores?.call().timeout(const Duration(seconds: 12));
    } catch (error) {
      AccessFailure.capture('enviar-récords', error);
    }
  }

  Stream<HighscoreView>? _watch() {
    final source =
        widget.scoresStream ??
        (Backend.uid == null
            ? null
            : Backend.watchHighscores(gameId: widget.gameId));
    return source?.handleError((Object error, StackTrace stack) {
      AccessFailure.capture('clasificación', error);
      Error.throwWithStackTrace(error, stack);
    });
  }

  Future<({int score, int place})?> _rank() async {
    if (Backend.uid == null) return null;
    try {
      await _sent;
      return await Backend.personalRank(widget.gameId);
    } catch (error) {
      AccessFailure.capture('puesto', error);
      return null; // La lista ya muestra su propio error y Reintentar.
    }
  }

  void _retry() => setState(() {
    _tries++;
    _sent = _send();
    _scores = Stream.fromFuture(
      _sent,
    ).asyncExpand((_) => mounted ? _watch() : null);
    _own = _rank();
  });

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text('Clasificación · ${widget.title}'),
    content: SizedBox(
      width: 340,
      child: _scores == null
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Inicia sesión para guardar tus récords y competir con todos los jugadores desde celular o PC.',
                ),
                if (widget.onSignIn case final signIn?) ...[
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: () {
                      Navigator.pop(context);
                      signIn();
                    },
                    icon: const Icon(Icons.login_rounded),
                    label: const Text('Iniciar sesión'),
                  ),
                ],
              ],
            )
          : StreamBuilder<HighscoreView>(
              key: ValueKey(_tries),
              stream: _scores,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        AccessFailure.from(snapshot.error!) ==
                                AccessFailure.offline
                            ? 'No hay conexión ahora mismo. Tu récord sigue guardado aquí.'
                            : 'No pudimos actualizar la clasificación.',
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _retry,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Reintentar'),
                      ),
                    ],
                  );
                }
                final rows = rankGameScores(
                  snapshot.data?.rows ?? [],
                  widget.gameId,
                );
                if (rows.isEmpty &&
                    snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (rows.isEmpty) {
                  return const Text(
                    'Todavía no hay récords de este juego. ¡Sé el primero!',
                  );
                }
                final places = leaderboardPlaces(rows);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      snapshot.data!.cached
                          ? 'Los 50 mejores · Copia guardada, sin conexión'
                          : 'Los 50 mejores · En vivo',
                      style: const TextStyle(fontSize: 12),
                    ),
                    if (Backend.uid != null &&
                        !rows.any((r) => r['user_id'] == Backend.uid))
                      FutureBuilder<({int score, int place})?>(
                        future: _own,
                        builder: (_, score) => score.data == null
                            ? const SizedBox.shrink()
                            : Text(
                                'Tu puesto: ${score.data!.place} · ${chileanNumber(score.data!.score)} ${leaderboardUnit(widget.gameId)}',
                                textAlign: TextAlign.center,
                              ),
                      ),
                    const SizedBox(height: 12),
                    for (final (index, row) in rows.indexed) ...[
                      if (index > 0) const Divider(height: 1),
                      ListTile(
                        leading: Text(
                          '${places[index]}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        title: Text(
                          '${_name(row)}${row['user_id'] == Backend.uid ? ' · tú' : ''}',
                        ),
                        subtitle: Text(
                          '${chileanNumber((row['score'] as num).toInt())} ${leaderboardUnit(widget.gameId)}',
                        ),
                        tileColor: row['user_id'] == Backend.uid
                            ? const Color(0xffe1eee7)
                            : null,
                      ),
                    ],
                  ],
                );
              },
            ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cerrar'),
      ),
    ],
  );
}
