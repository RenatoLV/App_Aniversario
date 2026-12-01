import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

const menuProfiles = [(Size(320, 640), 2.0), (Size(390, 844), 1.0)];

Future<GameStore> prepareMenu(WidgetTester t, Size size, double scale) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  final config = jsonDecode(
    File('.dart_tool/package_config.json').readAsStringSync(),
  );
  final sdk = Uri.parse('${config['flutterRoot']}/');
  final roboto = File.fromUri(
    sdk.resolve('bin/cache/artifacts/material_fonts/roboto-regular.ttf'),
  );
  await (FontLoader('Roboto')
        ..addFont(Future.value(ByteData.sublistView(roboto.readAsBytesSync()))))
      .load();
  for (final family in ['Nunito', 'Fredoka']) {
    await (FontLoader(
      family,
    )..addFont(rootBundle.load('assets/fonts/$family.ttf'))).load();
  }
  SharedPreferences.setMockInitialValues({});
  return GameStore(await SharedPreferences.getInstance());
}
