import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';
import 'package:wanasmuslim/data/reminders/reminder_settings.dart';

void main() {
  test('one number saved by 0.4.0 still applies to every prayer', () {
    final saved = ReminderSettings.decode(
      '{"prayers":{"asr":{"adhan":true,"iqama":0}},"iqamaMinutes":20}',
    );
    expect(
      [for (final k in kAdhanPrayers) saved.effectiveIqamaMinutes(k)],
      [20, 20, 0, 20, 20],
    );
  });

  test('turning iqama off keeps minutes a prayer had of its own', () {
    const start = ReminderSettings(
      prayers: {PrayerKind.isha: PrayerAlert(iqamaMinutes: 30)},
    );
    final off = start.withIqama(false);
    expect(off.anyIqama, isFalse);
    final on = ReminderSettings.decode(off.withIqama(true).encode());
    expect(on.effectiveIqamaMinutes(PrayerKind.isha), 30);
    expect(on.effectiveIqamaMinutes(PrayerKind.maghrib), 10);
  });
}
