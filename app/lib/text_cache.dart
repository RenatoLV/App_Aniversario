import 'package:flutter/painting.dart';

/// Laid-out labels for painters that run on every frame: measuring text is the
/// slow part and these few labels hardly ever change. Never dispose the result.
class TextCache {
  TextCache({this.limit = 160});
  final int limit;
  final _entries = <Object, TextPainter>{};
  bool _listening = false;

  int get length => _entries.length;

  TextPainter get(
    Object key,
    TextSpan Function() build, {
    double maxWidth = double.infinity,
    int? maxLines,
  }) {
    if (!_listening) {
      _listening = true;
      // A font that arrives late would leave the fallback letters forever.
      PaintingBinding.instance.systemFonts.addListener(clear);
    }
    final known = _entries.remove(key);
    if (known != null) return _entries[key] = known;
    if (_entries.length >= limit) {
      _entries.remove(_entries.keys.first)!.dispose();
    }
    return _entries[key] = TextPainter(
      text: build(),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: maxLines,
      ellipsis: maxLines == null ? null : '…',
    )..layout(maxWidth: maxWidth);
  }

  void clear() {
    for (final painter in _entries.values) {
      painter.dispose();
    }
    _entries.clear();
  }
}

final textCache = TextCache();
