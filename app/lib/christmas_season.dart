import 'package:flutter/foundation.dart';

@visibleForTesting
DateTime Function() christmasClock = DateTime.now;

/// The festive look is only for December, by the device's own calendar.
bool get isChristmasSeason => christmasClock().month == DateTime.december;
