import 'package:adhan_dart/adhan_dart.dart';

import 'package:wanasmuslim/core/hijri.dart';
import 'package:wanasmuslim/data/prayer/prayer_config.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';

/// All six times of one calendar day for a configured place.
class PrayerDay {
  const PrayerDay({required this.date, required this.times});

  /// The calendar day the times belong to, as local midnight.
  final DateTime date;

  /// The five prayers plus sunrise, as device-local instants.
  ///
  /// Call [DateTime.toUtc] on a value before comparing it with a UTC
  /// reference, so the comparison does not depend on the host time zone.
  final Map<PrayerKind, DateTime> times;
}

/// Chronological order of the six daily times.
const List<PrayerKind> _sixTimes = <PrayerKind>[
  PrayerKind.fajr,
  PrayerKind.sunrise,
  PrayerKind.dhuhr,
  PrayerKind.asr,
  PrayerKind.maghrib,
  PrayerKind.isha,
];

/// The five obligatory prayers, in order. Sunrise is never "next".
const List<PrayerKind> _fivePrayers = <PrayerKind>[
  PrayerKind.fajr,
  PrayerKind.dhuhr,
  PrayerKind.asr,
  PrayerKind.maghrib,
  PrayerKind.isha,
];

CalculationParameters _parametersFor(PrayerConfig config) {
  final CalculationParameters params = switch (config.method) {
    PrayerMethod.egyptian => CalculationMethodParameters.egyptian(),
    PrayerMethod.ummAlQura => CalculationMethodParameters.ummAlQura(),
    PrayerMethod.muslimWorldLeague =>
      CalculationMethodParameters.muslimWorldLeague(),
    PrayerMethod.karachi => CalculationMethodParameters.karachi(),
    PrayerMethod.dubai => CalculationMethodParameters.dubai(),
    PrayerMethod.kuwait => CalculationMethodParameters.kuwait(),
    PrayerMethod.qatar => CalculationMethodParameters.qatar(),
    PrayerMethod.jordan => CalculationMethodParameters.jordan(),
    PrayerMethod.turkiye => CalculationMethodParameters.turkiye(),
    PrayerMethod.northAmerica => CalculationMethodParameters.northAmerica(),
    PrayerMethod.algerian => CalculationMethodParameters.algerian(),
    PrayerMethod.tunisia => CalculationMethodParameters.tunisia(),
    PrayerMethod.morocco => CalculationMethodParameters.morocco(),
  };
  params.madhab = config.hanafiAsr ? Madhab.hanafi : Madhab.shafi;
  return params;
}

/// Offline prayer times for the calendar day of [localDate] at
/// [PrayerConfig.place], using [PrayerConfig.method] and [PrayerConfig.hanafiAsr].
///
/// [localDate] only contributes its calendar day; its time of day is ignored.
PrayerDay prayerDayFor(PrayerConfig config, DateTime localDate) {
  final DateTime day = DateTime(localDate.year, localDate.month, localDate.day);
  final parameters = _parametersFor(config);
  // Umm al-Qura moves Isha to two hours after Maghrib during Ramadan, which
  // the library does not do.
  if (config.method == PrayerMethod.ummAlQura && HijriDate.of(day).month == 9) {
    parameters.ishaInterval = 120;
  }
  final PrayerTimes prayerTimes = PrayerTimes(
    date: DateTime.utc(day.year, day.month, day.day),
    coordinates: Coordinates(config.place.latitude, config.place.longitude),
    calculationParameters: parameters,
  );
  DateTime at(PrayerKind kind, DateTime calculated) =>
      calculated.toLocal().add(Duration(minutes: config.offsets[kind] ?? 0));
  return PrayerDay(
    date: day,
    times: <PrayerKind, DateTime>{
      PrayerKind.fajr: at(PrayerKind.fajr, prayerTimes.fajr),
      PrayerKind.sunrise: at(PrayerKind.sunrise, prayerTimes.sunrise),
      PrayerKind.dhuhr: at(PrayerKind.dhuhr, prayerTimes.dhuhr),
      PrayerKind.asr: at(PrayerKind.asr, prayerTimes.asr),
      PrayerKind.maghrib: at(PrayerKind.maghrib, prayerTimes.maghrib),
      PrayerKind.isha: at(PrayerKind.isha, prayerTimes.isha),
    },
  );
}

/// The local day of [now] plus its neighbours.
///
/// A host time zone far from the place shifts a prayer instant onto a
/// neighbouring local date, so one day alone can hide the true next or
/// current prayer. Three days always cover that shift (UTC offsets span
/// -12..+14).
List<PrayerDay> _daysAround(PrayerConfig config, DateTime now) {
  final DateTime base = DateTime(now.year, now.month, now.day);
  return <PrayerDay>[
    prayerDayFor(config, DateTime(base.year, base.month, base.day - 1)),
    prayerDayFor(config, base),
    prayerDayFor(config, DateTime(base.year, base.month, base.day + 1)),
  ];
}

/// The next of the five prayers after [now]; sunrise is never returned.
///
/// After Isha the result is tomorrow's Fajr.
({PrayerKind kind, DateTime at}) nextPrayer(PrayerConfig config, DateTime now) {
  final List<({PrayerKind kind, DateTime at})> upcoming =
      <({PrayerKind kind, DateTime at})>[];
  for (final PrayerDay day in _daysAround(config, now)) {
    for (final PrayerKind kind in _fivePrayers) {
      final DateTime at = day.times[kind]!;
      if (at.isAfter(now)) upcoming.add((kind: kind, at: at));
    }
  }
  if (upcoming.isEmpty) {
    // Defensive: [now] is past Isha of the last day in the window.
    final PrayerDay after = prayerDayFor(
      config,
      DateTime(now.year, now.month, now.day + 2),
    );
    return (kind: PrayerKind.fajr, at: after.times[PrayerKind.fajr]!);
  }
  upcoming.sort((a, b) => a.at.compareTo(b.at));
  return upcoming.first;
}

/// The period started by the latest of the six times that has begun.
///
/// Before Fajr this is [PrayerKind.isha] (the night that is still running).
PrayerKind currentPeriod(PrayerConfig config, DateTime now) {
  PrayerKind? period;
  DateTime? startedAt;
  for (final PrayerDay day in _daysAround(config, now)) {
    for (final PrayerKind kind in _sixTimes) {
      final DateTime at = day.times[kind]!;
      if (!at.isAfter(now) && (startedAt == null || at.isAfter(startedAt))) {
        period = kind;
        startedAt = at;
      }
    }
  }
  return period ?? PrayerKind.isha;
}

/// The user's logical day at [now], as local midnight.
///
/// A day starts at Fajr, not at 00:00: between midnight and Fajr, [now] still
/// belongs to the previous calendar day. Call this only on a wall-clock instant
/// (`now`), never on an already-computed calendar date.
DateTime logicalDay(PrayerConfig config, DateTime now) {
  final DateTime local = now.toLocal();
  PrayerDay? latest;
  DateTime? latestFajr;
  for (final PrayerDay day in _daysAround(config, local)) {
    final DateTime fajr = day.times[PrayerKind.fajr]!;
    if (!fajr.isAfter(local) &&
        (latestFajr == null || fajr.isAfter(latestFajr))) {
      latest = day;
      latestFajr = fajr;
    }
  }
  if (latest != null) return latest.date;
  return DateTime(local.year, local.month, local.day - 1);
}

/// The five prayers of [day] whose time has come by [now].
List<PrayerKind> startedPrayersForDay(PrayerDay day, DateTime now) {
  return _fivePrayers
      .where((prayer) => !day.times[prayer]!.isAfter(now))
      .toList();
}

bool hasPrayerStarted(
  PrayerConfig config,
  PrayerKind prayer,
  DateTime day,
  DateTime now,
) {
  final time = prayerDayFor(config, day).times[prayer];

  return time != null && !time.isAfter(now);
}
