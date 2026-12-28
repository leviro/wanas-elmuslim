import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/core/hijri.dart';
import 'package:wanasmuslim/data/fasting.dart';
import 'package:wanasmuslim/data/prayer/prayer_config.dart';
import 'package:wanasmuslim/data/reminders/reminder_plan.dart';
import 'package:wanasmuslim/data/reminders/reminder_settings.dart';
import 'package:wanasmuslim/features/fasting/fasting_screen.dart';

import 'support.dart';

DateTime gregorian(int year, int month, int day) =>
    HijriDate(year, month, day).toGregorian();

void main() {
  test('the fasts of the year, and never on the forbidden days', () {
    expect(fastsOn(gregorian(1448, 9, 10)), [FastKind.ramadan]);
    expect(fastsOn(gregorian(1448, 12, 9)), contains(FastKind.arafah));
    expect(fastsOn(gregorian(1448, 1, 10)), contains(FastKind.ashura));
    for (final day in [10, 11, 12, 13]) {
      expect(fastsOn(gregorian(1448, 12, day)), isEmpty);
    }
    expect(fastsOn(gregorian(1448, 10, 1)), isEmpty);
    expect(fastsOn(gregorian(1448, 10, 3)), contains(FastKind.shawwal));
    expect(fastsOn(gregorian(1448, 7, 13)), contains(FastKind.whiteDays));
    // 28 December 2026 is a Monday.
    expect(fastsOn(DateTime(2026, 12, 28)), contains(FastKind.mondayThursday));
    expect(
      fastsOn(DateTime(2026, 12, 29)),
      isNot(contains(FastKind.mondayThursday)),
    );
  });

  test('a chosen fast is announced the evening before', () {
    const settings = ReminderSettings(
      prayers: kNoAdhan,
      morning: kNoNudge,
      evening: kNoNudge,
      askAfterPrayer: false,
      sleep: DailyReminder(on: false, minutes: 0),
      fasting: {FastKind.mondayThursday},
    );
    final plan = planReminders(
      settings: settings,
      prayer: const PrayerConfig(),
      wirdTitles: const {},
      now: DateTime(2026, 12, 29, 8), // Tuesday
      days: 7,
    ).where((r) => r.payload == 'fasting').toList();
    expect(plan.map((r) => r.at), [
      DateTime(2026, 12, 30, 21), // for Thursday
      DateTime(2027, 1, 3, 21), // for Monday
    ]);
    expect(plan.first.title, contains('الاثنين والخميس'));
    // The choice survives saving.
    expect(
      ReminderSettings.decode(settings.encode()).fasting,
      settings.fasting,
    );
  });

  testWidgets('a fast is recorded and counted', (tester) async {
    final day = DateTime(2026, 12, 28, 9);
    final services = (await tester.runAsync(
      () => openTestServices(clock: () => day),
    ))!;
    await pumpScreen(tester, services, const FastingScreen());
    expect(find.text('اليوم: الاثنين والخميس'), findsOneWidget);
    expect(find.text('صمت هذا العام الهجري ٠ يومًا'), findsOneWidget);
    await tester.tap(find.text('أنا صائم'));
    await tester.pumpAndSettle();
    expect(find.text('سُجّل صيام اليوم'), findsOneWidget);
    expect(find.text('صمت هذا العام الهجري ١ يومًا'), findsOneWidget);
    final checked = await tester.runAsync(
      () => services.user.checkedItems(day),
    );
    expect(checked, contains(kFastCheckId));
  });
}
