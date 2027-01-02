import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/app/widget_sync.dart';
import 'package:wanasmuslim/data/app_settings.dart';
import 'package:wanasmuslim/data/checklist.dart';
import 'package:wanasmuslim/data/prayer/prayer_calculator.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';
import 'package:wanasmuslim/data/reminders/reminder_settings.dart';

import 'support.dart';

void main() {
  testWidgets('each prayer goes to the widgets with its iqama', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;
    final now = DateTime(2026, 12, 28, 9);
    await tester.runAsync(
      () => services.user.setReminders(
        const ReminderSettings(
          prayers: {PrayerKind.dhuhr: PrayerAlert(iqamaMinutes: 25)},
        ),
      ),
    );
    final days =
        (jsonDecode(widgetSchedule(services.user, now))
                as Map<String, Object?>)['days']!
            as List<Object?>;
    final prayers = ((days[1]! as Map)['prayers'] as List).cast<Map>();
    Duration gap(Map prayer) => Duration(
      milliseconds: (prayer['iqama'] as int) - (prayer['at'] as int),
    );
    final byName = {for (final p in prayers) p['name'] as String: p};
    expect(
      gap(byName[PrayerKind.dhuhr.arabicName]!),
      const Duration(minutes: 25),
    );
    expect(
      gap(byName[PrayerKind.asr.arabicName]!),
      const Duration(minutes: kDefaultIqamaMinutes),
    );
    expect(byName[PrayerKind.asr.arabicName]!['iqamaTime'], isNotEmpty);
    expect((days[0]! as Map)['day'], '2026-12-27');
    expect((days[1]! as Map)['day'], '2026-12-28');
  });

  testWidgets(
    'widget tasks key by logical day before Fajr and attach availableAt to prayers and after-prayer adhkar',
    (tester) async {
      final services = (await tester.runAsync(openTestServices))!;
      addTearDown(() => tester.runAsync(services.user.close));

      // 01:30 AM on Dec 28 (before Fajr) -> logical day is 2026-12-27.
      final beforeFajr = DateTime(2026, 12, 28, 1, 30);
      final tasks = (await tester.runAsync(
        () => widgetTasks(services.user, beforeFajr),
      ))!;

      expect(tasks.keys.first, '2026-12-27');
      expect(tasks.keys, contains('2026-12-28'));

      final dec27List = (tasks['2026-12-27']! as List).cast<Map>();
      final byId = {for (final item in dec27List) item['id'] as String: item};
      final dec27Times = prayerDayFor(
        services.user.prayerConfig,
        DateTime(2026, 12, 27),
      ).times;

      expect(
        byId['prayer:isha']!['availableAt'],
        dec27Times[PrayerKind.isha]!.millisecondsSinceEpoch,
      );
      expect(byId['prayer:isha']!['availableTime'], isNotEmpty);
      expect(
        byId['after:isha']!['availableAt'],
        dec27Times[PrayerKind.isha]!.millisecondsSinceEpoch,
      );
      expect(byId['adhkar:morning']!.containsKey('availableAt'), isFalse);
      expect(byId[kDailyAyahCheck]!['title'], 'آية اليوم');
      expect(byId[kDailyAyahCheck]!.containsKey('availableAt'), isFalse);
      expect(byId[kDailyDhikrCheck]!['title'], 'ذكر اليوم');
      expect(byId[kDailyDhikrCheck]!.containsKey('availableAt'), isFalse);
    },
  );

  testWidgets('widget schedule uses general iqama minutes unless overridden', (
    tester,
  ) async {
    final services = (await tester.runAsync(openTestServices))!;
    addTearDown(() => tester.runAsync(services.user.close));
    final now = DateTime(2026, 12, 28, 9);
    await tester.runAsync(
      () => services.user.setReminders(
        const ReminderSettings(
          iqamaOn: true,
          iqamaPlan: {
            PrayerKind.fajr: 20,
            PrayerKind.asr: 20,
            PrayerKind.maghrib: 20,
            PrayerKind.isha: 20,
          },
          prayers: {PrayerKind.dhuhr: PrayerAlert(iqamaMinutes: 10)},
        ),
      ),
    );
    final days =
        (jsonDecode(widgetSchedule(services.user, now))
                as Map<String, Object?>)['days']!
            as List<Object?>;
    final prayers = ((days[1]! as Map)['prayers'] as List).cast<Map>();
    Duration gap(Map prayer) => Duration(
      milliseconds: (prayer['iqama'] as int) - (prayer['at'] as int),
    );
    final byName = {for (final p in prayers) p['name'] as String: p};
    expect(
      gap(byName[PrayerKind.dhuhr.arabicName]!),
      const Duration(minutes: 10),
    );
    expect(
      gap(byName[PrayerKind.asr.arabicName]!),
      const Duration(minutes: 20),
    );
  });
}
