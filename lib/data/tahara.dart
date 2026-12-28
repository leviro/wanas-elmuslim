/// Which prayers are due when a woman becomes pure at a given time. Two views
/// differ on the prayer before the current one; both are shown with sources.
library;

import 'prayer/prayer_kind.dart';

/// The fatwa giving the majority view, and the encyclopedia page giving the
/// Hanafi one (checked 2026-12-28).
const String kMajoritySource =
    'https://aliftaa.jo/Question3.aspx?QuestionId=2089';
const String kHanafiSource = 'https://dorar.net/feqhia/607';

typedef Owed = ({
  /// The prayer of the time she became pure in, or null between sunrise and
  /// Dhuhr.
  PrayerKind? current,

  /// The one the majority has her make up with it: Dhuhr with Asr, Maghrib
  /// with Isha.
  PrayerKind? earlier,
});

/// [times] are that day's, and [at] is on the same day.
Owed owedAt(DateTime at, Map<PrayerKind, DateTime> times) {
  bool from(PrayerKind kind) => !at.isBefore(times[kind]!.toLocal());
  // Before Fajr it is still the night, the time of Isha.
  if (!from(PrayerKind.fajr) || from(PrayerKind.isha)) {
    return (current: PrayerKind.isha, earlier: PrayerKind.maghrib);
  }
  if (!from(PrayerKind.sunrise)) {
    return (current: PrayerKind.fajr, earlier: null);
  }
  if (!from(PrayerKind.dhuhr)) return (current: null, earlier: null);
  if (!from(PrayerKind.asr)) {
    return (current: PrayerKind.dhuhr, earlier: null);
  }
  if (!from(PrayerKind.maghrib)) {
    return (current: PrayerKind.asr, earlier: PrayerKind.dhuhr);
  }
  return (current: PrayerKind.maghrib, earlier: null);
}
