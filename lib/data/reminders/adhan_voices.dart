/// The adhan voices the app carries, and how their names are shown.
library;

import 'reminder_settings.dart';

/// The CC0 adhan, named after the author its source gives (docs/licenses.md).
const ({String uri, String name}) kCc0Adhan = (
  uri: 'raw:adhan',
  name: 'أذان آدم سيناجدا',
);

/// The app's bundled iqama, also offered beside the reciter's recording.
const ({String uri, String name}) kBundledIqama = (
  uri: 'raw:iqama',
  name: 'إقامة التطبيق',
);

/// Adhans by others, carried in the app under their licences
/// (THIRD_PARTY_NOTICES.md). The Fajr one has the Fajr call.
const List<({String uri, String name, bool fajr})> kAdhanVoices = [
  (uri: 'raw:adhan_nabawi', name: 'أذان المسجد النبوي', fajr: false),
  (uri: 'raw:adhan_khalaf_1', name: 'أذان أحمد خلف ١', fajr: false),
  (uri: 'raw:adhan_khalaf_2', name: 'أذان أحمد خلف ٢', fajr: false),
  (uri: 'raw:adhan_khalaf_fajr', name: 'أذان الفجر لأحمد خلف', fajr: true),
];

/// The app's own sound for an event, before any general or per-prayer voice.
String defaultSoundName(AlertEvent event, bool reciter) => switch (event) {
  AlertEvent.adhan => reciter ? 'أذان الشيخ حسام حسنين' : kCc0Adhan.name,
  AlertEvent.before => 'نغمة التنبيه',
  AlertEvent.iqama => reciter ? 'إقامة الشيخ حسام حسنين' : 'إقامة التطبيق',
};

/// The name of a bundled voice by its URI, or null for a file from the phone.
String? bundledVoiceName(String? uri) {
  if (uri == null) return null;
  if (uri == kCc0Adhan.uri) return kCc0Adhan.name;
  if (uri == kBundledIqama.uri) return kBundledIqama.name;
  for (final voice in kAdhanVoices) {
    if (voice.uri == uri) return voice.name;
  }
  return null;
}

/// The readable name of a chosen sound, falling back to [savedName] and then
/// to the app's default for the event.
String voiceDisplayName({
  required String? uri,
  required String? savedName,
  required AlertEvent event,
  required bool reciter,
}) {
  if (uri == null) return defaultSoundName(event, reciter);
  if (uri == kAppDefaultSound) return defaultSoundName(event, reciter);
  return bundledVoiceName(uri) ??
      (savedName != null && savedName.isNotEmpty ? savedName : 'صوت من الهاتف');
}
