import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/app/widget_sync.dart';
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
  });
}
