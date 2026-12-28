import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';
import 'package:wanasmuslim/data/reminders/notification_service.dart';
import 'package:wanasmuslim/data/reminders/reminder_settings.dart';

void main() {
  test('only the Fajr adhan asks questions, and the choice is kept', () {
    const settings = ReminderSettings(fajrQuestions: 3);
    int questions(PrayerKind kind, AlertEvent event) => adhanAlarm(
      settings,
      kind,
      event: event,
      at: DateTime(2026, 12, 29, 5),
      title: '',
      body: '',
    ).questions;

    expect(questions(PrayerKind.fajr, AlertEvent.adhan), 3);
    expect(questions(PrayerKind.fajr, AlertEvent.iqama), 0);
    expect(questions(PrayerKind.dhuhr, AlertEvent.adhan), 0);
    expect(ReminderSettings.decode(settings.encode()).fajrQuestions, 3);
    expect(ReminderSettings.decode('{"fajrQuestions": 7}').fajrQuestions, 0);
  });
}
