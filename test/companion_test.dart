import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/core/dates.dart';
import 'package:wanasmuslim/data/companion.dart';
import 'package:wanasmuslim/data/prayer/prayer_calculator.dart';
import 'package:wanasmuslim/data/prayer/prayer_config.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';
import 'package:wanasmuslim/data/reminders/reminder_plan.dart';
import 'package:wanasmuslim/data/reminders/reminder_settings.dart';
import 'package:wanasmuslim/data/tasks.dart';
import 'package:wanasmuslim/features/companion/follow_up_screen.dart';
import 'package:wanasmuslim/features/prayer/prayer_format.dart';

import 'support.dart';

void main() {
  final day = DateTime(2026, 12, 25);

  List<PlannedReminder> plan(
    ReminderSettings settings, {
    bool Function(DateTime)? excused,
  }) => planReminders(
    settings: settings,
    prayer: const PrayerConfig(),
    wirdTitles: const {},
    now: DateTime(2026, 12, 25, 0, 1),
    excused: excused,
    days: 1,
  );

  test('an excuse covers the days from its start until it ends', () async {
    final services = await openTestServices();
    final user = services.user;
    await user.setExcused(true, DateTime(2026, 12, 20));
    // Only a woman is excused.
    expect(user.excused(DateTime(2026, 12, 22)), isFalse);
    await user.setGender(Gender.woman);
    expect(user.excused(DateTime(2026, 12, 19)), isFalse);
    expect(user.excused(DateTime(2026, 12, 22)), isTrue);
    await user.setExcused(false, day);
    expect(user.excused(DateTime(2026, 12, 24)), isTrue);
    expect(user.excused(day), isFalse);
    // Started and ended the same day leaves nothing behind.
    await user.setExcused(true, DateTime(2026, 12, 27));
    await user.setExcused(false, DateTime(2026, 12, 27));
    expect(user.excused(DateTime(2026, 12, 27)), isFalse);
  });

  test('the streak counts whole days, and today only once complete', () {
    final all = {for (final t in kMandatoryTasks) t.id};
    String key(int back) =>
        formatLocalDay(DateTime(day.year, day.month, day.day - back));
    final history = {
      key(1): all,
      key(2): all,
      key(3): {'adhkar:morning', 'adhkar:evening'},
    };
    int streak({bool Function(DateTime)? excused}) => obligationStreak(
      history: history,
      excused: excused ?? (_) => false,
      today: day,
    );
    expect(streak(), 2);
    // An excused day asks for the adhkar only.
    expect(streak(excused: (d) => formatLocalDay(d) == key(3)), 3);
    history[key(0)] = all;
    expect(streak(), 3);
  });

  test('a follow-up comes 20 minutes after each adhan', () {
    final settings = kQuiet.copyWith(askAfterPrayer: true);
    final asks = plan(settings).where((r) => r.unless != null).toList();
    expect(asks.map((r) => r.unless), [
      'prayer:fajr',
      'prayer:dhuhr',
      'prayer:asr',
      'prayer:maghrib',
      'prayer:isha',
    ]);
    expect(asks.first.payload, 'followup:fajr:2026-12-25');
    final adhan = plan(
      const ReminderSettings(),
    ).firstWhere((r) => r.event == AlertEvent.adhan);
    expect(asks.first.at.difference(adhan.at).inMinutes, kAskAfterMinutes);
    expect(
      plan(settings, excused: (_) => true).where((r) => r.unless != null),
      isEmpty,
    );
  });

  test('morning adhkar repeat until Dhuhr, or keep to picked times', () {
    List<DateTime> morning(AdhkarNudge nudge) => [
      for (final r in plan(kQuiet.copyWith(morning: nudge)))
        if (r.unless == 'adhkar:morning') r.at,
    ];
    final hourly = morning(const AdhkarNudge());
    // A quarter of an hour after sunrise, then hourly until Dhuhr, in
    // whatever time zone the tests run.
    final times = prayerDayFor(const PrayerConfig(), day).times;
    final sun = times[PrayerKind.sunrise]!.toLocal();
    expect(
      hourly.first,
      DateTime(sun.year, sun.month, sun.day, sun.hour, sun.minute + 15),
    );
    expect(hourly.last.isBefore(times[PrayerKind.dhuhr]!.toLocal()), isTrue);
    expect(hourly[1].difference(hourly[0]).inMinutes, 60);
    expect(morning(const AdhkarNudge(times: [8 * 60, 9 * 60 + 30])), [
      DateTime(2026, 12, 25, 8),
      DateTime(2026, 12, 25, 9, 30),
    ]);
    expect(morning(const AdhkarNudge(start: 6 * 60, every: 0)), hasLength(1));
    expect(morning(kNoNudge), isEmpty);
  });

  testWidgets('a man is asked what kept him from the mosque', (tester) async {
    final asrTime = prayerDayFor(
      const PrayerConfig(),
      day,
    ).times[PrayerKind.asr]!;

    final services = (await tester.runAsync(
      () => openTestServices(
        clock: () => asrTime.add(const Duration(minutes: 10)),
      ),
    ))!;
    await tester.runAsync(() => services.user.setGender(Gender.man));
    await pumpScreen(
      tester,
      services,
      FollowUpScreen(prayer: PrayerKind.asr, day: day),
    );
    Future<void> settle() async {
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();
    await tester.tap(find.text('صليت في البيت'));
    await settle();
    expect(find.text('ما الذي منعك من المسجد؟'), findsOneWidget);
    await tester.tap(find.text(Obstacle.busy.label));
    await settle();
    expect(find.text(Obstacle.busy.advice), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('صحيح البخاري'), 200);

    final (answer, done) = (await tester.runAsync(
      () async => (
        await services.user.answer(day, 'asr'),
        await services.user.checkedItems(day),
      ),
    ))!;
    expect((answer.at, answer.obstacle), (PrayedAt.home, Obstacle.busy));
    expect(done, contains('prayer:asr'));
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('cannot complete a prayer before its start time', (tester) async {
    const config = PrayerConfig();

    final asrTime = prayerDayFor(config, day).times[PrayerKind.asr]!;

    var now = asrTime.subtract(const Duration(seconds: 1));

    final services = (await tester.runAsync(
      () => openTestServices(clock: () => now),
    ))!;

    addTearDown(() => tester.runAsync(services.user.close));

    await tester.runAsync(() => services.user.setGender(Gender.woman));

    await pumpScreen(
      tester,
      services,
      FollowUpScreen(prayer: PrayerKind.asr, day: day),
    );

    Future<void> settle() async {
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();

    // Before Asr time: hint is visible, button is disabled, and tapping does nothing.
    expect(find.text('متاح عند ${formatPrayerTime(asrTime)}'), findsOneWidget);
    final buttonBefore = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'صليت'),
    );
    expect(buttonBefore.onPressed, isNull);

    await tester.tap(find.text('صليت'));
    await settle();

    final before = (await tester.runAsync(
      () => services.user.checkedItems(day),
    ))!;

    expect(before, isNot(contains('prayer:asr')));

    // Asr has now started: timer unlocks the button.
    now = asrTime;
    await tester.pump(const Duration(seconds: 1));
    await settle();

    expect(find.text('متاح عند ${formatPrayerTime(asrTime)}'), findsNothing);
    await tester.tap(find.text('صليت'));
    await settle();

    final after = (await tester.runAsync(
      () => services.user.checkedItems(day),
    ))!;

    expect(after, contains('prayer:asr'));
    expect(find.text('تقبّل الله صلاتك'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });
}
