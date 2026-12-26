import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/core/dates.dart';
import 'package:wanasmuslim/core/hijri.dart';
import 'package:wanasmuslim/data/prayer/prayer_calculator.dart';
import 'package:wanasmuslim/data/prayer/prayer_config.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';

void main() {
  test('matches the Umm al-Qura announcements', () {
    expect(HijriDate.of(DateTime(2026, 2, 18)), const HijriDate(1447, 9, 1));
    expect(HijriDate.of(DateTime(2026, 3, 20)), const HijriDate(1447, 10, 1));
  });

  test('converts both ways with the user offset', () {
    for (var offset = -2; offset <= 2; offset++) {
      final date = DateTime(2026, 12, 26);
      final hijri = HijriDate.of(date, offset: offset);
      expect(hijri.toGregorian(offset: offset), date, reason: '$offset');
    }
  });

  test('month lengths are 29 or 30 and cover a year', () {
    var days = 0;
    for (var m = 1; m <= 12; m++) {
      final length = HijriDate.monthLength(1448, m);
      expect(length, anyOf(29, 30));
      days += length;
    }
    expect(days, anyOf(354, 355));
  });

  test('marks occasions', () {
    expect(const HijriDate(1448, 10, 1).occasions, ['عيد الفطر']);
    expect(const HijriDate(1448, 12, 13).occasions, ['أيام التشريق']);
    expect(const HijriDate(1448, 3, 14).occasions, ['الأيام البيض']);
    expect(const HijriDate(1448, 9, 14).occasions, isEmpty);
  });

  test('Umm al-Qura Isha is two hours after Maghrib in Ramadan', () {
    const config = PrayerConfig(
      method: PrayerMethod.ummAlQura,
      place: PrayerPlace(name: 'مكة', latitude: 21.4225, longitude: 39.8262),
    );
    Duration gap(DateTime date) {
      final times = prayerDayFor(config, date).times;
      return times[PrayerKind.isha]!.difference(times[PrayerKind.maghrib]!);
    }

    // Reference: Aladhan method 4 gives 18:21 and 20:21 on 2026-02-20.
    expect(gap(DateTime(2026, 2, 20)), const Duration(minutes: 120));
    expect(gap(DateTime(2026, 12, 25)), const Duration(minutes: 90));
  });

  test('weeks start on Saturday', () {
    for (var day = 19; day <= 25; day++) {
      expect(
        WirdPeriod.week.start(DateTime(2026, 12, day)),
        DateTime(2026, 12, 19),
      );
    }
  });
}
