import 'package:material_ui/material_ui.dart';

import 'prayer/prayer_config.dart';
import 'recitations.dart';
import 'user_store.dart';

/// `madani` is the official page images, `page` the tajweed page drawn from
/// text, `list` one ayah after another.
enum QuranViewMode { madani, page, list }

/// Direction for the printed mushaf modes.
enum QuranReadingDirection { horizontal, vertical }

/// Typed access to the settings the app knows about.
extension AppSettings on UserStore {
  ThemeMode get themeMode =>
      ThemeMode.values.asNameMap()[setting('theme')] ?? ThemeMode.system;
  Future<void> setThemeMode(ThemeMode mode) => setSetting('theme', mode.name);

  bool get tajweedEnabled => setting('tajweed') != 'off';
  Future<void> setTajweedEnabled(bool on) =>
      setSetting('tajweed', on ? 'on' : 'off');

  /// Null until the user picks a view, so the default can follow what the
  /// build includes. The existing page and list choices keep their names.
  QuranViewMode? get quranViewChoice =>
      QuranViewMode.values.asNameMap()[setting('quran_view')];
  Future<void> setQuranViewMode(QuranViewMode mode) =>
      setSetting('quran_view', mode.name);

  QuranReadingDirection get quranReadingDirection =>
      QuranReadingDirection.values.asNameMap()[setting('quran_direction')] ??
      QuranReadingDirection.horizontal;
  Future<void> setQuranReadingDirection(QuranReadingDirection direction) =>
      setSetting('quran_direction', direction.name);

  /// The reciter last listened to or downloaded.
  String get reciter => kReciters.containsKey(setting('reciter'))
      ? setting('reciter')!
      : kReciters.keys.first;
  Future<void> setReciter(String id) => setSetting('reciter', id);

  /// Font size of the verse list and adhkar, in logical pixels.
  double get readingFontSize =>
      (double.tryParse(setting('reading_size') ?? '') ?? 26).clamp(18, 40);
  Future<void> setReadingFontSize(double size) =>
      setSetting('reading_size', size.clamp(18, 40).toStringAsFixed(0));

  PrayerConfig get prayerConfig => PrayerConfig.decode(setting('prayer'));
  Future<void> setPrayerConfig(PrayerConfig config) =>
      setSetting('prayer', config.encode());

  /// Days added to the Umm al-Qura date to match the local announcement.
  int get hijriOffset =>
      (int.tryParse(setting('hijri_offset') ?? '') ?? 0).clamp(-2, 2);
  Future<void> setHijriOffset(int days) =>
      setSetting('hijri_offset', '${days.clamp(-2, 2)}');

  /// Permanent notification showing the next prayer and today's five times.
  bool get prayerNotice => setting('prayer_notice') == 'on';
  Future<void> setPrayerNotice(bool on) =>
      setSetting('prayer_notice', on ? 'on' : 'off');
}
