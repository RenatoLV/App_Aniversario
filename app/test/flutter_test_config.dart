import 'dart:async';

import 'package:nuestro_rincon/store.dart';

/// The goals of the day change with the date; only their own test uses them.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  GameStore.dailyGoalsEnabled = false;
  await testMain();
}
