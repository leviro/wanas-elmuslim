import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/data/app_settings.dart';
import 'package:wanasmuslim/data/companion.dart';
import 'package:wanasmuslim/data/prayer/prayer_calculator.dart';
import 'package:wanasmuslim/data/prayer/prayer_config.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';
import 'package:wanasmuslim/data/reminders/reminder_plan.dart';
import 'package:wanasmuslim/data/reminders/reminder_settings.dart';
import 'package:wanasmuslim/data/tahara.dart';
import 'package:wanasmuslim/features/tahara/tahara_screen.dart';

import 'support.dart';

void main() {
  test('what is due depends on when she became pure', () {
    DateTime at(int hour, [int minute = 0]) =>
        DateTime(2026, 12, 28, hour, minute);
    final times = {
      PrayerKind.fajr: at(5, 17),
      PrayerKind.sunrise: at(6, 50),
      PrayerKind.dhuhr: at(11, 58),
      PrayerKind.asr: at(14, 45),
      PrayerKind.maghrib: at(17, 3),
      PrayerKind.isha: at(18, 26),
    };
    Owed due(int hour) => owedAt(at(hour), times);
    expect(due(3), (current: PrayerKind.isha, earlier: PrayerKind.maghrib));
    expect(due(6), (current: PrayerKind.fajr, earlier: null));
    expect(due(9), (current: null, earlier: null));
    expect(due(13), (current: PrayerKind.dhuhr, earlier: null));
    expect(due(15), (current: PrayerKind.asr, earlier: PrayerKind.dhuhr));
    expect(due(18), (current: PrayerKind.maghrib, earlier: null));
    expect(due(23), (current: PrayerKind.isha, earlier: PrayerKind.maghrib));
  });

  test('she is reminded the day before, then asked until it ends', () {
    const settings = ReminderSettings(
      prayers: kNoAdhan,
      morning: kNoNudge,
      evening: kNoNudge,
      askAfterPrayer: false,
      sleep: DailyReminder(on: false, minutes: 0),
    );
    final plan = planReminders(
      settings: settings,
      prayer: const PrayerConfig(),
      wirdTitles: const {},
      now: DateTime(2026, 12, 29, 8),
      excuse: (start: DateTime(2026, 12, 28), days: 7),
    ).where((r) => r.payload == 'tahara').toList();
    // Seven days from the 28th end on 3 January.
    expect(plan.first.at, DateTime(2027, 1, 2, 18));
    expect(plan.first.body, contains('جهّزي'));
    expect(plan[1].at, DateTime(2027, 1, 3, 10));
    expect(plan.every((r) => r.discreet), isTrue);
  });

  testWidgets('saying she is pure shows what is due, and ends the excuse', (
    tester,
  ) async {
    var now = DateTime(2026, 12, 28, 16);
    final services = (await tester.runAsync(
      () => openTestServices(clock: () => now),
    ))!;
    // Half an hour into Asr, whatever time zone the machine is in.
    now = prayerDayFor(
      services.user.prayerConfig,
      now,
    ).times[PrayerKind.asr]!.add(const Duration(minutes: 30));
    await tester.runAsync(() async {
      await services.user.setGender(Gender.woman);
      await services.user.setExcused(true, DateTime(2026, 12, 22));
    });
    await pumpScreen(tester, services, const TaharaScreen());
    expect(find.textContaining('اليوم ٧ من العذر'), findsOneWidget);
    await tester.tap(find.text('طهرتُ'));
    await tester.pumpAndSettle();
    final ok = MaterialLocalizations.of(
      tester.element(find.byType(TimePickerDialog)),
    ).okButtonLabel;
    await tester.tap(find.text(ok));
    await tester.pumpAndSettle();
    expect(find.text('اغتسلي ثم صلّي العصر.'), findsOneWidget);
    expect(find.textContaining('تقضين الظهر'), findsOneWidget);
    expect(services.user.excuseStarted, isNull);
    expect(services.user.excused(now), isFalse);
    expect(services.user.restsOn(now), isTrue);
    // The ahadith on washing are there to read.
    await tester.scrollUntilVisible(
      find.text('خذي فرصة من مسكٍ فتطهري بها'),
      200,
    );
    expect(find.text('خذي فرصة من مسكٍ فتطهري بها'), findsOneWidget);
  });
}
