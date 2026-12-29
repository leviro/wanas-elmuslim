import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';
import 'package:wanasmuslim/data/reminders/adhan_backend.dart';
import 'package:wanasmuslim/data/reminders/notification_service.dart';
import 'package:wanasmuslim/data/reminders/reminder_plan.dart';
import 'package:wanasmuslim/data/reminders/reminder_settings.dart';

import 'support.dart';

class FakeNotificationBackend implements NotificationBackend {
  FakeNotificationBackend({
    this.notificationsEnabled = true,
    this.exactEnabled = true,
    this.initialLaunchPayload,
    this.throwOnInit = false,
  });

  bool notificationsEnabled;
  bool exactEnabled;
  String? initialLaunchPayload;
  bool throwOnInit;

  void Function(String? payload)? _onTap;
  final List<String> log = <String>[];
  final List<({PlannedReminder reminder, AndroidScheduleMode mode})> scheduled =
      <({PlannedReminder reminder, AndroidScheduleMode mode})>[];
  Completer<void>? cancelGate;

  void simulateTap(String? payload) => _onTap?.call(payload);

  @override
  Future<bool> initialize({
    required void Function(String? payload) onTap,
  }) async {
    log.add('init');
    if (throwOnInit) throw Exception('plugin unavailable');
    _onTap = onTap;
    return true;
  }

  @override
  Future<String?> launchPayload() async => initialLaunchPayload;

  @override
  Future<bool> areNotificationsEnabled() async => notificationsEnabled;

  @override
  Future<bool> canScheduleExactNotifications() async => exactEnabled;

  @override
  Future<bool> requestNotificationsPermission() async {
    log.add('requestNotifications');
    notificationsEnabled = true;
    return true;
  }

  @override
  Future<bool> requestExactAlarmsPermission() async {
    log.add('requestExactAlarms');
    exactEnabled = true;
    return true;
  }

  @override
  Future<void> cancelAllPending() async {
    log.add('cancelAllPending');
    scheduled.clear();
    if (cancelGate != null && !cancelGate!.isCompleted) {
      await cancelGate!.future;
    }
  }

  @override
  Future<void> schedule(
    PlannedReminder reminder, {
    required AndroidScheduleMode mode,
  }) async {
    log.add('schedule:${reminder.id}:${mode.name}');
    scheduled.add((reminder: reminder, mode: mode));
  }
}

void main() {
  test('init captures launch payload and exposes runtime taps', () async {
    final services = await openTestServices();
    final backend = FakeNotificationBackend(
      initialLaunchPayload: 'adhkar:morning_evening',
    );
    final List<String> seen = <String>[];
    final service = NotificationService(
      user: services.user,
      backend: backend,
      clock: () => DateTime(2026, 12, 25, 9, 30),
      onTap: seen.add,
    );

    expect(await service.init(), isTrue);
    expect(service.tappedPayload.value, 'adhkar:morning_evening');
    expect(seen, <String>['adhkar:morning_evening']);

    backend.simulateTap('prayer');
    expect(service.tappedPayload.value, 'prayer');
    expect(seen, <String>['adhkar:morning_evening', 'prayer']);
    service.dispose();
  });

  test('init failure returns false and never throws', () async {
    final services = await openTestServices();
    final backend = FakeNotificationBackend(throwOnInit: true);
    final service = NotificationService(user: services.user, backend: backend);

    expect(await service.init(), isFalse);
    expect(service.isInitialized, isFalse);
    await service.reschedule();
    expect(backend.scheduled, isEmpty);
    service.dispose();
  });

  test('reschedule uses exact when allowed and inexact otherwise', () async {
    final services = await openTestServices();
    await services.user.setReminders(
      const ReminderSettings(
        prayers: kNoAdhan,
        sleep: DailyReminder(minutes: 6 * 60, on: true),
        morning: kNoNudge,
        evening: kNoNudge,
        askAfterPrayer: false,
      ),
    );
    final backend = FakeNotificationBackend(exactEnabled: false);
    final service = NotificationService(
      user: services.user,
      backend: backend,
      clock: () => DateTime(2026, 12, 25, 9, 30),
    );
    await service.init();

    await service.reschedule();
    expect(backend.scheduled, isNotEmpty);
    expect(backend.scheduled.map((s) => s.mode).toSet(), {
      AndroidScheduleMode.inexactAllowWhileIdle,
    });

    backend.exactEnabled = true;
    backend.scheduled.clear();
    await service.reschedule();
    expect(backend.scheduled.map((s) => s.mode).toSet(), {
      AndroidScheduleMode.exactAllowWhileIdle,
    });
    service.dispose();
  });

  test(
    'choosing the system alarm sends the plan again as alarm clocks',
    () async {
      final services = await openTestServices();
      const settings = ReminderSettings(
        sleep: DailyReminder(minutes: 6 * 60, on: true),
        morning: kNoNudge,
        evening: kNoNudge,
        askAfterPrayer: false,
      );
      await services.user.setReminders(settings);
      final backend = FakeNotificationBackend();
      final service = NotificationService(
        user: services.user,
        backend: backend,
        clock: () => DateTime(2026, 12, 25, 9, 30),
      );
      await service.init();
      await service.reschedule();

      await services.user.setReminders(settings.copyWith(alarmClock: true));
      backend.scheduled.clear();
      await service.reschedule();

      expect(backend.scheduled.map((s) => s.mode).toSet(), {
        AndroidScheduleMode.alarmClock,
      });
      service.dispose();
    },
  );

  test('scheduled reminders are listed in the notification log', () async {
    final services = await openTestServices();
    await services.user.setReminders(
      const ReminderSettings(
        prayers: kNoAdhan,
        sleep: DailyReminder(minutes: 6 * 60, on: true),
        morning: kNoNudge,
        evening: kNoNudge,
        askAfterPrayer: false,
      ),
    );
    var now = DateTime(2026, 12, 25, 9, 30);
    final service = NotificationService(
      user: services.user,
      backend: FakeNotificationBackend(),
      clock: () => now,
    );
    await service.init();
    await service.reschedule();
    expect(await services.user.deliveredNotifications(now), isEmpty);
    expect(await services.user.upcomingNotifications(now), hasLength(1));

    // Turning everything off drops what was still to come, not the history.
    now = DateTime(2026, 12, 26, 9);
    await services.user.setReminders(kQuiet);
    await service.reschedule();
    expect(await services.user.deliveredNotifications(now), hasLength(1));
    expect(await services.user.upcomingNotifications(now), isEmpty);
    expect(await services.user.unreadNotifications(now), 1);
    await services.user.markNotificationsSeen(now);
    expect(await services.user.unreadNotifications(now), 0);
    service.dispose();
  });

  test('an unchanged plan is not sent to the phone again', () async {
    final services = await openTestServices();
    await services.user.setReminders(
      const ReminderSettings(
        prayers: kNoAdhan,
        sleep: DailyReminder(minutes: 6 * 60, on: true),
        morning: kNoNudge,
        evening: kNoNudge,
        askAfterPrayer: false,
      ),
    );
    final backend = FakeNotificationBackend();
    var now = DateTime(2026, 12, 25, 5, 0);
    final service = NotificationService(
      user: services.user,
      backend: backend,
      clock: () => now,
    );
    await service.init();
    Future<int> sends() async {
      backend.log.clear();
      await service.reschedule();
      return backend.log.where((e) => e == 'cancelAllPending').length;
    }

    expect(await sends(), 1);
    // Later the same day, after today's reminder has fired.
    now = DateTime(2026, 12, 25, 7, 0);
    expect(await sends(), 0);
    // A new day adds a day to the far end.
    now = DateTime(2026, 12, 26, 5, 0);
    expect(await sends(), 1);
    await services.user.setReminders(
      const ReminderSettings(
        prayers: kNoAdhan,
        sleep: DailyReminder(minutes: 7 * 60, on: true),
        morning: kNoNudge,
        evening: kNoNudge,
        askAfterPrayer: false,
      ),
    );
    expect(await sends(), 1);
    service.dispose();
  });

  test('overlapping reschedule calls serialize without interleaving', () async {
    final services = await openTestServices();
    await services.user.setReminders(
      const ReminderSettings(
        prayers: kNoAdhan,
        sleep: DailyReminder(minutes: 6 * 60, on: true),
        morning: kNoNudge,
        evening: kNoNudge,
        askAfterPrayer: false,
      ),
    );
    final backend = FakeNotificationBackend();
    final service = NotificationService(
      user: services.user,
      backend: backend,
      clock: () => DateTime(2026, 12, 25, 9, 30),
    );
    await service.init();

    backend.cancelGate = Completer<void>();
    final Future<void> first = service.reschedule();

    // While the first reschedule is suspended at cancelAllPending, turn off
    // reminders and trigger a second reschedule.
    await services.user.setReminders(kQuiet);
    final Future<void> second = service.reschedule();

    backend.cancelGate!.complete();
    await Future.wait(<Future<void>>[first, second]);

    // The coalesced follow-up run saw the empty settings and left 0 scheduled.
    expect(backend.scheduled, isEmpty);
    // Second cancelAllPending happened strictly after the first run's schedules.
    final int firstCancel = backend.log.indexOf('cancelAllPending');
    final int lastCancel = backend.log.lastIndexOf('cancelAllPending');
    expect(lastCancel, greaterThan(firstCancel));
    expect(
      backend.log
          .sublist(lastCancel + 1)
          .where((e) => e.startsWith('schedule:')),
      isEmpty,
    );
    service.dispose();
  });

  test(
    'prayer alerts go to the adhan player, the rest to notifications',
    () async {
      final services = await openTestServices();
      await services.user.setReminders(
        ReminderSettings(
          prayers: {
            ...kNoAdhan,
            PrayerKind.asr:
                const PrayerAlert(
                  beforeMinutes: 60,
                  iqamaMinutes: 15,
                ).withStyle(
                  AlertEvent.iqama,
                  const AlertStyle(popup: true, sound: '/sounds/mine.mp3'),
                ),
          },
          sleep: const DailyReminder(minutes: 6 * 60, on: true),
          morning: kNoNudge,
          evening: kNoNudge,
          askAfterPrayer: false,
          adhanVolume: 70,
        ),
      );
      final backend = FakeNotificationBackend();
      final adhan = FakeAdhanBackend();
      final service = NotificationService(
        user: services.user,
        backend: backend,
        adhan: adhan,
        clock: () => DateTime(2026, 12, 25, 5),
      );
      await service.init();
      await service.reschedule();

      expect(
        backend.scheduled.where((s) => s.reminder.prayer != null),
        isEmpty,
      );
      expect(backend.scheduled, isNotEmpty);
      final first = adhan.alarms.take(3).toList();
      expect(first.map((a) => a.event), ['before', 'adhan', 'iqama']);
      expect(first[1].at.difference(first[0].at), const Duration(minutes: 60));
      // The adhan rings on a silent phone in its window; the other two do not.
      expect((first[1].popup, first[1].ringInSilent), (true, true));
      expect((first[0].popup, first[0].ringInSilent), (false, false));
      expect((first[1].ringInDnd, first[0].ringInDnd), (true, false));
      expect((first[2].popup, first[2].sound), (true, '/sounds/mine.mp3'));
      // The notice before the adhan is left at the phone's own volume.
      expect(first.map((a) => a.volume), [null, 70, 70]);
      service.dispose();
    },
  );

  test('the volume keys stop the adhan only when asked to', () {
    AdhanAlarm alarm(ReminderSettings settings) => adhanAlarm(
      settings,
      PrayerKind.fajr,
      event: AlertEvent.adhan,
      at: DateTime(2026, 12, 25, 5),
      title: 't',
      body: 'b',
    );
    expect(alarm(const ReminderSettings()).stopOnVolume, isFalse);
    const on = ReminderSettings(stopOnVolume: true);
    expect(alarm(on).toJson()['stopOnVolume'], isTrue);
    expect(ReminderSettings.decode(on.encode()).stopOnVolume, isTrue);
  });

  test('the adhan volume is full by default and can follow the phone', () {
    expect(const ReminderSettings().adhanVolume, 100);
    // Saved before the setting existed.
    expect(ReminderSettings.decode('{}').adhanVolume, 100);
    const follow = ReminderSettings(adhanVolume: null);
    expect(ReminderSettings.decode(follow.encode()).adhanVolume, isNull);
  });

  test('requestPermissions asks notifications then exact alarms', () async {
    final services = await openTestServices();
    final backend = FakeNotificationBackend(
      notificationsEnabled: false,
      exactEnabled: false,
    );
    final service = NotificationService(user: services.user, backend: backend);
    await service.init();

    final bool granted = await service.requestPermissions();
    expect(granted, isTrue);
    expect(backend.log.where((e) => e.startsWith('request')).toList(), <String>[
      'requestNotifications',
      'requestExactAlarms',
    ]);
    service.dispose();
  });
}

class FakeAdhanBackend implements AdhanBackend {
  @override
  Future<bool> phoneSilent() async => false;

  List<AdhanAlarm> alarms = const [];

  bool reciter = false;

  @override
  Future<bool> hasDhikrVoice() async => false;

  @override
  Future<bool> hasReciter() async => reciter;

  @override
  Future<void> schedule(List<AdhanAlarm> next) async => alarms = next;

  @override
  Future<void> test(AdhanAlarm alarm) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<({String uri, String name})?> pickSound() async => null;

  @override
  Future<Set<AdhanPermission>> missing() async => const {};

  @override
  Future<void> request(AdhanPermission permission) async {}
}
