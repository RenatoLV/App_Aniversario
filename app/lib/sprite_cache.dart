import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// Drawings that repeat from one frame to the next, kept as pixels. A cat or a
/// sky is dozens of paths and gradients; its image is a single copy.
///
/// Call [begin] once per frame, before [paint]: it measures how big the canvas
/// is on the real screen, so nothing looks blurry, and starts over when that
/// changes. Images live outside the Dart heap: [clear] when the screen closes.
class SpriteCache {
  SpriteCache({this.maxBytes = 24 << 20});

  /// Beyond this, the images used longest ago leave.
  final int maxBytes;
  final _images = <Object, ui.Image>{};
  int _bytes = 0;
  double _scale = 0;

  int get length => _images.length;
  int get bytes => _bytes;

  void begin(Canvas canvas) {
    final m = canvas.getTransform();
    final view = WidgetsBinding.instance.platformDispatcher.implicitView;
    final scale =
        math.sqrt(m[0] * m[0] + m[1] * m[1]) * (view?.devicePixelRatio ?? 1);
    // Steps of an eighth: a resize animation must not redo everything.
    final step = ((scale * 8).ceil() / 8).clamp(.5, 8.0);
    if (step == _scale) return;
    clear();
    _scale = step;
  }

  /// [bounds] is everything [draw] may touch. [maxScale] limits the pixels of
  /// big soft drawings, such as a sky.
  void paint(
    Canvas canvas,
    Object key,
    Rect bounds,
    void Function(Canvas canvas) draw, {
    double maxScale = 8,
    double opacity = 1,
  }) {
    if (_scale == 0) begin(canvas);
    var image = _images.remove(key);
    if (image == null) {
      final scale = math.min(_scale, maxScale);
      final width = math.max(1, (bounds.width * scale).ceil()),
          height = math.max(1, (bounds.height * scale).ceil());
      final recorder = ui.PictureRecorder();
      final target = Canvas(recorder)
        ..scale(width / bounds.width, height / bounds.height)
        ..translate(-bounds.left, -bounds.top);
      draw(target);
      final picture = recorder.endRecording();
      image = picture.toImageSync(width, height);
      picture.dispose();
      _bytes += width * height * 4;
      while (_bytes > maxBytes && _images.isNotEmpty) {
        _drop(_images.keys.first);
      }
    }
    _images[key] = image;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      bounds,
      Paint()
        ..filterQuality = FilterQuality.low
        ..color = Color.fromRGBO(255, 255, 255, opacity),
    );
  }

  void _drop(Object key) {
    final image = _images.remove(key)!;
    _bytes -= image.width * image.height * 4;
    image.dispose();
  }

  void clear() {
    for (final image in _images.values) {
      image.dispose();
    }
    _images.clear();
    _bytes = 0;
    _scale = 0;
  }
}
