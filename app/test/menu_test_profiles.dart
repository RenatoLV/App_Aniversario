import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_fonts.dart';

const menuProfiles = [(Size(320, 640), 2.0), (Size(390, 844), 1.0)];

Future<GameStore> prepareMenu(WidgetTester t, Size size, double scale) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await loadAppFonts(alias: 'Roboto');
  SharedPreferences.setMockInitialValues({});
  return GameStore(await SharedPreferences.getInstance());
}
