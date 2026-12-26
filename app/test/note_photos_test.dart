import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/bloc_board.dart';
import 'package:nuestro_rincon/latest_note_media.dart';
import 'package:nuestro_rincon/note_cloud.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

class _Cloud implements NoteCloud {
  // ignore: close_sinks
  final rows = StreamController<NoteRows>.broadcast();
  int watches = 0;
  bool Function(String path)? hasImage;
  @override
  String? get userId => 'alice';
  @override
  String newId() => 'nuevo';
  @override
  Stream<NoteRows> watch(
    String spaceId, {
    bool Function(String mediaPath)? hasImage,
  }) {
    watches++;
    this.hasImage = hasImage;
    return rows.stream;
  }

  @override
  Future<void> startPresence(String spaceId) async {}
  @override
  Future<void> put(String spaceId, String id, Map<String, dynamic> n) async {}
}

Map<String, dynamic> _row(String id, {String? image, bool deleted = false}) => {
  'id': id,
  'body': 'Foto $id',
  'x': .1,
  'y': .1,
  'scale': 1,
  'mediaKind': 'photo',
  'mediaPath': 'spaces/s/notes/$id/v1',
  'deleted': deleted,
  'fromCache': false,
  'imageBase64': ?image,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<(GameStore, _Cloud, SharedPreferences)> connect() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final cloud = _Cloud();
    final store = GameStore(prefs, noteCloud: cloud);
    await store.connectCloud('s');
    return (store, cloud, prefs);
  }

  List<String> stored(SharedPreferences prefs) => [
    for (final key in prefs.getKeys())
      if (key.startsWith('bloc.media.')) key,
  ];

  test('A photo already on this phone is not downloaded again', () async {
    final (store, cloud, prefs) = await connect();
    cloud.rows.add([_row('a', image: _png)]);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    store.dispose();
    final restarted = GameStore(prefs, noteCloud: cloud);
    await restarted.connectCloud('s');
    expect(cloud.hasImage!('spaces/s/notes/a/v1'), isTrue);
    expect(cloud.hasImage!('spaces/s/notes/a/v2'), isFalse);
    restarted.dispose();
  });

  test('One slow photo does not hold back the others', () async {
    final source = StreamController<NoteRows>();
    final slow = Completer<void>();
    final seen = <NoteRows>[];
    final sub = latestNoteMedia(source.stream, (rows, isCurrent, emit) async {
      emit([_row('a', image: _png), rows[1]]);
      await slow.future;
      return [_row('a', image: _png), _row('b', image: _png)];
    }).listen(seen.add);
    source.add([_row('a'), _row('b')]);
    await Future<void>.delayed(Duration.zero);
    expect(seen.last.first['imageBase64'], _png);
    expect(seen.last.last['imageBase64'], isNull);
    slow.complete();
    await Future<void>.delayed(Duration.zero);
    expect(seen.last.last['imageBase64'], _png);
    await sub.cancel();
    await source.close();
  });

  test('Photos replaced or removed stop using space on the phone', () async {
    final (store, cloud, prefs) = await connect();
    cloud.rows.add([_row('a', image: _png), _row('b', image: 'AQID')]);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(stored(prefs), hasLength(2));
    cloud.rows.add([
      {..._row('a', image: 'BAUG'), 'mediaPath': 'spaces/s/notes/a/v2'},
      _row('b', deleted: true),
    ]);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(stored(prefs), hasLength(1));
    expect(prefs.getString(stored(prefs).single), 'BAUG');
    expect(GameStore(prefs).notes.first.imageBase64, 'BAUG');
    store.dispose();
  });

  testWidgets('A missing photo does not reconnect every 12 seconds', (t) async {
    final (store, cloud, _) = await connect();
    // Cancelling a stream finishes outside the fake clock.
    Future<void> tick() async {
      await t.pump(const Duration(seconds: 12));
      await t.runAsync(() => Future<void>.delayed(Duration.zero));
      await t.pump();
    }

    cloud.rows.add([
      {..._row('a'), 'mediaLoadError': 'No está', 'mediaMissing': true},
    ]);
    for (var i = 0; i < 25; i++) {
      await tick();
    }
    expect(cloud.watches, 1);
    // A temporary failure is retried, less and less often.
    for (var i = 0; i < 25; i++) {
      cloud.rows.add([
        {..._row('a'), 'mediaLoadError': 'Sin red'},
      ]);
      await tick();
    }
    expect(cloud.watches, inInclusiveRange(3, 7));
    store.dispose();
  });

  testWidgets('A pending photo says so and dragging reuses the decoded image', (
    t,
  ) async {
    final (store, _, _) = await connect();
    store.notes.addAll([
      PocketNote('lista', .1, .1, cloudId: 'a', imageBase64: _png),
      PocketNote(
        'pendiente',
        .3,
        .1,
        cloudId: 'b',
        mediaKind: 'photo',
        mediaPath: 'spaces/s/notes/b/v1',
      ),
    ]);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BlocBoard(
            store: store,
            onAdd: () {},
            onDraw: () {},
            onPhoto: () {},
            onShare: () {},
            onEdit: (_) {},
          ),
        ),
      ),
    );
    await t.pump();
    expect(find.text('Cargando foto…'), findsOneWidget);
    ImageProvider shown() =>
        (t.widget<Image>(find.byType(Image)).image as ResizeImage)
            .imageProvider;
    final before = shown();
    await store.saveNote(store.notes.first);
    await t.pump();
    expect(shown(), before, reason: 'Same bytes, so no second decode');
    expect(store.notes.first.imageBytes, base64Decode(_png));
    await t.pumpWidget(const SizedBox());
    store.dispose();
  });
}
