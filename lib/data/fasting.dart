/// Which days are fasted, computed from the Hijri date.
library;

import '../core/dates.dart';
import '../core/hijri.dart';

/// What makes a day one to fast.
enum FastKind {
  ramadan('رمضان'),
  arafah('يوم عرفة'),
  ashura('عاشوراء'),
  tasua('تاسوعاء'),
  dhulHijjah('عشر ذي الحجة'),
  shawwal('ست من شوال'),
  whiteDays('الأيام البيض'),
  mondayThursday('الاثنين والخميس');

  const FastKind(this.arabicName);

  final String arabicName;
}

/// The kinds a reminder can be asked for. Ramadan needs none.
const List<FastKind> kRemindableFasts = [
  FastKind.arafah,
  FastKind.ashura,
  FastKind.tasua,
  FastKind.dhulHijjah,
  FastKind.shawwal,
  FastKind.whiteDays,
  FastKind.mondayThursday,
];

/// The two feasts and the days of tashriq, on which nobody fasts.
bool fastingForbidden(HijriDate d) =>
    (d.month == 10 && d.day == 1) ||
    (d.month == 12 && d.day >= 10 && d.day <= 13);

/// Why [date] is a day to fast, empty for an ordinary day or a forbidden one.
List<FastKind> fastsOn(DateTime date, {int offset = 0}) {
  final h = HijriDate.of(date, offset: offset);
  if (fastingForbidden(h)) return const [];
  if (h.month == 9) return const [FastKind.ramadan];
  return [
    if (h.month == 12 && h.day == 9) FastKind.arafah,
    if (h.month == 1 && h.day == 10) FastKind.ashura,
    if (h.month == 1 && h.day == 9) FastKind.tasua,
    if (h.month == 12 && h.day < 9) FastKind.dhulHijjah,
    // Any six days of Shawwal count; the ones after the feast are suggested.
    if (h.month == 10 && h.day >= 2 && h.day <= 7) FastKind.shawwal,
    if (h.day >= 13 && h.day <= 15) FastKind.whiteDays,
    if (date.weekday == DateTime.monday || date.weekday == DateTime.thursday)
      FastKind.mondayThursday,
  ];
}

/// The id under which a fasted day is kept in the daily checks.
const String kFastCheckId = 'fast';

/// Days fasted since the first of this Hijri year.
int fastedThisYear(
  Map<String, Set<String>> history,
  DateTime today, {
  int offset = 0,
}) {
  final start = HijriDate(
    HijriDate.of(today, offset: offset).year,
    1,
    1,
  ).toGregorian(offset: offset);
  final from = formatLocalDay(start);
  return history.entries
      .where(
        (e) => e.key.compareTo(from) >= 0 && e.value.contains(kFastCheckId),
      )
      .length;
}
