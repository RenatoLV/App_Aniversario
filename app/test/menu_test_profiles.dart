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
  await (FontLoader(
    'Roboto',
  )..addFont(rootBundle.load('assets/fonts/Nunito.ttf'))).load();
  for (final family in ['Nunito', 'Fredoka']) {
    await (FontLoader(
      family,
    )..addFont(rootBundle.load('assets/fonts/$family.ttf'))).load();
  }
  SharedPreferences.setMockInitialValues({});
  return GameStore(await SharedPreferences.getInstance());
}
