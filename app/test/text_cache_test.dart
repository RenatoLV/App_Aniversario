import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/text_cache.dart';

void main() {
  testWidgets('labels are measured once and the oldest make room', (_) async {
    final cache = TextCache(limit: 2);
    var built = 0;
    TextPainter label(String text) => cache.get(text, () {
      built++;
      return TextSpan(text: text);
    });
    final a = label('a');
    expect(identical(label('a'), a), isTrue);
    label('b');
    label('a');
    label('c'); // 'b' was the least used.
    expect((built, cache.length), (3, 2));
    expect(identical(label('a'), a), isTrue);
    cache.clear();
    expect(cache.length, 0);
  });
}
