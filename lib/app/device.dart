/// Small things only Android can do for the screens.
library;

import 'package:flutter/services.dart';

const MethodChannel _channel = MethodChannel('wanas/device');

Future<void> _call(String method, Object argument) async {
  try {
    await _channel.invokeMethod<void>(method, argument);
  } on MissingPluginException {
    // Tests and platforms without the Android side.
  }
}

/// Holds the screen awake while someone is reading.
Future<void> keepScreenOn(bool on) => _call('keepScreenOn', on);

/// Hands Android the floating dhikr reminder's settings.
Future<void> configureDhikrPopup(String settings) => _call('popup', settings);

/// Shows it once now.
Future<void> testDhikrPopup() => _call('popupTest', '');

/// Opens the system share sheet.
Future<void> shareText(String text) => _call('share', text);
