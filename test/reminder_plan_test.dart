import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/data/prayer/prayer_calculator.dart';
import 'package:wanasmuslim/data/prayer/prayer_config.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';
import 'package:wanasmuslim/data/reminders/reminder_plan.dart';
import 'package:wanasmuslim/data/reminders/reminder_settings.dart';

import 'support.dart';

void main() {
  const PrayerConfig cairo = PrayerConfig();

  test('an alert saved before Do Not Disturb keeps how it sounded', () {
    AlertStyle saved(Map<String, Object> json) =>
        AlertStyle.fromJson(json, AlertStyle.adhanDefault);
    expect(saved({'silent': false}).ringInDnd, isFalse);
    expect(saved({'silent': true}).ringInDnd, isTrue);
    expect(saved({'silent': false, 'dnd': true}).ringInDnd, isTrue);
  });

  test('all-off settings schedules nothing and emits no renewal notice', () {
    final List<PlannedReminder> plan = planReminders(
      settings: kQuiet,
      prayer: cairo,
      wirdTitles: const <int, String>{},
      now: DateTime(2026, 12, 25, 9, 30),
    );
    expect(plan, isEmpty);
  });

  test('past times are excluded and prayer alerts have expected details', () {
    final DateTime day = DateTime(2026, 12, 25);
    final PrayerDay times = prayerDayFor(cairo, day);
    final DateTime dhuhr = times.times[PrayerKind.dhuhr]!.toLocal();
    final DateTime asr = times.times[PrayerKind.asr]!.toLocal();
    // Place `now` right after Dhuhr so today's Fajr and Dhuhr are in the past,
    // while today's Asr is still in the future.
    final DateTime now = dhuhr.add(const Duration(minutes: 1));

    const ReminderSettings settings = ReminderSettings(
      prayers: <PrayerKind, PrayerAlert>{
        PrayerKind.fajr: PrayerAlert(adhan: true),
        PrayerKind.dhuhr: PrayerAlert(adhan: true),
        PrayerKind.asr: PrayerAlert(
          adhan: true,
          beforeMinutes: 10,
          iqamaMinutes: 15,
        ),
      },
      afterPrayerOn: true,
      afterPrayerMinutes: 20,
    );

    final List<PlannedReminder> plan = planReminders(
      settings: settings,
      prayer: cairo,
      wirdTitles: const <int, String>{},
      now: now,
      days: 2,
    );

    expect(plan, isNotEmpty);
    for (final PlannedReminder item in plan) {
      expect(item.at.isAfter(now), isTrue);
      expect(item.at.isUtc, isFalse);
    }
    for (int i = 1; i < plan.length; i++) {
      expect(plan[i].at.isBefore(plan[i - 1].at), isFalse);
    }

    // Today's Asr alerts exist with expected times, titles, bodies, payloads.
    final PlannedReminder beforeAsr = plan.firstWhere(
      (r) => r.at == asr.subtract(const Duration(minutes: 10)),
    );
    expect(beforeAsr.title, 'اقتربت صلاة العصر');
    expect(beforeAsr.body, contains('١٠'));
    expect(beforeAsr.channel, ReminderChannel.prayer);
    expect(beforeAsr.payload, 'prayer');

    final PlannedReminder adhanAsr = plan.firstWhere((r) => r.at == asr);
    expect(adhanAsr.title, 'حان الآن أذان العصر');
    expect(adhanAsr.body, contains('القاهرة'));
    expect(adhanAsr.channel, ReminderChannel.adhan);
    expect(adhanAsr.payload, 'prayer');

    final PlannedReminder iqamaAsr = plan.firstWhere(
      (r) => r.at == asr.add(const Duration(minutes: 15)),
    );
    expect(iqamaAsr.title, 'إقامة صلاة العصر');
    expect(iqamaAsr.body, contains('١٥'));
    expect(iqamaAsr.channel, ReminderChannel.prayer);
    expect(iqamaAsr.payload, 'prayer');

    final PlannedReminder afterAsr = plan.firstWhere(
      (r) => r.at == asr.add(const Duration(minutes: 20)),
    );
    expect(afterAsr.channel, ReminderChannel.adhkar);
    expect(afterAsr.payload, 'adhkar:after_prayer');
  });

  test(
    'morning, evening, and sleep adhkar use local calendar times and payloads',
    () {
      final DateTime now = DateTime(2026, 12, 25, 10, 0);
      const ReminderSettings settings = ReminderSettings(
        prayers: kNoAdhan,
        askAfterPrayer: false,
        morning: AdhkarNudge(start: 6 * 60 + 30, every: 0),
        evening: AdhkarNudge(start: 17 * 60 + 15, every: 0),
        sleep: DailyReminder(minutes: 22 * 60 + 45, on: true),
      );

      final List<PlannedReminder> plan = planReminders(
        settings: settings,
        prayer: cairo,
        wirdTitles: const <int, String>{},
        now: now,
        days: 2,
      );

      final List<PlannedReminder> content = plan.sublist(0, plan.length - 1);
      // Day 0 morning (06:30) is before 10:00 -> excluded.
      // Included: Day 0 evening, Day 0 sleep, Day 1 morning, Day 1 evening, Day 1 sleep.
      expect(content.length, 5);
      expect(content[0].at, DateTime(2026, 12, 25, 17, 15));
      expect(content[0].payload, 'adhkar:evening');
      expect(content[1].at, DateTime(2026, 12, 25, 22, 45));
      expect(content[1].payload, 'adhkar:before_sleep');
      expect(content[2].at, DateTime(2026, 12, 26, 6, 30));
      expect(content[2].payload, 'adhkar:morning');
    },
  );

  test(
    'custom reminders honour weekdays, wird titles, and skip deleted wirds',
    () {
      // 2026-12-25 is a Friday (weekday 5).
      final DateTime now = DateTime(2026, 12, 25, 0, 1);
      const ReminderSettings settings = ReminderSettings(
        prayers: kNoAdhan,
        morning: kNoNudge,
        evening: kNoNudge,
        askAfterPrayer: false,
        custom: <CustomReminder>[
          CustomReminder(
            id: 1,
            title: 'سورة الكهف',
            minutes: 10 * 60,
            weekdays: <int>{DateTime.friday},
          ),
          CustomReminder(
            id: 2,
            title: 'موعد الورد',
            minutes: 11 * 60,
            weekdays: <int>{DateTime.saturday},
            wirdId: 7,
          ),
          CustomReminder(
            id: 3,
            title: 'ورد محذوف',
            minutes: 12 * 60,
            weekdays: <int>{DateTime.friday, DateTime.saturday},
            wirdId: 99,
          ),
          CustomReminder(
            id: 4,
            title: 'متوقف',
            minutes: 13 * 60,
            weekdays: <int>{DateTime.friday},
            on: false,
          ),
        ],
      );

      final List<PlannedReminder> plan = planReminders(
        settings: settings,
        prayer: cairo,
        wirdTitles: const <int, String>{7: 'قراءة جزء'},
        now: now,
        days: 7,
      );

      final List<PlannedReminder> content = plan.sublist(0, plan.length - 1);
      expect(content.length, 2);

      final PlannedReminder kahf = content[0];
      expect(kahf.at, DateTime(2026, 12, 25, 10, 0));
      expect(kahf.at.weekday, DateTime.friday);
      expect(kahf.payload, 'custom:1');
      expect(kahf.channel, ReminderChannel.custom);

      final PlannedReminder wirdReminder = content[1];
      expect(wirdReminder.at, DateTime(2026, 12, 26, 11, 0));
      expect(wirdReminder.at.weekday, DateTime.saturday);
      expect(wirdReminder.payload, 'wird:7');
      expect(wirdReminder.body, contains('قراءة جزء'));
    },
  );

  test('ids are unique, positive 32-bit ints, and deterministic', () {
    final DateTime now = DateTime(2026, 12, 25, 0, 1);
    final ReminderSettings settings = ReminderSettings(
      prayers: <PrayerKind, PrayerAlert>{
        for (final PrayerKind k in kAdhanPrayers)
          k: const PrayerAlert(
            adhan: true,
            beforeMinutes: 10,
            iqamaMinutes: 15,
          ),
      },
      morning: const AdhkarNudge(start: 6 * 60, every: 0),
      evening: const AdhkarNudge(start: 17 * 60, every: 0),
      sleep: const DailyReminder(minutes: 22 * 60, on: true),
      afterPrayerOn: true,
      custom: const <CustomReminder>[
        CustomReminder(id: 1, title: 'أول', minutes: 9 * 60),
        CustomReminder(id: 2, title: 'ثاني', minutes: 14 * 60),
      ],
    );

    final List<PlannedReminder> first = planReminders(
      settings: settings,
      prayer: cairo,
      wirdTitles: const <int, String>{},
      now: now,
      days: 14,
    );
    final List<PlannedReminder> second = planReminders(
      settings: settings,
      prayer: cairo,
      wirdTitles: const <int, String>{},
      now: now,
      days: 14,
    );

    expect(first.length, second.length);
    final Set<int> ids = <int>{};
    for (int i = 0; i < first.length; i++) {
      expect(first[i].id, second[i].id);
      expect(first[i].id, greaterThan(0));
      expect(first[i].id, lessThanOrEqualTo(0x7FFFFFFF));
      expect(
        ids.add(first[i].id),
        isTrue,
        reason: 'duplicate id ${first[i].id}',
      );
    }
  });

  test('cap keeps earliest 449 plus renewal notice within 450', () {
    final DateTime now = DateTime(2026, 12, 25, 0, 1);
    // 40 custom reminders per day × 14 days = 560 > 450.
    final ReminderSettings settings = ReminderSettings(
      prayers: kNoAdhan,
      askAfterPrayer: false,
      custom: <CustomReminder>[
        for (int i = 1; i <= 40; i++)
          CustomReminder(id: i, title: 'تذكير $i', minutes: 60 + i * 10),
      ],
    );

    final List<PlannedReminder> plan = planReminders(
      settings: settings,
      prayer: cairo,
      wirdTitles: const <int, String>{},
      now: now,
      days: 14,
    );

    expect(plan.length, kMaxPlannedReminders);
    expect(plan.length, 450);
    // Earliest items are kept: first item is day 0 at 01:10.
    expect(plan.first.at, DateTime(2026, 12, 25, 1, 10));
    // Sorted chronologically.
    for (int i = 1; i < plan.length; i++) {
      expect(plan[i].at.isBefore(plan[i - 1].at), isFalse);
    }
    // Last item is the renewal notice at 12:00.
    expect(plan.last.title, 'افتح ونس المسلم لتستمر التنبيهات');
    expect(plan.last.at.hour, 12);
    expect(plan.last.at.minute, 0);
    expect(plan.map((r) => r.id).toSet().length, 450);
  });

  test(
    'renewal notice is placed at 12:00 on the last day when last item is before noon',
    () {
      final DateTime now = DateTime(2026, 12, 25, 0, 1);
      const ReminderSettings settings = ReminderSettings(
        prayers: kNoAdhan,
        askAfterPrayer: false,
        sleep: DailyReminder(minutes: 6 * 60, on: true),
        morning: kNoNudge,
        evening: kNoNudge,
      );

      final List<PlannedReminder> plan = planReminders(
        settings: settings,
        prayer: cairo,
        wirdTitles: const <int, String>{},
        now: now,
        days: 3,
      );

      // 3 morning reminders (Dec 25, 26, 27 at 06:00) + renewal on Dec 27 at 12:00.
      expect(plan.length, 4);
      expect(plan.last.title, 'افتح ونس المسلم لتستمر التنبيهات');
      expect(plan.last.at, DateTime(2026, 12, 27, 12, 0));
    },
  );
}
