import 'dart:async';

typedef NoteRows = List<Map<String, dynamic>>;

/// Show new geometry immediately; a slow image from an older snapshot must not
/// replay old positions/sizes after a newer write has been acknowledged.
/// `emit` delivers photos as they arrive; returning the same rows adds nothing.
Stream<NoteRows> latestNoteMedia(
  Stream<NoteRows> source,
  Future<NoteRows> Function(
    NoteRows rows,
    bool Function() isCurrent,
    void Function(NoteRows partial) emit,
  )
  hydrate,
) => Stream<NoteRows>.multi((out) {
  var generation = 0;
  var closed = false;
  final subscription = source.listen(
    (rows) {
      final current = ++generation;
      out.add(rows);
      unawaited(() async {
        try {
          final loaded = await hydrate(
            rows,
            () => !closed && current == generation,
            (partial) {
              if (!closed && current == generation) out.add(partial);
            },
          );
          if (!closed && current == generation && !identical(loaded, rows)) {
            out.add(loaded);
          }
        } catch (error, stack) {
          if (!closed && current == generation) out.addError(error, stack);
        }
      }());
    },
    onError: out.addError,
    onDone: () {
      closed = true;
      out.close();
    },
  );
  out.onCancel = () {
    closed = true;
    generation++;
    return subscription.cancel();
  };
});
