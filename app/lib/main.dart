import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home.dart';
import 'store.dart';
import 'backend.dart';
import 'game_audio.dart';
import 'local_vault.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Firebase and what is stored here do not need each other.
  late final SharedPreferences prefs;
  late final LocalVault vault;
  await Future.wait([
    Backend.initialize(),
    () async {
      prefs = await SharedPreferences.getInstance();
      await Future.wait([
        GameAudio.instance.initialize(prefs),
        LocalVault.open(prefs).then((opened) => vault = opened),
      ]);
    }(),
  ]);
  // A browser allows sound after the first key as well as the first touch.
  HardwareKeyboard.instance.addHandler((event) {
    if (event is KeyDownEvent) GameAudio.instance.unlock();
    return false;
  });
  runApp(RinconApp(store: GameStore(prefs, vault: vault)));
}
