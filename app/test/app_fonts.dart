import 'dart:io';
import 'package:flutter/services.dart';

const _weights = {
  'Nunito': [400, 600, 700, 800],
  'Fredoka': [400, 600, 700],
};

/// Loads the app's own fonts, every weight, so sizes and captures are real.
/// [alias] draws another family with Nunito.
Future<void> loadAppFonts({String? alias}) async {
  for (final (name, family) in [
    ('Nunito', 'Nunito'),
    ('Fredoka', 'Fredoka'),
    if (alias != null) (alias, 'Nunito'),
  ]) {
    final loader = FontLoader(name);
    for (final weight in _weights[family]!) {
      final bytes = File('assets/fonts/$family-$weight.ttf').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
}
