import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../backend.dart';
import 'bomber_simulation.dart';

class BomberNetwork {
  BomberNetwork(this.id, this.sim);
  final String id;
  final BomberSimulation sim;
  final connection = ValueNotifier<String>('Conectando…');
  final subscriptions = <StreamSubscription<DatabaseEvent>>[];
  DatabaseReference get room =>
      FirebaseDatabase.instance.ref('bomberRooms/$id');
  Timer? timer;
  bool syncing = false, connected = false, closed = false;
  int lastWrite = 0, lastSync = 0, inFlight = 0, rejected = 0;
  int? rivalGoneAt;
  Offset? lastPosition, lastVelocity;

  /// The rival already asked to play again.
  final rematch = ValueNotifier<bool>(false);

  /// Round trip to Firebase in ms, averaged; 0 until the first answer.
  final latency = ValueNotifier<int>(0);

  /// One kept-alive connection: a new one costs two extra round trips.
  static const _checking = 'Comprobando conexión…';
  static final _http = http.Client();
  Future<void>? _closing;
  final pendingPowers = <String>{};
  static Future<Map<String, dynamic>> request(
    String action, {
    String? room,
    Map<String, dynamic> extra = const {},
  }) async {
    final token = await Backend.auth.currentUser?.getIdToken();
    if (token == null) throw Exception('Conecta Google para jugar en línea.');
    final response = await _http
        .post(
          Backend.functionUrl('bomberMatch'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'action': action, 'room': ?room, ...extra}),
        )
        .timeout(const Duration(seconds: 20));
    final body = objectMap(jsonDecode(response.body));
    if (response.statusCode != 200) {
      throw Exception(body['error'] ?? 'No se pudo conectar la partida.');
    }
    return body;
  }

  void start() {
    subscriptions.add(
      FirebaseDatabase.instance.ref('.info/serverTimeOffset').onValue.listen((
        e,
      ) {
        sim.clockOffset = valueNum(e.snapshot.value).toInt();
      }),
    );
    subscriptions.add(
      FirebaseDatabase.instance.ref('.info/connected').onValue.listen((
        e,
      ) async {
        if (closed) return;
        connected = e.snapshot.value == true;
        lastPosition = null;
        connection.value = connected ? '' : 'Reconectando… · 10 s de margen';
        if (!connected || closed) {
          sim.input = Offset.zero;
          return;
        }
        try {
          final presence = room.child('presence/${sim.localId}');
          await presence.onDisconnect().set({
            'online': false,
            'at': ServerValue.timestamp,
          });
          if (closed) return;
          await presence.set({'online': true, 'at': ServerValue.timestamp});
          if (closed) return;
          final snapshot = await room.get();
          if (!closed) {
            sim.receive(objectMap(snapshot.value), resync: true);
          }
        } catch (_) {
          if (!closed) connection.value = 'No pudimos reconectar esta partida.';
        }
      }),
    );
    // Separate branches, so a step of the rival does not resend the arena.
    for (final branch in [
      'members',
      'state',
      'motion',
      'presence',
      'rematch',
    ]) {
      subscriptions.add(
        room
            .child(branch)
            .onValue
            .listen(
              (event) {
                if (closed) return;
                if (branch == 'rematch') {
                  _rematch(objectMap(event.snapshot.value));
                } else if (!event.snapshot.exists) {
                  return;
                } else if (branch == 'presence') {
                  _presence(objectMap(event.snapshot.value));
                } else {
                  sim.receive({branch: event.snapshot.value});
                }
              },
              onError: (_) {
                if (!closed) {
                  connection.value = 'Sin acceso a esta sala. Vuelve al menú.';
                }
              },
            ),
      );
    }
    timer = Timer.periodic(const Duration(milliseconds: 40), (_) => pump());
  }

  Timer? _rematchEnd;

  /// The offer lasts as long as its ticket, and goes if the rival cancels.
  void _rematch(Map<String, dynamic> asked) {
    _rematchEnd?.cancel();
    final left =
        valueNum(asked['until']).toInt() -
        DateTime.now().millisecondsSinceEpoch -
        sim.clockOffset;
    rematch.value = asked['uid'] == sim.rival && left > 0;
    if (rematch.value) {
      _rematchEnd = Timer(Duration(milliseconds: left), () {
        if (!closed) rematch.value = false;
      });
    }
  }

  void _presence(Map<String, dynamic> presence) {
    final rival = objectMap(presence[sim.rival]);
    rivalGoneAt = rival['online'] == false
        ? valueNum(rival['at']).toInt()
        : null;
    if (connected && !sim.finished) {
      connection.value = rivalGoneAt == null
          ? ''
          : 'Tu rival perdió la conexión. Lo esperamos 10 segundos.';
    }
  }

  /// Sends a turn or stop at once and a steady run every 100 ms. Writes do not
  /// wait for each other: Firebase applies them in order.
  Future<void> sendMotion({bool force = false}) async {
    if (closed ||
        !connected ||
        (inFlight >= 6 && !force) ||
        (!sim.playing && sim.status != 'settling') ||
        !sim.alive(sim.localId)) {
      return;
    }
    final p = sim.local,
        velocity = sim.velocities[sim.localId] ?? Offset.zero,
        now = DateTime.now().millisecondsSinceEpoch;
    final turned =
        lastVelocity == null || (velocity - lastVelocity!).distance > .2;
    if (!force &&
        !turned &&
        now - lastWrite < (lastPosition == p ? 1000 : 100)) {
      return;
    }
    lastPosition = p;
    lastVelocity = velocity;
    lastWrite = now;
    inFlight++;
    final clock = Stopwatch()..start();
    try {
      await room.child('motion/${sim.localId}').set({
        'x': p.dx,
        'y': p.dy,
        'gx': p.dx.floor(),
        'gy': p.dy.floor(),
        'cell': cellKey(p.dx.floor(), p.dy.floor()),
        'vx': velocity.dx,
        'vy': velocity.dy,
        'at': ServerValue.timestamp,
      });
      rejected = 0;
      if (closed) return;
      final ms = clock.elapsedMilliseconds;
      latency.value = latency.value == 0
          ? ms
          : (latency.value * .8 + ms * .2).round();
    } catch (_) {
      // Say it again at once: a refused stop would leave the rival seeing a run.
      lastVelocity = null;
      // Two writes that arrive together can look like a jump, and the next one
      // fixes it. Only a run of refusals means the server disagrees.
      if (++rejected >= 5) await _recover();
    } finally {
      inFlight--;
    }
  }

  Future<void> _recover() async {
    rejected = 0;
    if (closed) return;
    try {
      final snapshot = await room.child('motion/${sim.localId}').get();
      if (!closed && snapshot.exists) {
        sim.receive({
          'motion': {sim.localId: snapshot.value},
        }, resync: true);
      }
    } catch (_) {}
  }

  /// Just inside the .6 of the server, so an edge step is not refused.
  static const pickupReach = .55;
  int _powerRetryAt = 0;
  void _returnPower(String cell) {
    sim.returnPower(cell);
    _powerRetryAt = DateTime.now().millisecondsSinceEpoch + 400;
  }

  @visibleForTesting
  Future<Map<String, dynamic>> send(
    String action, [
    Map<String, dynamic> extra = const {},
  ]) => request(action, room: id, extra: extra);

  Future<void> pump() async {
    if (closed || !connected || sim.finished) return;
    unawaited(sendMotion());
    unawaited(_sync());
    final k = cellKey(sim.local.dx.floor(), sim.local.dy.floor());
    final item = objectMap(sim.powers[k]);
    final now = DateTime.now().millisecondsSinceEpoch;
    if (sim.playing &&
        item.isNotEmpty &&
        valueNum(item['availableAt']) <= sim.now &&
        (sim.local - Offset(valueNum(item['x']) + .5, valueNum(item['y']) + .5))
                .distance <
            pickupReach &&
        now >= _powerRetryAt &&
        pendingPowers.add(k)) {
      sim.takePower(k);
      try {
        // The server measures from the last step it knows: tell it first.
        await sendMotion(force: true);
        final answer = await send('pickup', {'cell': k});
        if (answer['picked'] == false) _returnPower(k);
      } catch (_) {
        _returnPower(k);
      } finally {
        pendingPowers.remove(k);
      }
    }
  }

  /// Firebase pushes changes by itself; asking is only for what is late.
  Future<void> _sync() async {
    final now = DateTime.now().millisecondsSinceEpoch,
        urgent = sim.overdue(sim.now) || rivalGoneAt != null;
    if (syncing || now - lastSync < (urgent ? 1000 : 8000)) return;
    syncing = true;
    lastSync = now;
    try {
      await request('sync', room: id);
      if (!closed && connection.value == _checking) connection.value = '';
    } catch (_) {
      if (!closed) connection.value = _checking;
    } finally {
      syncing = false;
    }
  }

  /// The bomb is on the board before the server answers; a refusal removes it.
  Future<void> bomb() async {
    if (!connected) throw Exception('Sin conexión. Espera a reconectar.');
    final cell = cellKey(sim.local.dx.floor(), sim.local.dy.floor());
    final random = Random.secure(),
        nonce = List.generate(
          16,
          (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
        ).join();
    if (!sim.predictBomb(nonce)) return;
    // The server checks the tile against the last step it knows.
    unawaited(sendMotion(force: true));
    try {
      await request('bomb', room: id, extra: {'id': nonce, 'cell': cell});
    } catch (_) {
      if (!closed) sim.dropBomb(nonce);
      rethrow;
    }
  }

  Future<void> close() => _closing ??= _close();

  Future<void> _close() async {
    closed = true;
    timer?.cancel();
    _rematchEnd?.cancel();
    for (final s in subscriptions) {
      await s.cancel();
    }
    try {
      await room.child('presence/${sim.localId}').set({
        'online': false,
        'at': ServerValue.timestamp,
      });
      await room.child('presence/${sim.localId}').onDisconnect().cancel();
    } catch (_) {}
    connection.dispose();
    latency.dispose();
    rematch.dispose();
  }
}
