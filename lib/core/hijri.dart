/// Hijri dates from the Umm al-Qura calendar, computed on the device.
///
/// Countries that follow moon sighting can differ by a day or two, so every
/// conversion takes the user's [offset] in days.
library;

import 'package:hijri/hijri_calendar.dart';

const List<String> kHijriMonthNames = [
  'المحرم',
  'صفر',
  'ربيع الأول',
  'ربيع الآخر',
  'جمادى الأولى',
  'جمادى الآخرة',
  'رجب',
  'شعبان',
  'رمضان',
  'شوال',
  'ذو القعدة',
  'ذو الحجة',
];

class HijriDate {
  const HijriDate(this.year, this.month, this.day);

  /// The Hijri date of [date], shifted by [offset] days.
  factory HijriDate.of(DateTime date, {int offset = 0}) {
    final h = HijriCalendar.fromDate(
      DateTime(date.year, date.month, date.day + offset),
    );
    return HijriDate(h.hYear, h.hMonth, h.hDay);
  }

  final int year;

  /// 1 (المحرم) to 12 (ذو الحجة).
  final int month;
  final int day;

  String get monthName => kHijriMonthNames[month - 1];

  /// The Gregorian day this date falls on, undoing [offset].
  DateTime toGregorian({int offset = 0}) {
    final g = HijriCalendar().hijriToGregorian(year, month, day);
    return DateTime(g.year, g.month, g.day - offset);
  }

  static int monthLength(int year, int month) =>
      HijriCalendar().getDaysInMonth(year, month);

  /// Days of the year that Muslims commonly observe. Empty on other days.
  List<String> get occasions => [
    if (month == 1 && day == 1) 'رأس السنة الهجرية',
    if (month == 1 && day == 9) 'تاسوعاء',
    if (month == 1 && day == 10) 'عاشوراء',
    if (month == 9 && day == 1) 'أول رمضان',
    if (month == 10 && day == 1) 'عيد الفطر',
    if (month == 12 && day == 9) 'يوم عرفة',
    if (month == 12 && day == 10) 'عيد الأضحى',
    if (month == 12 && day >= 11 && day <= 13) 'أيام التشريق',
    // 13 Dhu al-Hijjah is a day of tashriq, and Ramadan is fasted anyway.
    if (day >= 13 && day <= 15 && month != 9 && !(month == 12 && day == 13))
      'الأيام البيض',
  ];

  @override
  bool operator ==(Object other) =>
      other is HijriDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => '$year-$month-$day';
}
