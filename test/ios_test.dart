import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/data/reminders/notification_service.dart';
import 'package:wanasmuslim/data/reminders/reminder_plan.dart';
import 'package:wanasmuslim/data/reminders/reminder_settings.dart';
import 'package:wanasmuslim/features/reminders/reminders_screen.dart';
import 'package:wanasmuslim/features/settings/settings_screen.dart';

import 'reminder_service_test.dart'
    show FakeAdhanBackend, FakeNotificationBackend;
import 'support.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('on iOS every reminder is a notification, 64 at most', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final services = await openTestServices();
    final backend = FakeNotificationBackend();
    final adhan = FakeAdhanBackend();
    final service = NotificationService(
      user: services.user,
      backend: backend,
      adhan: adhan,
      clock: () => DateTime(2026, 12, 25, 3),
    );
    await service.init();
    await service.reschedule();

    List<PlannedReminder> sent() => [
      for (final s in backend.scheduled) s.reminder,
    ];
    expect(adhan.alarms, isEmpty);
    expect(sent().length, lessThanOrEqualTo(kIosPendingLimit));
    final adhans = sent().where((r) => r.event == AlertEvent.adhan);
    // Follow-ups for two days leave room for adhans several days ahead.
    expect(adhans.length, greaterThan(20));
    expect(
      sent()
          .where((r) => r.unless != null)
          .every((r) => r.at.isBefore(DateTime(2026, 12, 27))),
      isTrue,
    );

    // A tick takes today's follow-up with it, and leaves tomorrow's.
    await services.user.setChecked('prayer:fajr', DateTime(2026, 12, 25), true);
    await service.reschedule();
    expect(
      sent().where((r) => r.unless == 'prayer:fajr').map((r) => r.at.day),
      [26],
    );
    service.dispose();
  });

  testWidgets('iOS hides what only Android can do', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(tester, services, const RemindersScreen());
    expect(find.text('طريقة التنبيه'), findsNothing);
    expect(find.text('صوت الأذان'), findsNothing);
    expect(find.text('الإقامة بعد الأذان'), findsOneWidget);
    expect(find.text('صوت الإقامة'), findsNothing);
    expect(find.text('تجربة الإقامة'), findsNothing);

    await pumpScreen(tester, services, const SettingsScreen());
    expect(find.text('تذكير الذكر العائم'), findsNothing);
    expect(find.text('ويدجت الشاشة الرئيسية'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });

  test('general iqama minutes reaches the iOS scheduled plan', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final services = await openTestServices();
    await services.user.setReminders(const ReminderSettings(iqamaMinutes: 15));
    final backend = FakeNotificationBackend();
    final adhan = FakeAdhanBackend();
    final service = NotificationService(
      user: services.user,
      backend: backend,
      adhan: adhan,
      clock: () => DateTime(2026, 12, 25, 3),
    );
    await service.init();
    await service.reschedule();

    final List<PlannedReminder> iqamas = [
      for (final s in backend.scheduled)
        if (s.reminder.event == AlertEvent.iqama) s.reminder,
    ];
    expect(adhan.alarms, isEmpty);
    expect(iqamas, isNotEmpty);
    expect(iqamas.first.body, contains('١٥'));
    service.dispose();
  });
}
