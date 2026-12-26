import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart' hide Query;
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'firebase_options.dart';

import 'latest_note_media.dart';

enum AccessFailure {
  offline('No hay conexión ahora mismo'),
  cancelled('Inicio de sesión cancelado.'),
  denied('Tu cuenta no tiene permiso para esta acción.'),
  popupBlocked(
    'El navegador bloqueó la ventana de Google. Permite las ventanas emergentes de este sitio y vuelve a tocar Iniciar sesión.',
  ),
  unsupportedBrowser(
    'Este navegador no permite iniciar sesión con Google. Abre la página en Safari o Chrome, fuera de otra app.',
  ),
  other('No pudimos completar el acceso.');

  const AccessFailure(this.message);
  final String message;

  static AccessFailure capture(String operation, Object error) {
    final code = switch (error) {
      FirebaseException e => e.code,
      GoogleSignInException e => e.code.name,
      PlatformException e => e.code,
      _ => null,
    };
    // Only emit a provider identifier. Messages and exception details can contain credentials.
    final safeCode =
        code != null && RegExp(r'^[a-zA-Z][a-zA-Z0-9_-]{0,63}$').hasMatch(code)
        ? ' code=$code'
        : '';
    debugPrint('Acceso $operation type=${error.runtimeType}$safeCode');
    return from(error);
  }

  static AccessFailure from(Object error) {
    if (error is AccessFailure) return error;
    if (error is TimeoutException || error is http.ClientException) {
      return offline;
    }
    if (error is GoogleSignInException &&
        error.code == GoogleSignInExceptionCode.canceled) {
      return cancelled;
    }
    if (error is FirebaseException) {
      return switch (error.code) {
        'network-request-failed' ||
        'unavailable' ||
        'deadline-exceeded' => offline,
        'popup-closed-by-user' ||
        'cancelled-popup-request' ||
        'web-context-cancelled' => cancelled,
        'permission-denied' || 'user-disabled' => denied,
        'popup-blocked' => popupBlocked,
        'operation-not-supported-in-this-environment' ||
        'web-storage-unsupported' => unsupportedBrowser,
        _ => other,
      };
    }
    return other;
  }
}

/// Scores as they arrive; [cached] means nobody confirmed them yet.
typedef HighscoreView = ({List<Map<String, dynamic>> rows, bool cached});

class Backend {
  static bool configured = false;

  /// Local emulator address, only for `tool/firebase_tests`.
  static Uri? functionsEmulator;
  static Uri functionUrl(String name) =>
      functionsEmulator?.resolve(name) ??
      Uri.https(
        '${const String.fromEnvironment('FUNCTIONS_REGION', defaultValue: 'us-central1')}-${AppFirebaseOptions.current.projectId}.cloudfunctions.net',
        '/$name',
      );

  static (String, String)? _publishedNickname;
  static Map<String, dynamic> _directoryEntry(String name) => {
    'name': name,
    'nameKey': name.toLowerCase().trim(),
    'lastSeen': FieldValue.serverTimestamp(),
  };

  static Future<void> publishNickname(String name) async {
    final author = uid;
    if (author == null || _publishedNickname == (author, name)) return;
    await db
        .collection('user_directory')
        .doc(author)
        .set(_directoryEntry(name));
    if (uid == author) _publishedNickname = (author, name);
  }

  static String? initializationError;
  static FirebaseAuth get auth => FirebaseAuth.instance;
  static FirebaseFirestore get db => FirebaseFirestore.instance;
  static String? get uid => configured ? auth.currentUser?.uid : null;
  static String? space;
  // ignore: cancel_subscriptions, stopPresence cancels both
  static StreamSubscription<DatabaseEvent>? _presence;
  static final Map<String, String> _mediaCache = {};
  static final Map<String, Future<String?>> _downloads = {};
  static int _mediaGeneration = 0;
  static int _cachedChars = 0;

  static void _cacheImage(String path, String image) {
    _cachedChars -= _mediaCache.remove(path)?.length ?? 0;
    _mediaCache[path] = image;
    _cachedChars += image.length;
    while (_cachedChars > 24 * 1024 * 1024 && _mediaCache.length > 1) {
      _cachedChars -= _mediaCache.remove(_mediaCache.keys.first)!.length;
    }
  }

  static Future<String?> _readImage(String path) {
    final cached = _mediaCache[path];
    if (cached != null) return Future.value(cached);
    final generation = _mediaGeneration;
    return _downloads.putIfAbsent(path, () async {
      try {
        final bytes = await FirebaseStorage.instance
            .ref(path)
            .getData(6 * 1024 * 1024)
            .timeout(const Duration(seconds: 30));
        if (bytes == null || generation != _mediaGeneration) return null;
        final image = base64Encode(bytes);
        _cacheImage(path, image);
        return image;
      } finally {
        if (generation == _mediaGeneration) unawaited(_downloads.remove(path));
      }
    });
  }

  static final ValueNotifier<String> presenceStatus = ValueNotifier('');
  // ignore: cancel_subscriptions
  static StreamSubscription<DatabaseEvent>? _others;
  static DatabaseReference? _connection;
  static bool _googleReady = false;
  static String? _nickname;

  static String loginErrorMessage(
    Object error, {
    String operation = 'iniciar-sesion',
  }) => AccessFailure.capture(operation, error).message;

  static Future<Map<String, dynamic>?> authorizeSharing(
    bool needsRoom,
    Future<String?> Function() chooseNickname,
  ) async {
    if (!configured) await initialize().timeout(const Duration(seconds: 8));
    if (!configured) throw AccessFailure.offline;
    const online = GetOptions(source: Source.server);
    final author = uid;
    if (!needsRoom && author != null) {
      await profile.get(online).timeout(const Duration(seconds: 8));
      if (uid != author) throw AccessFailure.cancelled;
      return null;
    }
    return activate('', '', chooseNickname: chooseNickname, options: online);
  }

  static Future<void> initialize() async {
    if (kIsWeb && const bool.fromEnvironment('ANIVERMARU_LOCAL_PREVIEW')) {
      return;
    }
    try {
      await Firebase.initializeApp(options: AppFirebaseOptions.current);
      configured = true;
      initializationError = null;
    } catch (error) {
      AccessFailure.capture('inicializar-firebase', error);
      initializationError =
          'Firebase no está disponible. Tu progreso sigue guardándose aquí.';
    }
  }

  static DocumentReference<Map<String, dynamic>> get profile =>
      db.collection('players').doc(uid!);

  static bool validSpaceId(Object? value) =>
      value is String && RegExp(r'^[a-zA-Z0-9]{20}$').hasMatch(value);

  static Future<Map<String, dynamic>?> membership({GetOptions? options}) async {
    final account = configured ? auth.currentUser : null;
    if (account == null) return null;
    final author = account.uid;
    final data =
        (await db
                .collection('players')
                .doc(author)
                .get(options)
                .timeout(const Duration(seconds: 8)))
            .data();
    if (uid != author || data == null) return null;
    final roomId = data['spaceId'];
    if (!validSpaceId(roomId)) {
      return null;
    }
    space = roomId;
    _nickname = data['nickname'] is String ? data['nickname'] : null;
    final name = _nickname ?? account.displayName ?? 'Jugador';
    unawaited(publishNickname(name).catchError((_) {}));
    return {'user_id': author, 'space_id': roomId, 'nickname': name};
  }

  static Future<Map<String, dynamic>> activate(
    String code,
    String nickname, {
    Future<String?> Function()? chooseNickname,
    GetOptions? options,
  }) async {
    if (!configured) throw AccessFailure.offline;
    if (uid == null) {
      final provider = GoogleAuthProvider()
        ..setCustomParameters({'prompt': 'select_account'});
      if (kIsWeb) {
        await auth.signInWithPopup(provider);
      } else {
        if (!_googleReady) {
          await GoogleSignIn.instance.initialize(
            serverClientId:
                '273979503185-uedtn2kteikv8u0gi0tvqb7otpa9gkje.apps.googleusercontent.com',
          );
          _googleReady = true;
        }
        final account = await GoogleSignIn.instance.authenticate();
        if (account.authentication.idToken == null) {
          throw StateError('Google no entregó el token de acceso.');
        }
        await auth.signInWithCredential(
          GoogleAuthProvider.credential(
            idToken: account.authentication.idToken,
          ),
        );
      }
    }
    final account = auth.currentUser;
    if (account == null) throw AccessFailure.cancelled;
    final author = account.uid;
    final existing = await membership(options: options);
    if (uid != author) throw AccessFailure.cancelled;
    if (existing != null) return existing;
    if (chooseNickname != null) {
      final chosen = await chooseNickname();
      if (chosen == null) {
        // Without a name there is no profile: leave no half-open account.
        await signOut().catchError((_) {});
        throw AccessFailure.cancelled;
      }
      nickname = chosen.trim();
    }
    if (uid != author) throw AccessFailure.cancelled;
    final player = db.collection('players').doc(author);
    final room = db.collection('spaces').doc();
    await db.runTransaction((tx) async {
      if (uid != author) throw AccessFailure.cancelled;
      final existing = (await tx.get(player)).data();
      if (uid != author) throw AccessFailure.cancelled;
      if (existing?['spaceId'] is String &&
          RegExp(r'^[a-zA-Z0-9]{20}$').hasMatch(existing!['spaceId'])) {
        return;
      }
      final name = nickname.isEmpty
          ? account.displayName ?? 'Jugador'
          : nickname;
      tx.set(
        db.collection('user_directory').doc(author),
        _directoryEntry(name),
      );
      tx.set(room, {
        'owner': author,
        'createdAt': FieldValue.serverTimestamp(),
      });
      tx.set(room.collection('members').doc(author), {'nickname': name});
      tx.set(player, {
        'spaceId': room.id,
        'nickname': name,
        'email': account.email,
        'createdAt': existing?['createdAt'] ?? FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    });
    if (uid != author) throw AccessFailure.cancelled;
    final member = await membership(options: options);
    if (uid != author) throw AccessFailure.cancelled;
    if (member == null) throw AccessFailure.offline;
    return member;
  }

  static Future<void> updateNickname(String name) async {
    name = name.trim();
    if (name.length < 2 || name.length > 24) {
      throw ArgumentError('Usa entre 2 y 24 caracteres.');
    }
    if (uid == null) throw StateError('Inicia sesión primero.');
    // Leer del servidor primero: sin red, un commit quedaría esperando siempre.
    final publicScores = await db
        .collection('game_scores')
        .where('user_id', isEqualTo: uid)
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 12));
    final batch = db.batch();
    batch.update(profile, {'nickname': name});
    batch.set(db.collection('user_directory').doc(uid), _directoryEntry(name));
    for (final score in publicScores.docs) {
      batch.update(score.reference, {'nickname': name});
    }
    if (space != null) {
      batch.set(
        db.collection('spaces').doc(space).collection('members').doc(uid),
        {'nickname': name},
      );
    }
    await batch.commit().timeout(const Duration(seconds: 12));
    _nickname = name;
    _publishedNickname = (uid!, name);
    if (space != null) await startPresence(space!);
  }

  /// Usa el perfil recordado mientras llega el del servidor.
  static void rememberProfile(Map<String, dynamic> member) {
    if (member['user_id'] != uid) return;
    if (member['nickname'] case final String name) _nickname ??= name;
  }

  static Future<void> joinSpace(String invitation) async {
    final author = uid;
    if (author == null) throw StateError('Inicia sesión primero.');
    final code = invitation.trim();
    if (!RegExp(r'^[a-zA-Z0-9]{20}$').hasMatch(code)) {
      throw StateError('Código inválido.');
    }
    final room = db.collection('spaces').doc(code);
    if (!(await room
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(seconds: 12)))
        .exists) {
      throw StateError('No encontramos ese espacio.');
    }
    if (uid != author) {
      throw StateError('La sesión cambió. Inténtalo de nuevo.');
    }
    final batch = db.batch();
    batch.set(room.collection('members').doc(author), {
      'nickname': _nickname ?? auth.currentUser!.displayName ?? 'Jugador',
    });
    batch.update(profile, {'spaceId': code});
    await batch.commit().timeout(const Duration(seconds: 12));
    if (uid == author) space = code;
  }

  static int _presenceTurn = 0;

  static Future<void> startPresence(String spaceId) async {
    final turn = ++_presenceTurn;
    await _clearPresence();
    // Another start or stop arrived while the old connection was closing.
    if (uid == null || turn != _presenceTurn) return;
    final author = uid!;
    final root = FirebaseDatabase.instance.ref('blocPresenceV2/$spaceId');
    final connection = root.child('presence/$uid').push();
    _connection = connection;
    _presence = FirebaseDatabase.instance.ref('.info/connected').onValue.listen(
      (event) async {
        if (event.snapshot.value != true) return;
        try {
          final token = await auth.currentUser?.getIdToken();
          if (_connection != connection || uid != author) return;
          final access = await http
              .post(
                functionUrl('blocPresence'),
                headers: {
                  'Authorization': 'Bearer $token',
                  'Content-Type': 'application/json',
                },
                body: jsonEncode({'space': spaceId}),
              )
              .timeout(const Duration(seconds: 10));
          if (_connection != connection || uid != author) return;
          if (access.statusCode != 200) {
            throw StateError('Presencia no disponible');
          }
          await connection.onDisconnect().remove();
          await connection.set({
            'name': _nickname ?? auth.currentUser!.displayName ?? 'Jugador',
            'since': ServerValue.timestamp,
          });
          if (_connection != connection || uid != author) {
            await connection.remove();
            return;
          }
          final previous = _others;
          _others = null;
          await previous?.cancel();
          if (_connection != connection) return;
          _others = root
              .child('presence')
              .onValue
              .listen(
                (event) {
                  final count = event.snapshot.children
                      .where((user) => user.children.isNotEmpty)
                      .length;
                  presenceStatus.value = count == 1
                      ? '1 persona conectada ahora'
                      : '$count personas conectadas ahora';
                },
                onError: (_) {
                  presenceStatus.value = 'Presencia sin conexión';
                },
              );
        } catch (_) {
          presenceStatus.value = 'Presencia sin conexión';
        }
      },
    );
  }

  static Future<void> stopPresence() {
    _presenceTurn++;
    return _clearPresence();
  }

  static Future<void> _clearPresence() async {
    final presence = _presence, others = _others, old = _connection;
    _presence = null;
    _others = null;
    _connection = null;
    // Before waiting: a newer connection may already have written its own.
    presenceStatus.value = '';
    await presence?.cancel();
    await others?.cancel();
    if (old != null) {
      try {
        await old.remove().timeout(const Duration(seconds: 3));
      } catch (_) {
        /* onDisconnect still removes it. */
      }
    }
  }

  static Future<void> signOut() async {
    await stopPresence();
    await auth.signOut();
    space = null;
    _nickname = null;
    _publishedNickname = null;
    _mediaGeneration++;
    _downloads.clear();
    _mediaCache.clear();
    _cachedChars = 0;
    if (!kIsWeb && _googleReady) await GoogleSignIn.instance.signOut();
  }

  /// Nicknames of everyone in the shared bloc, by account, to sign the notes.
  static Future<Map<String, String>> members(String spaceId) async {
    final found = await db
        .collection('spaces')
        .doc(spaceId)
        .collection('members')
        .limit(20)
        .get()
        .timeout(const Duration(seconds: 8));
    return {
      for (final doc in found.docs)
        if (doc.data()['nickname'] case final String name
            when name.trim().isNotEmpty)
          doc.id: name.trim(),
    };
  }

  static String newNoteId() => db.collection('spaces').doc().id;
  static CollectionReference<Map<String, dynamic>> notesRef(String spaceId) =>
      db.collection('spaces').doc(spaceId).collection('notes');

  static Stream<List<Map<String, dynamic>>> notes(
    String spaceId, {
    bool Function(String mediaPath)? hasImage,
  }) => latestNoteMedia(
    notesRef(spaceId)
        .snapshots(includeMetadataChanges: true)
        .where((s) => !(s.metadata.isFromCache && s.docs.isEmpty))
        .map(
          (snapshot) => snapshot.docs
              .map(
                (doc) => {
                  ...doc.data(),
                  'id': doc.id,
                  'fromCache': snapshot.metadata.isFromCache,
                  if (!doc.metadata.hasPendingWrites &&
                      doc.data()['updatedAt'] is Timestamp)
                    'revisionMicros': (doc.data()['updatedAt'] as Timestamp)
                        .microsecondsSinceEpoch,
                },
              )
              .toList(),
        ),
    (rows, isCurrent, emit) async {
      final wanted = [
        for (final (i, row) in rows.indexed)
          if (row['deleted'] != true)
            if (row['mediaPath'] case final String path
                when hasImage?.call(path) != true)
              (i, path),
      ];
      if (wanted.isEmpty) return rows;
      final result = [...rows];
      var next = 0;
      Future<void> hydrate() async {
        while (isCurrent() && next < wanted.length) {
          final (i, path) = wanted[next++];
          try {
            result[i] = {...rows[i], 'imageBase64': await _readImage(path)};
          } catch (error) {
            result[i] = {
              ...rows[i],
              'mediaLoadError': noteErrorMessage(error),
              // Volver a pedirla no la hará aparecer.
              if (error is FirebaseException &&
                  error.code == 'object-not-found')
                'mediaMissing': true,
            };
          }
          emit([...result]);
        }
      }

      await Future.wait(List.generate(3, (_) => hydrate()));
      return rows;
    },
  );

  static Future<void> putNote(
    String spaceId,
    String id,
    Map<String, dynamic> note,
  ) async {
    final author = uid;
    if (author == null) {
      throw StateError('Inicia sesión para sincronizar el bloc.');
    }
    final fields = (note['fields'] as List?)?.whereType<String>().toSet();
    final image =
        note['deleted'] == true ||
            (fields != null && !fields.contains('mediaPath'))
        ? null
        : note['imageBase64'] as String?;
    String? path = note['mediaPath'] as String?;
    if (image != null && path != null && !_mediaCache.containsKey(path)) {
      try {
        await _readImage(path);
      } on FirebaseException catch (error) {
        if (error.code != 'object-not-found') rethrow;
      }
    }
    if (image != null && (path == null || _mediaCache[path] != image)) {
      final bytes = base64Decode(image);
      if (bytes.length >= 6 * 1024 * 1024) {
        throw StateError('La imagen debe ocupar menos de 6 MB.');
      }
      final version = db.collection('spaces').doc().id;
      path = 'spaces/$spaceId/notes/$id/$version';
      final task = FirebaseStorage.instance
          .ref(path)
          .putData(
            bytes,
            SettableMetadata(
              contentType: bytes.length > 1 && bytes[0] == 0x89
                  ? 'image/png'
                  : 'image/jpeg',
            ),
          );
      await task.timeout(
        const Duration(seconds: 90),
        onTimeout: () async {
          try {
            await task.cancel().timeout(const Duration(seconds: 2));
          } catch (_) {
            /* The local attachment remains queued. */
          }
          throw TimeoutException('Adjunto pendiente');
        },
      );
      if (uid != author) throw StateError('La cuenta cambió durante la subida');
      _cacheImage(path, image);
      note['mediaPath'] = path;
    }
    if (uid != author) {
      throw StateError('La cuenta cambió durante la subida');
    }
    final changes = <String, dynamic>{
      'body': note['text'],
      'deleted': note['deleted'] == true,
      'x': note['x'],
      'y': note['y'],
      'scale': note['scale'],
      'mediaKind': note['mediaKind'],
      'mediaPath': path,
    };
    if (fields != null) changes.removeWhere((k, _) => !fields.contains(k));
    changes.addAll({
      'editor': author,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await notesRef(spaceId)
        .doc(id)
        .set(changes, SetOptions(merge: fields != null))
        .timeout(const Duration(seconds: 20));
  }

  static String noteErrorMessage(Object error) {
    debugPrint(
      'Bloc sync: ${error.runtimeType}${error is FirebaseException ? ' (${error.plugin}/${error.code})' : ''}',
    );
    const prefix = 'Nota guardada aquí. ';
    if (error is FirebaseException) {
      final storage = error.plugin == 'firebase_storage';
      final service = storage ? 'Storage' : 'Firebase';
      switch (error.code) {
        case 'unauthorized':
        case 'permission-denied':
          return '${prefix}Faltan permisos en $service para sincronizar el bloc.';
        case 'bucket-not-found':
        case 'no-default-bucket':
          return '${prefix}El almacenamiento de fotos no está configurado.';
        case 'object-not-found':
          return '${prefix}No se encontró una imagen del bloc en la nube.';
        case 'unauthenticated':
          return '${prefix}Vuelve a iniciar sesión para sincronizar.';
        case 'quota-exceeded':
          return '${prefix}El almacenamiento alcanzó su cuota. La foto sigue pendiente.';
        default:
          return '${prefix}Sincronización pendiente ($service: ${error.code}). Se reintentará automáticamente.';
      }
    }
    if (error is TimeoutException) {
      return '${prefix}La conexión tardó demasiado; se reintentará automáticamente.';
    }
    if (error is http.ClientException) {
      return '${prefix}No se pudo descargar una foto. Comprueba la conexión y el acceso del navegador a Storage.';
    }
    if (error is StateError && error.message.toString().contains('6 MB')) {
      return '${prefix}La imagen debe ocupar menos de 6 MB.';
    }
    return '${prefix}La sincronización está pendiente y se reintentará automáticamente.';
  }

  static Query<Map<String, dynamic>> _scoresOf(String gameId) =>
      db.collection('game_scores').where('game', isEqualTo: gameId);

  static Stream<HighscoreView> watchHighscores({required String gameId}) =>
      confirmedHighscores(
        _scoresOf(gameId)
            .orderBy('score', descending: true)
            .limit(50)
            .snapshots(includeMetadataChanges: true)
            .map(
              (s) => (
                rows: s.docs.map((d) => d.data()).toList(),
                cached: s.metadata.isFromCache,
              ),
            ),
      );

  /// An empty cache is not an empty ranking: it is held back until the server
  /// answers, and only after [patience] does it count as having no connection.
  @visibleForTesting
  static Stream<HighscoreView> confirmedHighscores(
    Stream<HighscoreView> source, {
    Duration patience = const Duration(seconds: 12),
  }) {
    late final StreamController<HighscoreView> out;
    StreamSubscription<HighscoreView>? listening;
    Timer? wait;
    out = StreamController(
      onListen: () {
        wait = Timer(patience, () => out.addError(AccessFailure.offline));
        listening = source.listen(
          (view) {
            if (view.cached && view.rows.isEmpty) return;
            wait?.cancel();
            out.add(view);
          },
          onError: (Object error, StackTrace stack) {
            wait?.cancel();
            out.addError(error, stack);
          },
          onDone: () {
            wait?.cancel();
            out.close();
          },
        );
      },
      onCancel: () {
        wait?.cancel();
        return listening?.cancel();
      },
    );
    return out.stream;
  }

  /// Récord propio y su puesto entre todos los jugadores.
  static Future<({int score, int place})?> personalRank(String gameId) async {
    if (uid == null) return null;
    final score =
        (await db
                    .collection('game_scores')
                    .doc('${uid}_$gameId')
                    .get()
                    .timeout(const Duration(seconds: 12)))
                .data()?['score']
            as int?;
    if (score == null) return null;
    // Same order as the list, so both use the same index.
    final above = await _scoresOf(gameId)
        .where('score', isGreaterThan: score)
        .orderBy('score', descending: true)
        .count()
        .get()
        .timeout(const Duration(seconds: 12));
    return (score: score, place: (above.count ?? 0) + 1);
  }

  /// The only games that existed when each room kept its own scores.
  static const _legacyGames = {
    'blocks-v1',
    'wordlady',
    'candy-churu-cat',
    'ascenso-maruzon',
  };

  /// Récord del mural antiguo, anterior a la clasificación global.
  static Future<int> _legacyScore(
    String author,
    String game,
    Object? room,
  ) async {
    if (!_legacyGames.contains(game) || !validSpaceId(room)) return 0;
    try {
      final old = await db
          .collection('spaces')
          .doc(room as String)
          .collection('scores')
          .doc('${author}_$game')
          .get();
      return old.data()?['score'] as int? ?? 0;
    } on FirebaseException catch (error) {
      if (error.code != 'permission-denied') rethrow;
      return 0;
    }
  }

  static Future<void> submitHighscore(String game, int score) async {
    final author = uid;
    if (author == null || score <= 0) return;
    final ref = db.collection('game_scores').doc('${author}_$game');
    final player = db.collection('players').doc(author);
    await db.runTransaction(
      (tx) async {
        final current = (await tx.get(ref)).data();
        final account = (await tx.get(player)).data();
        final name = account?['nickname'];
        // Nunca publicar el nombre de Google: el récord espera al apodo.
        if (name is! String || name.isEmpty) {
          throw StateError('Falta elegir un nombre de usuario.');
        }
        final before = current == null
            ? await _legacyScore(author, game, account?['spaceId'])
            : current['score'] as int? ?? 0;
        final best = score > before ? score : before;
        if (current?['score'] == best && current?['nickname'] == name) return;
        tx.set(ref, {
          'user_id': author,
          'nickname': name,
          'game': game,
          'score': best,
          'updated_at': FieldValue.serverTimestamp(),
        });
      },
      timeout: const Duration(seconds: 12),
      maxAttempts: 3,
    );
  }
}
