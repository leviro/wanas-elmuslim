import 'dart:convert';

import 'prayer_kind.dart';

/// The most a time can be moved by hand, either way.
const int kMaxPrayerOffset = 60;

/// A geographic place whose prayer times are calculated offline on device.
///
/// Coordinates are decimal degrees (WGS84).
class PrayerPlace {
  const PrayerPlace({
    required this.name,
    required this.latitude,
    required this.longitude,
  });

  /// Display name, Arabic.
  final String name;

  /// Decimal degrees, -90..90.
  final double latitude;

  /// Decimal degrees, -180..180.
  final double longitude;

  Map<String, Object?> toJson() => <String, Object?>{
    'name': name,
    'latitude': latitude,
    'longitude': longitude,
  };

  factory PrayerPlace.fromJson(Map<String, dynamic> json) => PrayerPlace(
    name: json['name'] as String,
    latitude: (json['latitude'] as num).toDouble(),
    longitude: (json['longitude'] as num).toDouble(),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PrayerPlace &&
          other.name == name &&
          other.latitude == latitude &&
          other.longitude == longitude);

  @override
  int get hashCode => Object.hash(name, latitude, longitude);

  @override
  String toString() => 'PrayerPlace($name, $latitude, $longitude)';
}

/// The default place: Cairo.
const PrayerPlace kDefaultPlace = PrayerPlace(
  name: 'القاهرة',
  latitude: 30.0444,
  longitude: 31.2357,
);

/// Offline calculation method. [arabicName] is the user-facing label.
enum PrayerMethod {
  egyptian('الهيئة المصرية'),
  ummAlQura('أم القرى'),
  muslimWorldLeague('رابطة العالم الإسلامي'),
  karachi('جامعة كراتشي'),
  dubai('دبي'),
  kuwait('الكويت'),
  qatar('قطر'),
  jordan('الأردن'),
  turkiye('تركيا'),
  northAmerica('أمريكا الشمالية'),
  algerian('الجزائر'),
  tunisia('تونس'),
  morocco('المغرب');

  const PrayerMethod(this.arabicName);

  final String arabicName;
}

/// User-selected place, calculation method and Asr madhab.
class PrayerConfig {
  const PrayerConfig({
    this.place = kDefaultPlace,
    this.method = PrayerMethod.egyptian,
    this.hanafiAsr = false,
    this.offsets = const {},
  });

  final PrayerPlace place;
  final PrayerMethod method;

  /// True for the Hanafi Asr (shadow factor 2), false for Shafi.
  final bool hanafiAsr;

  /// Minutes added to a calculated time, to match the local mosque. Times that
  /// are not moved are left out.
  final Map<PrayerKind, int> offsets;

  PrayerConfig withOffset(PrayerKind kind, int minutes) {
    final next = {
      ...offsets,
      kind: minutes.clamp(-kMaxPrayerOffset, kMaxPrayerOffset),
    };
    if (minutes == 0) next.remove(kind);
    return copyWith(offsets: next);
  }

  PrayerConfig copyWith({
    PrayerPlace? place,
    PrayerMethod? method,
    bool? hanafiAsr,
    Map<PrayerKind, int>? offsets,
  }) => PrayerConfig(
    place: place ?? this.place,
    method: method ?? this.method,
    hanafiAsr: hanafiAsr ?? this.hanafiAsr,
    offsets: offsets ?? this.offsets,
  );

  /// Stable JSON string for local storage.
  String encode() => jsonEncode(<String, Object?>{
    'place': place.toJson(),
    'method': method.name,
    'hanafi_asr': hanafiAsr,
    if (offsets.isNotEmpty)
      'offsets': {for (final e in offsets.entries) e.key.name: e.value},
  });

  /// Returns [const PrayerConfig] for null, malformed or out-of-range input.
  factory PrayerConfig.decode(String? raw) {
    if (raw == null) return const PrayerConfig();
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return const PrayerConfig();

      final Object? placeJson = decoded['place'];
      if (placeJson is! Map<String, dynamic>) return const PrayerConfig();
      final Object? name = placeJson['name'];
      final Object? latitude = placeJson['latitude'];
      final Object? longitude = placeJson['longitude'];
      if (name is! String ||
          name.isEmpty ||
          latitude is! num ||
          longitude is! num) {
        return const PrayerConfig();
      }
      final double lat = latitude.toDouble();
      final double lng = longitude.toDouble();
      if (lat < -90 || lat > 90 || lng < -180 || lng > 180) {
        return const PrayerConfig();
      }

      final Object? methodJson = decoded['method'];
      if (methodJson is! String) return const PrayerConfig();
      final PrayerMethod? method = switch (methodJson) {
        'egyptian' => PrayerMethod.egyptian,
        'ummAlQura' => PrayerMethod.ummAlQura,
        'muslimWorldLeague' => PrayerMethod.muslimWorldLeague,
        'karachi' => PrayerMethod.karachi,
        'dubai' => PrayerMethod.dubai,
        'kuwait' => PrayerMethod.kuwait,
        'qatar' => PrayerMethod.qatar,
        'jordan' => PrayerMethod.jordan,
        'turkiye' => PrayerMethod.turkiye,
        'northAmerica' => PrayerMethod.northAmerica,
        'algerian' => PrayerMethod.algerian,
        'tunisia' => PrayerMethod.tunisia,
        'morocco' => PrayerMethod.morocco,
        _ => null,
      };
      if (method == null) return const PrayerConfig();

      final Object? hanafi = decoded['hanafi_asr'];
      if (hanafi is! bool) return const PrayerConfig();

      final Object? moved = decoded['offsets'];
      return PrayerConfig(
        place: PrayerPlace(name: name, latitude: lat, longitude: lng),
        method: method,
        hanafiAsr: hanafi,
        offsets: {
          if (moved is Map)
            for (final kind in PrayerKind.values)
              if (moved[kind.name] case final int minutes
                  when minutes != 0 && minutes.abs() <= kMaxPrayerOffset)
                kind: minutes,
        },
      );
    } catch (_) {
      return const PrayerConfig();
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PrayerConfig &&
          other.place == place &&
          other.method == method &&
          other.hanafiAsr == hanafiAsr &&
          other.offsets.length == offsets.length &&
          offsets.entries.every((e) => other.offsets[e.key] == e.value));

  @override
  int get hashCode => Object.hash(
    place,
    method,
    hanafiAsr,
    Object.hashAllUnordered(
      offsets.entries.map((e) => Object.hash(e.key, e.value)),
    ),
  );

  @override
  String toString() =>
      'PrayerConfig(${place.name}, ${method.name}, hanafiAsr: $hanafiAsr)';
}
