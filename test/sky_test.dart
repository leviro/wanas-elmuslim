import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/data/prayer/prayer_calculator.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';
import 'package:wanasmuslim/theme/sky.dart';

void main() {
  DateTime at(int hour, [int minute = 0]) =>
      DateTime(2026, 12, 25, hour, minute);
  final day = PrayerDay(
    date: at(0),
    times: {
      PrayerKind.fajr: at(5, 15),
      PrayerKind.sunrise: at(6, 45),
      PrayerKind.dhuhr: at(12),
      PrayerKind.asr: at(14, 45),
      PrayerKind.maghrib: at(17),
      PrayerKind.isha: at(18, 30),
    },
  );

  test('the sky follows the clock', () {
    expect(Sky.at(at(3), day), Sky.night);
    expect(Sky.at(at(5, 30), day), Sky.dawn);
    expect(Sky.at(at(7), day), Sky.sunrise);
    expect(Sky.at(at(11), day), Sky.noon);
    expect(Sky.at(at(15), day), Sky.afternoon);
    expect(Sky.at(at(17, 10), day), Sky.sunset);
    expect(Sky.at(at(22), day), Sky.night);
  });

  test('the sun and moon cross from rising to setting', () {
    expect(Sky.travel(at(6, 45), day), 0);
    expect(Sky.travel(at(11, 52), day), closeTo(0.5, 0.01));
    expect(Sky.travel(at(17), day), 0);
    final midnight = Sky.travel(at(0), day);
    expect(midnight, greaterThan(0.4));
    expect(midnight, lessThan(0.6));
  });

  test('the glow of the sun or moon is never cut by the top edge', () {
    // The home card, and one row of the prayer times.
    for (final size in const [Size(330, 140), Size(330, 60)]) {
      for (final sky in Sky.values) {
        final body = SkyPainter(
          sky,
          body: const Offset(0.5, 0.14),
        ).bodyIn(size);
        expect(body.centre.dy - body.reach, greaterThanOrEqualTo(0));
      }
    }
  });
}
