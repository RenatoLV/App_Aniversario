// Preferencias en memoria: cada caso parte de cero.
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:nuestro_rincon/backend.dart';
import 'package:nuestro_rincon/bomber/bomber_config.dart';
import 'package:nuestro_rincon/bomber/bomber_network.dart';
import 'package:nuestro_rincon/bomber/bomber_simulation.dart';
import 'package:nuestro_rincon/progress_sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Código real de la app contra emuladores locales. Se corre con
/// `node tool/firebase_tests/run_client.cjs`; ver
/// `docs/sistema/guardado-y-nube.md`.
const _room = 'abcdefghijABCDEFGHIJ';

Future<String> _account({String nickname = 'Lady', String? room}) async {
  await FirebaseAuth.instance.signOut();
  Backend.space = null;
  final user = (await FirebaseAuth.instance.signInAnonymously()).user!;
  await user.updateDisplayName('Nombre Real De Google');
  await Backend.profile.set({'nickname': nickname, 'spaceId': ?room});
  return user.uid;
}

Future<Map<String, dynamic>?> _score(String uid, String game) async =>
    (await Backend.db.collection('game_scores').doc('${uid}_$game').get())
        .data();

Future<void> _settle() => Future<void>.delayed(const Duration(seconds: 1));

/// Medición opcional que se imprime junto al caso.
String? _detail;

final _tests = <String, Future<void> Function()>{};
void test(String name, Future<void> Function() body) => _tests[name] = body;
void expect(Object? actual, Object? expected, {String? reason}) {
  if (actual != expected) {
    throw StateError('${reason ?? ''} esperaba <$expected>, llegó <$actual>');
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _register();
  final results = <Map<String, Object?>>[];
  try {
    // El proyecto demo-* no existe en Google: nada puede llegar a producción.
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'demo',
        appId: '1:1:web:1',
        messagingSenderId: '1',
        projectId: 'demo-cumplemes',
        databaseURL: 'https://demo-cumplemes-default-rtdb.firebaseio.com',
        storageBucket: 'demo-cumplemes.appspot.com',
      ),
    );
    await FirebaseAuth.instance.useAuthEmulator('127.0.0.1', 9099);
    FirebaseFirestore.instance.useFirestoreEmulator('127.0.0.1', 8186);
    await FirebaseStorage.instance.useStorageEmulator('127.0.0.1', 9199);
    FirebaseDatabase.instance.useDatabaseEmulator('127.0.0.1', 9000);
    Backend.functionsEmulator = Uri.parse(
      'http://127.0.0.1:5001/demo-cumplemes/us-central1/',
    );
    Backend.configured = true;
    final only = Uri.base.queryParameters['only'] ?? '';
    for (final entry in _tests.entries.where((e) => e.key.contains(only))) {
      Object? failure;
      try {
        await entry.value().timeout(const Duration(seconds: 25));
      } catch (error) {
        failure = error;
      }
      results.add({
        'name': entry.key,
        'error': failure?.toString(),
        'detail': _detail,
      });
      _detail = null;
    }
  } catch (error) {
    results.add({'name': 'Arranque', 'error': '$error'});
  }
  await http.post(Uri.parse('/results'), body: jsonEncode(results));
}

void _register() {
  test('El récord usa el apodo aunque el perfil aún no haya cargado', () async {
    final uid = await _account();
    await Backend.submitHighscore('blocks-v1', 700);
    expect((await _score(uid, 'blocks-v1'))?['nickname'], 'Lady');
  });

  test('Un puntaje menor nunca baja el récord', () async {
    final uid = await _account();
    await Backend.submitHighscore('wordlady', 9);
    await Backend.submitHighscore('wordlady', 4);
    expect((await _score(uid, 'wordlady'))?['score'], 9);
  });

  test('Cada juego con récord puede publicarlo', () async {
    final uid = await _account();
    for (final game in [
      'blocks-v1',
      'wordlady',
      'candy-churu-cat',
      'ascenso-maruzon',
      'miau-invaders',
      'marus-zombies',
      'football',
      'bomber-miau',
    ]) {
      await Backend.submitHighscore(game, 5);
      expect((await _score(uid, game))?['score'], 5, reason: game);
    }
  });

  test('Guardar no provoca una segunda sincronización por su eco', () async {
    final uid = await _account();
    SharedPreferences.setMockInitialValues({
      'rincon.v1': jsonEncode({'coins': 1}),
    });
    final prefs = await SharedPreferences.getInstance();
    final sync = ProgressSync(prefs, () {});
    await sync.start();
    await _settle();
    var rounds = 0;
    sync.addListener(() => rounds++);
    await prefs.setString('rincon.v1', jsonEncode({'coins': 2}));
    await sync.sync();
    await _settle();
    final saved = await Backend.db
        .doc('players/$uid/progress/current')
        .get(const GetOptions(source: Source.server));
    expect(saved.data()?['payload'], sync.snapshot());
    expect(rounds, 1);
    await sync.stop();
  });

  test(
    'Dos inicios simultáneos dejan una sola sincronización activa',
    () async {
      await _account();
      SharedPreferences.setMockInitialValues({'leap.best': 10});
      final prefs = await SharedPreferences.getInstance();
      final sync = ProgressSync(prefs, () {});
      await Future.wait([sync.start(), sync.start()]);
      await _settle();
      await sync.stop();
      var rounds = 0;
      sync.addListener(() => rounds++);
      // Un oyente huérfano reaccionaría a este cambio después de stop().
      await sync.start();
      await _settle();
      rounds = 0;
      await prefs.setInt('leap.best', 20);
      await sync.sync();
      await _settle();
      expect(rounds, 1);
      await sync.stop();
    },
  );

  test('El cambio de otro teléfono sí se detecta en vivo', () async {
    final uid = await _account();
    SharedPreferences.setMockInitialValues({'leap.best': 10});
    final prefs = await SharedPreferences.getInstance();
    final sync = ProgressSync(prefs, () {});
    await sync.start();
    await _settle();
    final ref = Backend.db.doc('players/$uid/progress/current');
    final revision = (await ref.get()).data()!['revision'] as int;
    await ref.set({
      'payload': jsonEncode({'leap.best': 99}),
      'revision': revision + 1,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _settle();
    expect(sync.review?.revision, revision + 1);
    await sync.stop();
  });

  test('Cambiar el apodo lo actualiza en la clasificación', () async {
    final uid = await _account(room: _room);
    await Backend.submitHighscore('blocks-v1', 50);
    await Backend.updateNickname('Maru');
    expect((await _score(uid, 'blocks-v1'))?['nickname'], 'Maru');
    expect((await _score(uid, 'blocks-v1'))?['score'], 50);
  });

  test('Puesto propio y empates se calculan entre todos', () async {
    for (final score in [30, 20, 10]) {
      await _account(nickname: 'Rival $score');
      await Backend.submitHighscore('football', 1000000 + score);
    }
    final uid = await _account();
    await Backend.submitHighscore('football', 1000020);
    final rank = await Backend.personalRank('football');
    final rows = (await Backend.watchHighscores(
      gameId: 'football',
    ).firstWhere((view) => view.rows.length > 3)).rows;
    final above = rows.where((r) => (r['score'] as int) > 1000020).length;
    expect(rank?.score, 1000020);
    expect(rank?.place, above + 1);
    expect(rows.any((r) => r['user_id'] == uid), true);
  });

  test('Una foto del bloc llega y no se vuelve a bajar', () async {
    final uid = await _account(room: _room);
    // El vínculo de miembro lo crea el servidor; aquí, el administrador local.
    final member = await http.patch(
      Uri.parse(
        'http://127.0.0.1:8186/v1/projects/demo-cumplemes/databases/(default)/documents/spaces/$_room/members/$uid',
      ),
      headers: {'Authorization': 'Bearer owner'},
      body: jsonEncode({
        'fields': {
          'nickname': {'stringValue': 'Lady'},
        },
      }),
    );
    expect(member.statusCode, 200, reason: 'miembro');
    const photo =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
    final id = Backend.newNoteId();
    final note = <String, dynamic>{
      'text': 'Foto',
      'x': .1,
      'y': .2,
      'scale': 1.0,
      'mediaKind': 'photo',
      'imageBase64': photo,
    };
    await Backend.putNote(_room, id, note);
    Map<String, dynamic> mine(List<Map<String, dynamic>> rows) =>
        rows.firstWhere((r) => r['id'] == id, orElse: () => {});
    final got = await Backend.notes(_room)
        .firstWhere((rows) => mine(rows)['imageBase64'] != null)
        .timeout(const Duration(seconds: 15));
    expect(mine(got)['imageBase64'], photo);
    // Con la foto guardada en el teléfono, solo llegan los datos de la nota.
    final asked = <String>[];
    var withImage = false;
    final sub = Backend.notes(
      _room,
      hasImage: (path) {
        asked.add(path);
        return true;
      },
    ).listen((rows) => withImage |= mine(rows)['imageBase64'] != null);
    await _settle();
    await sub.cancel();
    expect(asked.contains(note['mediaPath']), true, reason: 'consulta');
    expect(withImage, false, reason: 'descarga');
  });

  test('Bomber: un duelo real entre dos jugadores', () async {
    const admin = {'Authorization': 'Bearer owner'};
    const ns = 'ns=demo-cumplemes-default-rtdb';
    Future<void> directory(String uid, String name) async {
      final r = await http.patch(
        Uri.parse(
          'http://127.0.0.1:8186/v1/projects/demo-cumplemes/databases/(default)/documents/user_directory/$uid',
        ),
        headers: admin,
        body: jsonEncode({
          'fields': {
            'name': {'stringValue': name},
          },
        }),
      );
      expect(r.statusCode, 200, reason: 'directorio');
    }

    // El rival es otra cuenta que habla directo con los servicios.
    final signUp = objectMap(
      jsonDecode(
        (await http.post(
          Uri.parse(
            'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo',
          ),
          headers: {'Content-Type': 'application/json'},
          body: '{"returnSecureToken":true}',
        )).body,
      ),
    );
    final rival = signUp['localId'] as String, token = signUp['idToken'];
    Future<Map<String, dynamic>> rivalAsks(
      String action, [
      Map<String, dynamic> extra = const {},
    ]) async {
      final r = await http.post(
        Backend.functionUrl('bomberMatch'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'action': action, ...extra}),
      );
      expect(r.statusCode, 200, reason: '$action ${r.body}');
      return objectMap(jsonDecode(r.body));
    }

    final uid = await _account();
    await directory(uid, 'Lady');
    await directory(rival, 'Rival');
    final room =
        (await BomberNetwork.request(
              'find',
              extra: {'mapId': 1, 'cat': 'lady'},
            ))['room']
            as String;
    expect((await rivalAsks('find', {'mapId': 1}))['room'], room);
    final sim = BomberSimulation.network(uid);
    final network = BomberNetwork(room, sim)..start();
    final clock = Stopwatch()..start();
    var last = 0;
    Future<bool> run(bool Function() done, int ms) async {
      final end = clock.elapsedMilliseconds + ms;
      while (!done() && clock.elapsedMilliseconds < end) {
        await Future<void>.delayed(const Duration(milliseconds: 16));
        final now = clock.elapsedMilliseconds;
        sim.tick(
          ((now - last) / 1000).clamp(0, .05),
          DateTime.now().millisecondsSinceEpoch + sim.clockOffset,
        );
        last = now;
      }
      return done();
    }

    expect(
      await run(() => sim.status == 'ready', 5000),
      true,
      reason: 'sala ${sim.status} «${network.connection.value}»',
    );
    await BomberNetwork.request('ready', room: room);
    await rivalAsks('ready', {'room': room});
    expect(await run(() => sim.playing, 8000), true, reason: 'inicio');
    expect(sim.columns, BomberConfig.columns);
    // Caminar por la salida, que siempre está libre.
    final from = sim.local, up = sim.local.dy > sim.rows / 2;
    sim.input = Offset(0, up ? -1 : 1);
    await run(() => false, 250);
    sim.input = Offset.zero;
    await run(() => false, 500);
    expect((sim.local - from).distance > .4, true, reason: 'caminar');
    final stored = objectMap(
      jsonDecode(
        (await http.get(
          Uri.parse(
            'http://127.0.0.1:9000/bomberRooms/$room/motion/$uid.json?$ns&auth=$token',
          ),
        )).body,
      ),
    );
    expect(
      (valueNum(stored['y']) - sim.local.dy).abs() < .05,
      true,
      reason: 'el rival ve ${stored['y']} y estoy en ${sim.local.dy}',
    );
    // La bomba propia se ve antes de que responda el servidor.
    final bombAt = clock.elapsedMilliseconds;
    final placed = network.bomb();
    final shown = sim.bombs.isNotEmpty;
    expect(shown, true, reason: 'bomba inmediata');
    await placed;
    final server = clock.elapsedMilliseconds - bombAt;
    expect(sim.bombs.length, 1, reason: 'una sola bomba');
    // La del rival llega sola, sin preguntar.
    final rivalAt = clock.elapsedMilliseconds;
    await rivalAsks('bomb', {'room': room, 'id': 'e' * 32});
    expect(await run(() => sim.bombs.length == 2, 3000), true, reason: 'rival');
    _detail =
        'posición ${network.latency.value} ms · bomba propia al instante, '
        'confirmada en $server ms · bomba rival vista en '
        '${clock.elapsedMilliseconds - rivalAt} ms';
    // Al salir el rival, el resultado llega solo.
    await rivalAsks('leave', {'room': room});
    expect(await run(() => sim.finished, 5000), true, reason: 'resultado');
    await network.close();
    await BomberNetwork.request('leave', room: room);
    sim.dispose();
  });

  test('Sin apodo el récord espera y no publica el nombre real', () async {
    await _account();
    final uid = Backend.uid!;
    await Backend.profile.delete();
    var failed = false;
    try {
      await Backend.submitHighscore('blocks-v1', 10);
    } catch (_) {
      failed = true;
    }
    expect(failed, true);
    expect(await _score(uid, 'blocks-v1'), null);
  });
}
