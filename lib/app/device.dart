/// Small things only Android can do for the screens.
library;

import 'package:flutter/services.dart';

const MethodChannel _channel = MethodChannel('wanas/device');
const MethodChannel _volumeKeysChannel = MethodChannel('wanas/volume_keys');

/// Direction of an intercepted hardware volume key press.
enum VolumeKeyDirection { up, down }

Future<void> _call(String method, Object argument) async {
  try {
    await _channel.invokeMethod<void>(method, argument);
  } on MissingPluginException {
    // Tests and platforms without the Android side.
  }
}

/// Holds the screen awake while someone is reading.
Future<void> keepScreenOn(bool on) => _call('keepScreenOn', on);

/// Tells Android whether to intercept hardware volume keys for page turns.
Future<void> setVolumeKeyIntercept(bool enabled) async {
  try {
    await _volumeKeysChannel.invokeMethod<void>('setIntercept', enabled);
  } on MissingPluginException {
    // Tests and platforms without the Android side.
  }
}

/// Registers or clears the callback for intercepted hardware volume keys.
void setVolumeKeyHandler(ValueChanged<VolumeKeyDirection>? onKey) {
  if (onKey == null) {
    _volumeKeysChannel.setMethodCallHandler(null);
    return;
  }
  _volumeKeysChannel.setMethodCallHandler((call) async {
    if (call.method != 'key') return;
    switch (call.arguments) {
      case 'down':
        onKey(VolumeKeyDirection.down);
      case 'up':
        onKey(VolumeKeyDirection.up);
    }
  });
}

/// Hands Android the floating dhikr reminder's settings.
Future<void> configureDhikrPopup(String settings) => _call('popup', settings);

/// Shows it once now.
Future<void> testDhikrPopup() => _call('popupTest', '');

/// Opens the system share sheet.
Future<void> shareText(String text) => _call('share', text);

/// Whether the phone has an Arabic voice that can read aloud.
Future<bool> hasArabicVoice() async {
  try {
    return await _channel.invokeMethod<bool>('voice') ?? false;
  } on MissingPluginException {
    return false;
  }
}

/// An installed Arabic voice; [online] ones need the internet and often sound
/// more natural.
typedef ArabicVoice = ({String name, bool online});

/// The Arabic voices, best first. Call after [hasArabicVoice].
Future<List<ArabicVoice>> arabicVoices() async {
  try {
    final voices =
        await _channel.invokeListMethod<Map<Object?, Object?>>('voices') ??
        const [];
    return [
      for (final voice in voices)
        (name: voice['name']! as String, online: voice['online']! as bool),
    ];
  } on MissingPluginException {
    return const [];
  }
}

/// Reads [text] aloud in [voice], or the phone's Arabic voice.
Future<void> speak(String text, {String? voice, double rate = 1}) =>
    _call('speak', {'text': text, 'voice': voice, 'rate': rate});

/// Seconds the reciter takes for each of the first [count] popup phrases it
/// recorded, by index; empty in a build without the recordings.
Future<Map<int, double>> reciterPhrases(int count) async {
  try {
    return await _channel.invokeMapMethod<int, double>('recorded', count) ??
        const {};
  } on MissingPluginException {
    return const {};
  } on PlatformException {
    return const {};
  }
}

/// The reciter says popup phrase [index]; [stopSpeaking] silences it.
Future<void> recite(int index) => _call('recite', index);

/// Silences whatever is being read.
Future<void> stopSpeaking() => _call('stopSpeaking', '');

/// The Google Places key with what shows a request is this app's, or null when
/// the build carries none.
Future<Map<String, String>?> placesAccess() async {
  try {
    return await _channel.invokeMapMethod<String, String>('placesAccess');
  } on MissingPluginException {
    return null;
  }
}

/// The installed version, such as `0.2.0`, or empty where Android is absent.
Future<String> appVersion() async {
  try {
    return await _channel.invokeMethod<String>('appVersion') ?? '';
  } on MissingPluginException {
    return '';
  }
}
