import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/data/checklist.dart';
import 'package:wanasmuslim/data/prayer/prayer_calculator.dart';
import 'package:wanasmuslim/data/prayer/prayer_config.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';
import 'package:wanasmuslim/data/reminders/reminder_settings.dart';
import 'package:wanasmuslim/data/user_store.dart';

import 'support.dart';

void main() {
  test('the list follows the day, with wirds and reminders after it', () {
    final items = dailyChecklist(
      wirds: const [Wird(id: 3, label: 'ورد', target: null, done: 0)],
      reminders: const ReminderSettings(
        custom: [
          CustomReminder(id: 1, title: 'سنة', minutes: 60, weekdays: {5}),
          CustomReminder(id: 2, title: 'ورد', minutes: 60, wirdId: 3),
          CustomReminder(id: 4, title: 'الخميس', minutes: 60, weekdays: {4}),
        ],
      ),
      day: DateTime(2026, 12, 25), // a Friday
    );
    expect(items.map((i) => i.id), [
      'prayer:fajr',
      'after:fajr',
      'adhkar:morning',
      'prayer:dhuhr',
      'after:dhuhr',
      'prayer:asr',
      'after:asr',
      'prayer:maghrib',
      'after:maghrib',
      'adhkar:evening',
      'prayer:isha',
      'after:isha',
      'adhkar:sleep',
      'wird:3',
      'custom:1',
      kDailyAyahCheck,
      kDailyDhikrCheck,
    ]);
    expect(items[items.length - 2].link, 'daily:ayah');
    expect(items.last.link, 'daily:dhikr');
  });

  test('reminder settings survive storage and bad data', () {
    const settings = ReminderSettings(
      prayers: {PrayerKind.asr: PrayerAlert(adhan: true, iqamaMinutes: 15)},
      morning: AdhkarNudge(start: 400, every: 30),
      afterPrayerOn: true,
      custom: [CustomReminder(id: 7, title: 'x', minutes: 1, wirdId: 2)],
    );
    final back = ReminderSettings.decode(settings.encode());
    expect(back.encode(), settings.encode());
    expect(back.anyOn, isTrue);
    // Damaged data falls back to the defaults: the adhan and follow-ups.
    for (final raw in ['{"custom": 5}', 'not json']) {
      final fallback = ReminderSettings.decode(raw);
      expect(fallback.custom, isEmpty);
      expect(fallback.morning.on, isTrue);
      expect(fallback.askAfterPrayer, isTrue);
      expect(fallback.alert(PrayerKind.fajr).adhan, isTrue);
    }
  });

  test(
    'prayers and after-prayer adhkar are locked before prayer time',
    () async {
      const config = PrayerConfig();
      final day = DateTime(2026, 12, 25);
      final times = prayerDayFor(config, day).times;
      final asr = times[PrayerKind.asr]!;
      final beforeAsr = asr.subtract(const Duration(seconds: 1));

      expect(taskAvailableAt('prayer:asr', config, day), asr);
      expect(taskAvailableAt('after:asr', config, day), asr);
      expect(taskAvailableAt('adhkar:morning', config, day), isNull);
      expect(taskAvailableAt('wird:1', config, day), isNull);

      expect(isTaskAvailable('prayer:asr', config, day, beforeAsr), isFalse);
      expect(isTaskAvailable('after:asr', config, day, beforeAsr), isFalse);
      expect(isTaskAvailable('adhkar:morning', config, day, beforeAsr), isTrue);

      expect(isTaskAvailable('prayer:asr', config, day, asr), isTrue);
      expect(isTaskAvailable('after:asr', config, day, asr), isTrue);

      final services = await openTestServices();
      addTearDown(services.user.close);

      expect(
        await setTaskChecked(services.user, 'prayer:asr', day, true, beforeAsr),
        isFalse,
      );
      expect(
        await setTaskChecked(services.user, 'after:asr', day, true, beforeAsr),
        isFalse,
      );
      expect(await services.user.checkedItems(day), isEmpty);

      expect(
        await setTaskChecked(services.user, 'prayer:asr', day, true, asr),
        isTrue,
      );
      expect(
        await setTaskChecked(services.user, 'after:asr', day, true, asr),
        isTrue,
      );
      expect(
        await services.user.checkedItems(day),
        containsAll(['prayer:asr', 'after:asr']),
      );
    },
  );
}
