import 'package:flutter_test/flutter_test.dart';

import 'package:wanasmuslim/data/checklist.dart';
import 'package:wanasmuslim/data/prayer/cities.dart';
import 'package:wanasmuslim/data/prayer/prayer_calculator.dart';
import 'package:wanasmuslim/data/prayer/prayer_config.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';

/// Reference times come from the Aladhan API and are UTC instants.
const Duration _tolerance = Duration(minutes: 2);

void expectUtc(PrayerDay day, PrayerKind kind, DateTime expectedUtc) {
  final DateTime actual = day.times[kind]!.toUtc();
  expect(
    actual.difference(expectedUtc).abs(),
    lessThanOrEqualTo(_tolerance),
    reason:
        '${kind.name}: got ${actual.toIso8601String()}, '
        'expected ${expectedUtc.toIso8601String()} (±2 min)',
  );
}

void main() {
  const PrayerPlace cairo = PrayerPlace(
    name: 'القاهرة',
    latitude: 30.0444,
    longitude: 31.2357,
  );
  const PrayerPlace makkah = PrayerPlace(
    name: 'مكة المكرمة',
    latitude: 21.4225,
    longitude: 39.8262,
  );
  const PrayerPlace london = PrayerPlace(
    name: 'لندن',
    latitude: 51.5074,
    longitude: -0.1278,
  );

  group('prayerDayFor vs Aladhan reference (UTC, ±2 min)', () {
    test('Cairo, egyptian, 2026-12-25', () {
      const config = PrayerConfig(place: cairo, method: PrayerMethod.egyptian);
      final day = prayerDayFor(config, DateTime(2026, 12, 25));

      expect(day.date, DateTime(2026, 12, 25));
      expectUtc(day, PrayerKind.fajr, DateTime.utc(2026, 12, 25, 3, 16));
      expectUtc(day, PrayerKind.sunrise, DateTime.utc(2026, 12, 25, 4, 49));
      expectUtc(day, PrayerKind.dhuhr, DateTime.utc(2026, 12, 25, 9, 55));
      expectUtc(day, PrayerKind.asr, DateTime.utc(2026, 12, 25, 12, 43));
      expectUtc(day, PrayerKind.maghrib, DateTime.utc(2026, 12, 25, 15, 2));
      expectUtc(day, PrayerKind.isha, DateTime.utc(2026, 12, 25, 16, 25));
    });

    test('Cairo, egyptian, 2026-07-15', () {
      const config = PrayerConfig(place: cairo, method: PrayerMethod.egyptian);
      final day = prayerDayFor(config, DateTime(2026, 7, 15));

      expectUtc(day, PrayerKind.fajr, DateTime.utc(2026, 7, 15, 1, 21));
      expectUtc(day, PrayerKind.sunrise, DateTime.utc(2026, 7, 15, 3, 4));
      expectUtc(day, PrayerKind.dhuhr, DateTime.utc(2026, 7, 15, 10, 1));
      expectUtc(day, PrayerKind.asr, DateTime.utc(2026, 7, 15, 13, 38));
      expectUtc(day, PrayerKind.maghrib, DateTime.utc(2026, 7, 15, 16, 58));
      expectUtc(day, PrayerKind.isha, DateTime.utc(2026, 7, 15, 18, 29));
    });

    test('Makkah, ummAlQura, 2026-12-25', () {
      const config = PrayerConfig(
        place: makkah,
        method: PrayerMethod.ummAlQura,
      );
      final day = prayerDayFor(config, DateTime(2026, 12, 25));

      expectUtc(day, PrayerKind.fajr, DateTime.utc(2026, 12, 25, 2, 34));
      expectUtc(day, PrayerKind.sunrise, DateTime.utc(2026, 12, 25, 3, 56));
      expectUtc(day, PrayerKind.dhuhr, DateTime.utc(2026, 12, 25, 9, 21));
      expectUtc(day, PrayerKind.asr, DateTime.utc(2026, 12, 25, 12, 25));
      expectUtc(day, PrayerKind.maghrib, DateTime.utc(2026, 12, 25, 14, 46));
      expectUtc(day, PrayerKind.isha, DateTime.utc(2026, 12, 25, 16, 16));
    });

    test('London, muslimWorldLeague, hanafiAsr, 2026-03-15', () {
      const config = PrayerConfig(
        place: london,
        method: PrayerMethod.muslimWorldLeague,
        hanafiAsr: true,
      );
      final day = prayerDayFor(config, DateTime(2026, 3, 15));

      expectUtc(day, PrayerKind.fajr, DateTime.utc(2026, 3, 15, 4, 23));
      expectUtc(day, PrayerKind.sunrise, DateTime.utc(2026, 3, 15, 6, 15));
      expectUtc(day, PrayerKind.dhuhr, DateTime.utc(2026, 3, 15, 12, 9));
      expectUtc(day, PrayerKind.asr, DateTime.utc(2026, 3, 15, 16, 8));
      expectUtc(day, PrayerKind.maghrib, DateTime.utc(2026, 3, 15, 18, 5));
      expectUtc(day, PrayerKind.isha, DateTime.utc(2026, 3, 15, 19, 51));
    });
  });

  group('nextPrayer', () {
    const config = PrayerConfig(place: cairo, method: PrayerMethod.egyptian);
    final day = prayerDayFor(config, DateTime(2026, 12, 25));

    test('one minute after Isha is tomorrow\'s Fajr', () {
      final DateTime now = day.times[PrayerKind.isha]!.add(
        const Duration(minutes: 1),
      );
      final ({PrayerKind kind, DateTime at}) next = nextPrayer(config, now);

      expect(next.kind, PrayerKind.fajr);
      expect(next.at.isAfter(now), isTrue);
      // "Tomorrow" is the calendar day after the day asked for (2026-12-25),
      // not the host-local day of `now`, which shifts with the host zone.
      final PrayerDay tomorrowDay = prayerDayFor(
        config,
        DateTime(2026, 12, 26),
      );
      expect(next.at.toUtc(), tomorrowDay.times[PrayerKind.fajr]!.toUtc());
    });

    test('never returns sunrise; before Fajr the next prayer is Fajr', () {
      final DateTime fajr = day.times[PrayerKind.fajr]!;

      final before = nextPrayer(
        config,
        fajr.subtract(const Duration(minutes: 1)),
      );
      expect(before.kind, PrayerKind.fajr);

      final after = nextPrayer(config, fajr.add(const Duration(minutes: 1)));
      expect(after.kind, PrayerKind.dhuhr);
      expect(after.at.isAfter(fajr), isTrue);
    });

    test('sampling every 30 minutes of the day never yields sunrise', () {
      final DateTime start = DateTime(2026, 12, 25);
      for (int i = 0; i < 48; i++) {
        final DateTime now = start.add(Duration(minutes: 30 * i));
        final ({PrayerKind kind, DateTime at}) next = nextPrayer(config, now);
        expect(next.kind, isNot(PrayerKind.sunrise), reason: 'at $now');
        expect(next.at.isAfter(now), isTrue, reason: 'at $now');
      }
    });
  });

  group('currentPeriod', () {
    const config = PrayerConfig(place: cairo, method: PrayerMethod.egyptian);
    final day = prayerDayFor(config, DateTime(2026, 12, 25));

    test('one minute before Fajr is Isha', () {
      final DateTime now = day.times[PrayerKind.fajr]!.subtract(
        const Duration(minutes: 1),
      );
      expect(currentPeriod(config, now), PrayerKind.isha);
    });

    test('exactly at a time that period starts, later times override', () {
      expect(
        currentPeriod(config, day.times[PrayerKind.fajr]!),
        PrayerKind.fajr,
      );
      expect(
        currentPeriod(
          config,
          day.times[PrayerKind.dhuhr]!.add(const Duration(minutes: 1)),
        ),
        PrayerKind.dhuhr,
      );
      expect(
        currentPeriod(
          config,
          day.times[PrayerKind.maghrib]!.add(const Duration(minutes: 1)),
        ),
        PrayerKind.maghrib,
      );
      expect(
        currentPeriod(
          config,
          day.times[PrayerKind.isha]!.add(const Duration(minutes: 1)),
        ),
        PrayerKind.isha,
      );
    });
  });

  group('PrayerConfig encode/decode', () {
    test('round trip preserves place, method and hanafiAsr', () {
      const PrayerConfig config = PrayerConfig(
        place: PrayerPlace(
          name: 'الرياض',
          latitude: 24.7136,
          longitude: 46.6753,
        ),
        method: PrayerMethod.muslimWorldLeague,
        hanafiAsr: true,
      );
      final PrayerConfig decoded = PrayerConfig.decode(config.encode());

      expect(decoded.place, config.place);
      expect(decoded.place.name, 'الرياض');
      expect(decoded.method, config.method);
      expect(decoded.hanafiAsr, config.hanafiAsr);
      expect(decoded, config);
      expect(PrayerConfig.decode(config.encode()), config);
    });

    test('default round trip', () {
      const PrayerConfig config = PrayerConfig();
      expect(PrayerConfig.decode(config.encode()), config);
      expect(config.place, kDefaultPlace);
      expect(config.method, PrayerMethod.egyptian);
      expect(config.hanafiAsr, isFalse);
    });

    test('null or invalid input gives the default config', () {
      const List<String?> invalid = <String?>[
        null,
        '',
        'not json',
        '[]',
        '{}',
        '{"place":"cairo"}',
        '{"place":{"name":"x","latitude":999,"longitude":0},'
            '"method":"egyptian","hanafi_asr":false}',
        '{"place":{"name":"x","latitude":1,"longitude":2},'
            '"method":"nope","hanafi_asr":false}',
        '{"place":{"name":"x","latitude":1,"longitude":2},'
            '"method":"egyptian"}',
        '{"place":{"name":"x","latitude":1,"longitude":2},'
            '"method":"egyptian","hanafi_asr":"yes"}',
      ];
      for (final String? raw in invalid) {
        expect(
          PrayerConfig.decode(raw),
          const PrayerConfig(),
          reason: 'raw: $raw',
        );
      }
    });
  });

  group('kCities', () {
    test('starts with the 27 Egyptian capitals, then Makkah', () {
      expect(kCities.length, 58);
      expect(kCities.first, kDefaultPlace);
      expect(kCities[27].name, 'مكة المكرمة');
      expect(kCities[28].name, 'المدينة المنورة');
      expect(kCities[29].name, 'القدس');
      expect(kCities.map((PrayerPlace c) => c.name).toSet(), hasLength(58));
      expect(kCities.any((PrayerPlace c) => c.name == 'لندن'), isTrue);
      expect(kCities.any((PrayerPlace c) => c.name == 'مقديشو'), isTrue);
    });

    test('coordinates carry at most 4 decimal places', () {
      for (final PrayerPlace city in kCities) {
        expect(
          (city.latitude * 10000).round() / 10000,
          city.latitude,
          reason: city.name,
        );
        expect(
          (city.longitude * 10000).round() / 10000,
          city.longitude,
          reason: city.name,
        );
        expect(city.latitude, inInclusiveRange(-90, 90));
        expect(city.longitude, inInclusiveRange(-180, 180));
      }
    });
  });

  test('a time moved by hand moves with it and survives storage', () {
    final DateTime day = DateTime(2026, 12, 25);
    const PrayerConfig plain = PrayerConfig();
    final PrayerConfig moved = plain.withOffset(PrayerKind.isha, -5);
    expect(
      prayerDayFor(moved, day).times[PrayerKind.isha],
      prayerDayFor(
        plain,
        day,
      ).times[PrayerKind.isha]!.subtract(const Duration(minutes: 5)),
    );
    expect(PrayerConfig.decode(moved.encode()), moved);
    expect(moved.withOffset(PrayerKind.isha, 0), plain);
    expect(plain.withOffset(PrayerKind.fajr, 500).offsets.values.single, 60);
  });

  group('Prayer completion availability', () {
    const config = PrayerConfig();
    final date = DateTime(2026, 12, 25);
    final day = prayerDayFor(config, date);

    const prayers = [
      PrayerKind.fajr,
      PrayerKind.dhuhr,
      PrayerKind.asr,
      PrayerKind.maghrib,
      PrayerKind.isha,
    ];

    test('no prayers are available before Fajr', () {
      final now = day.times[PrayerKind.fajr]!.subtract(
        const Duration(seconds: 1),
      );

      expect(startedPrayersForDay(day, now), isEmpty);
    });

    test('prayers become available exactly at their start times', () {
      for (var i = 0; i < prayers.length; i++) {
        final now = day.times[prayers[i]]!;

        expect(startedPrayersForDay(day, now), prayers.take(i + 1).toList());
      }
    });

    test('sunrise does not appear among available prayers', () {
      final now = day.times[PrayerKind.sunrise]!;

      expect(startedPrayersForDay(day, now), [PrayerKind.fajr]);
    });

    test('a prayer cannot be completed before its start time', () {
      final time = day.times[PrayerKind.asr]!;

      expect(
        hasPrayerStarted(
          config,
          PrayerKind.asr,
          date,
          time.subtract(const Duration(seconds: 1)),
        ),
        isFalse,
      );
    });

    test('a prayer can be completed exactly at its start time', () {
      expect(
        hasPrayerStarted(
          config,
          PrayerKind.asr,
          date,
          day.times[PrayerKind.asr]!,
        ),
        isTrue,
      );
    });

    test('prayers from previous days can still be completed', () {
      expect(
        hasPrayerStarted(
          config,
          PrayerKind.isha,
          date,
          DateTime.utc(2026, 12, 26, 12),
        ),
        isTrue,
      );
    });

    test('the next day starts with no prayers before Fajr', () {
      final tomorrow = prayerDayFor(config, DateTime(2026, 12, 26));

      final now = tomorrow.times[PrayerKind.fajr]!.subtract(
        const Duration(seconds: 1),
      );

      expect(startedPrayersForDay(tomorrow, now), isEmpty);
    });
  });

  group('logicalDay (Fajr-to-Fajr)', () {
    const config = PrayerConfig(place: cairo, method: PrayerMethod.egyptian);
    final date = DateTime(2026, 12, 25);
    final day = prayerDayFor(config, date);
    final fajr = day.times[PrayerKind.fajr]!;

    test('between midnight and Fajr maps to the previous calendar day', () {
      expect(
        logicalDay(config, DateTime(2026, 12, 25, 0, 1)),
        DateTime(2026, 12, 24),
      );
      expect(
        logicalDay(config, fajr.subtract(const Duration(seconds: 1))),
        DateTime(2026, 12, 24),
      );
    });

    test('at Fajr and through 23:59 maps to the current calendar day', () {
      expect(logicalDay(config, fajr), date);
      expect(logicalDay(config, DateTime(2026, 12, 25, 12)), date);
      expect(logicalDay(config, DateTime(2026, 12, 25, 23, 59)), date);
    });

    test('honours manual Fajr offset', () {
      final shifted = config.withOffset(PrayerKind.fajr, 30);
      expect(
        logicalDay(shifted, fajr.add(const Duration(minutes: 15))),
        DateTime(2026, 12, 24),
      );
      expect(logicalDay(shifted, fajr.add(const Duration(minutes: 30))), date);
    });

    test('Isha falling after midnight stays on the previous logical day', () {
      // High-latitude summer: Stockholm on 2026-06-21 has Isha after 00:00.
      const stockholm = PrayerConfig(
        place: PrayerPlace(
          name: 'ستوكهولم',
          latitude: 59.3293,
          longitude: 18.0686,
        ),
        method: PrayerMethod.muslimWorldLeague,
      );
      final june21 = DateTime(2026, 6, 21);
      final june22 = DateTime(2026, 6, 22);
      final isha = prayerDayFor(stockholm, june21).times[PrayerKind.isha]!;
      final nextFajr = prayerDayFor(stockholm, june22).times[PrayerKind.fajr]!;

      // Ensure our test fixture genuinely puts Isha after local midnight
      // (or use an offset if host timezone shifts it onto June 21).
      final PrayerConfig effectiveConfig;
      final DateTime effectiveIsha;
      final DateTime effectiveNextFajr;
      if (isha.day == june22.day && isha.isBefore(nextFajr)) {
        effectiveConfig = stockholm;
        effectiveIsha = isha;
        effectiveNextFajr = nextFajr;
      } else {
        // Construct a place where Isha is strictly after host local midnight
        // and before next day's Fajr, independent of the host timezone.
        final baseIsha = prayerDayFor(config, date).times[PrayerKind.isha]!;
        final minsToMidnight = DateTime(
          date.year,
          date.month,
          date.day + 1,
        ).difference(baseIsha).inMinutes;
        // Shift longitude west so Isha lands ~00:25 host local time.
        final westLon = cairo.longitude - (minsToMidnight + 25) / 4.0;
        effectiveConfig = PrayerConfig(
          place: PrayerPlace(name: 'غرب', latitude: 30.0, longitude: westLon),
          method: PrayerMethod.egyptian,
        );
        effectiveIsha = prayerDayFor(
          effectiveConfig,
          date,
        ).times[PrayerKind.isha]!;
        effectiveNextFajr = prayerDayFor(
          effectiveConfig,
          DateTime(2026, 12, 26),
        ).times[PrayerKind.fajr]!;
      }

      final expectedDay = effectiveConfig == stockholm ? june21 : date;
      final expectedNext = effectiveConfig == stockholm
          ? june22
          : DateTime(2026, 12, 26);

      expect(effectiveIsha.day, expectedNext.day);
      expect(effectiveIsha.isBefore(effectiveNextFajr), isTrue);

      // After midnight, 1 minute before Isha: logical day is still yesterday,
      // and Isha + after:isha are still locked.
      final beforeIsha = effectiveIsha.subtract(const Duration(minutes: 1));
      expect(logicalDay(effectiveConfig, beforeIsha), expectedDay);
      expect(
        isTaskAvailable(
          'prayer:isha',
          effectiveConfig,
          expectedDay,
          beforeIsha,
        ),
        isFalse,
      );
      expect(
        isTaskAvailable('after:isha', effectiveConfig, expectedDay, beforeIsha),
        isFalse,
      );

      // After Isha and before next Fajr: logical day is still yesterday,
      // and Isha + after:isha are open!
      final afterIsha = effectiveIsha.add(const Duration(minutes: 5));
      expect(logicalDay(effectiveConfig, afterIsha), expectedDay);
      expect(
        isTaskAvailable('prayer:isha', effectiveConfig, expectedDay, afterIsha),
        isTrue,
      );
      expect(
        isTaskAvailable('after:isha', effectiveConfig, expectedDay, afterIsha),
        isTrue,
      );

      // At next day's Fajr: logical day advances and next day's Isha is locked.
      expect(logicalDay(effectiveConfig, effectiveNextFajr), expectedNext);
      expect(
        isTaskAvailable(
          'prayer:isha',
          effectiveConfig,
          expectedNext,
          effectiveNextFajr,
        ),
        isFalse,
      );
    });
  });
}
