import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'prayer/prayer_config.dart';
import 'quran_models.dart';
import 'recitations.dart';
import 'user_store.dart';

/// `madani` is the official page images, `page` the tajweed page drawn from
/// text, `list` one ayah after another.
enum QuranViewMode { madani, page, list }

/// Direction for the printed mushaf modes.
enum QuranReadingDirection { horizontal, vertical }

/// Typed access to the settings the app knows about.
extension AppSettings on UserStore {
  static const String _volumeKeyPagingKey = 'quran_volume_paging';
  static const String _readerControlsHiddenKey = 'quran_controls_hidden';
  static const String _readingMarkersKey = 'quran_reading_markers';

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

  /// Whether hardware volume keys turn mushaf pages on Android. Off by default.
  bool get volumeKeyPaging => setting(_volumeKeyPagingKey) == 'on';
  Future<void> setVolumeKeyPaging(bool on) =>
      setSetting(_volumeKeyPagingKey, on ? 'on' : 'off');

  /// Whether the reader's control bars stay hidden until the user taps.
  bool get readerControlsHidden => setting(_readerControlsHiddenKey) == 'on';
  Future<void> setReaderControlsHidden(bool hidden) =>
      setSetting(_readerControlsHiddenKey, hidden ? 'on' : 'off');

  /// Up to [kReadingMarkerSlots] saved reading positions, indexed by slot.
  /// Tolerates missing, non-JSON, or partially damaged entries.
  List<ReadingMarker?> get readingMarkers {
    final slots = List<ReadingMarker?>.filled(kReadingMarkerSlots, null);
    final raw = setting(_readingMarkersKey);
    if (raw == null || raw.isEmpty) return slots;
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return slots;
    }
    if (decoded is! List) return slots;
    for (var i = 0; i < kReadingMarkerSlots && i < decoded.length; i++) {
      final entry = decoded[i];
      if (entry is! Map) continue;
      final page = entry['page'];
      if (page is! int || page < 1 || page > kMushafPageCount) continue;
      final rawSurah = entry['surah'];
      final surah = rawSurah is int && rawSurah >= 1 && rawSurah <= 114
          ? rawSurah
          : null;
      final rawName = entry['surahName'];
      final surahName = rawName is String ? rawName.trim() : '';
      slots[i] = ReadingMarker(
        slot: i,
        page: page,
        surah: surah,
        surahName: surahName,
      );
    }
    return slots;
  }

  /// Saves or replaces [slot] (`0 .. kReadingMarkerSlots - 1`), or deletes it
  /// when [marker] is null.
  Future<void> setReadingMarker(int slot, ReadingMarker? marker) async {
    if (slot < 0 || slot >= kReadingMarkerSlots) {
      throw RangeError.range(slot, 0, kReadingMarkerSlots - 1, 'slot');
    }
    if (marker != null && (marker.page < 1 || marker.page > kMushafPageCount)) {
      throw RangeError.range(marker.page, 1, kMushafPageCount, 'page');
    }
    final slots = readingMarkers;
    slots[slot] = marker == null
        ? null
        : ReadingMarker(
            slot: slot,
            page: marker.page,
            surah: marker.surah,
            surahName: marker.surahName.trim(),
          );
    final encoded = jsonEncode([
      for (final item in slots)
        if (item == null)
          null
        else
          {
            'page': item.page,
            if (item.surah != null) 'surah': item.surah,
            'surahName': item.surahName,
          },
    ]);
    await setSetting(_readingMarkersKey, encoded);
  }

  Future<void> clearReadingMarker(int slot) => setReadingMarker(slot, null);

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
