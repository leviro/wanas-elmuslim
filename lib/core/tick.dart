/// The soft sound and touch of ticking something off.
library;

import 'package:flutter/services.dart';

const MethodChannel _channel = MethodChannel('wanas/tick');

/// Silent when the phone is on silent or vibrate, or where there is no sound.
Future<void> playTick({bool vibrate = true}) async {
  if (vibrate) await HapticFeedback.lightImpact();
  try {
    await _channel.invokeMethod<void>('play');
  } on MissingPluginException {
    // Tests and platforms without the Android player.
  }
}
