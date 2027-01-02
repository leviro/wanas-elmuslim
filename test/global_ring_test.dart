import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';
import 'package:wanasmuslim/data/reminders/reminder_settings.dart';

void main() {
  test('the general ring switches set one event of every prayer', () {
    const start = ReminderSettings(
      prayers: {PrayerKind.asr: PrayerAlert(beforeMinutes: 10)},
    );
    expect(start.ringsInSilent(AlertEvent.adhan), isTrue);
    expect(start.ringsInSilent(AlertEvent.iqama), isFalse);

    final loud = start.withRinging(AlertEvent.iqama, silent: true);
    final saved = ReminderSettings.decode(loud.encode());
    expect(saved.ringsInSilent(AlertEvent.iqama), isTrue);
    expect(saved.ringsInDnd(AlertEvent.iqama), isFalse);
    expect(saved.ringsInSilent(AlertEvent.adhan), isTrue);
    expect(saved.alert(PrayerKind.asr).beforeMinutes, 10);

    final quiet = saved.withRinging(
      AlertEvent.adhan,
      silent: false,
      dnd: false,
    );
    for (final kind in kAdhanPrayers) {
      expect(quiet.alert(kind).style(AlertEvent.adhan).ringInSilent, isFalse);
      expect(quiet.alert(kind).style(AlertEvent.adhan).ringInDnd, isFalse);
    }
  });
}
