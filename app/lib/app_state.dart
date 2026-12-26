import 'package:flutter/widgets.dart';

/// Whether somebody may be looking at the app. Periodic work, such as asking
/// the cloud, waits while it is false: every return already does it at once.
bool get appOnScreen => switch (WidgetsBinding.instance.lifecycleState) {
  AppLifecycleState.hidden ||
  AppLifecycleState.paused ||
  AppLifecycleState.detached => false,
  _ => true,
};
