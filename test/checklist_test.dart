import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/data/checklist.dart';
import 'package:wanasmuslim/data/reminders/reminder_settings.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';
import 'package:wanasmuslim/data/user_store.dart';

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
    ]);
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
}
