import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/data/reminders/notification_service.dart';
import 'package:wanasmuslim/data/reminders/reminder_plan.dart';
import 'package:wanasmuslim/data/user_store.dart';
import 'package:wanasmuslim/features/notifications/notifications_screen.dart';
import 'package:wanasmuslim/features/prayer/prayer_format.dart';
import 'package:wanasmuslim/features/prayer/prayer_screen.dart';
import 'package:wanasmuslim/features/reminders/reminders_screen.dart';

import 'support.dart';

/// The clock `openTestServices` installs unless a test overrides it.
final DateTime _now = DateTime(2026, 12, 25, 9, 30);

LoggedNotification _entry(
  DateTime at, {
  String title = 'تنبيه تجريبي',
  String body = 'نص تنبيه تجريبي',
  String payload = 'prayer',
}) => LoggedNotification(at: at, title: title, body: body, payload: payload);

/// Writes [plan] to the log and optionally moves the read marker first, as a
/// visit before this one would have.
Future<void> _seed(
  TestServices services,
  List<LoggedNotification> plan,
  DateTime ref, {
  DateTime? seenAt,
}) async {
  await services.user.logPlan(plan, ref);
  if (seenAt != null) await services.user.markNotificationsSeen(seenAt);
}

class _FakeBackend implements NotificationBackend {
  _FakeBackend({this.enabled = false});

  bool enabled;
  int requestCalls = 0;

  @override
  Future<bool> initialize({
    required void Function(String? payload) onTap,
  }) async => true;

  @override
  Future<String?> launchPayload() async => null;

  @override
  Future<bool> areNotificationsEnabled() async => enabled;

  @override
  Future<bool> canScheduleExactNotifications() async => true;

  @override
  Future<bool> requestNotificationsPermission() async {
    requestCalls++;
    enabled = true;
    return true;
  }

  @override
  Future<bool> requestExactAlarmsPermission() async => true;

  @override
  Future<void> cancelAllPending() async {}

  @override
  Future<void> schedule(
    PlannedReminder reminder, {
    required AndroidScheduleMode mode,
  }) async {}
}

void main() {
  testWidgets(
    'unread dots follow the previous read marker while the visit marks seen',
    (tester) async {
      final services = (await tester.runAsync(openTestServices))!;
      await tester.runAsync(
        () => _seed(
          services,
          <LoggedNotification>[
            _entry(DateTime(2026, 12, 24, 20), title: 'تنبيه الأمس'),
            _entry(DateTime(2026, 12, 25, 8), title: 'تنبيه مقروء'),
            _entry(DateTime(2026, 12, 25, 9), title: 'تنبيه جديد'),
          ],
          DateTime(2026, 12, 24, 19),
          seenAt: DateTime(2026, 12, 25, 8, 30),
        ),
      );

      await pumpScreen(tester, services, const NotificationsScreen());

      // Only the entry after ٨:٣٠ is new, and it stays new for this visit.
      expect(find.byType(UnreadDot), findsOneWidget);
      expect(find.text('تنبيه جديد'), findsOneWidget);
      expect(services.user.notificationsSeenAt, _now);
    },
  );

  testWidgets(
    'opening the centre marks everything seen but still shows the dots',
    (tester) async {
      final services = (await tester.runAsync(openTestServices))!;
      await tester.runAsync(
        () => _seed(services, <LoggedNotification>[
          _entry(DateTime(2026, 12, 25, 8), title: 'تنبيه أول'),
          _entry(DateTime(2026, 12, 25, 9), title: 'تنبيه ثان'),
        ], DateTime(2026, 12, 25, 7)),
      );

      await pumpScreen(tester, services, const NotificationsScreen());

      expect(find.byType(UnreadDot), findsNWidgets(2));
      expect(services.user.notificationsSeenAt, _now);
    },
  );

  testWidgets(
    'delivered entries are grouped under today, yesterday and the date',
    (tester) async {
      final services = (await tester.runAsync(openTestServices))!;
      await tester.runAsync(
        () => _seed(services, <LoggedNotification>[
          _entry(DateTime(2026, 12, 25, 9), title: 'تنبيه ١'),
          _entry(DateTime(2026, 12, 25, 8), title: 'تنبيه ٢'),
          _entry(DateTime(2026, 12, 24, 20), title: 'تنبيه ٣'),
          _entry(DateTime(2026, 12, 22, 10), title: 'تنبيه ٤'),
        ], DateTime(2026, 12, 22, 9)),
      );

      await pumpScreen(tester, services, const NotificationsScreen());

      expect(find.text('السابقة'), findsOneWidget);
      expect(find.text('اليوم'), findsOneWidget);
      expect(find.text('أمس'), findsOneWidget);
      expect(
        find.text(formatArabicDate(DateTime(2026, 12, 22))),
        findsOneWidget,
      );
      expect(find.text('تنبيه ١'), findsOneWidget);
      expect(find.text('تنبيه ٢'), findsOneWidget);
      expect(find.text('تنبيه ٣'), findsOneWidget);
      expect(find.text('تنبيه ٤'), findsOneWidget);
    },
  );

  testWidgets('the upcoming section previews three entries and expands', (
    tester,
  ) async {
    final services = (await tester.runAsync(openTestServices))!;
    await tester.runAsync(
      () => _seed(services, <LoggedNotification>[
        _entry(DateTime(2026, 12, 25, 10), title: 'قادم ١'),
        _entry(DateTime(2026, 12, 25, 11), title: 'قادم ٢'),
        _entry(DateTime(2026, 12, 25, 12), title: 'قادم ٣'),
        _entry(DateTime(2026, 12, 25, 13), title: 'قادم ٤'),
      ], DateTime(2026, 12, 25, 9)),
    );

    await pumpScreen(tester, services, const NotificationsScreen());

    expect(find.text('القادمة'), findsOneWidget);
    expect(find.text('عرض الكل'), findsOneWidget);
    expect(find.text('قادم ١'), findsOneWidget);
    expect(find.text('قادم ٣'), findsOneWidget);
    expect(find.text('قادم ٤'), findsNothing);

    await tester.tap(find.text('عرض الكل'));
    await tester.pumpAndSettle();

    expect(find.text('قادم ٤'), findsOneWidget);
    expect(find.text('عرض أقل'), findsOneWidget);
  });

  testWidgets('tapping an entry opens what it is about', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;
    await tester.runAsync(
      () => _seed(services, <LoggedNotification>[
        _entry(DateTime(2026, 12, 25, 9)),
      ], DateTime(2026, 12, 25, 8)),
    );

    await pumpScreen(tester, services, const NotificationsScreen());
    await tester.tap(find.text('تنبيه تجريبي'));
    // The prayer screen ticks every second, so it never settles.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(PrayerScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an empty centre offers the settings screen', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;

    await pumpScreen(tester, services, const NotificationsScreen());

    expect(find.text('لا توجد إشعارات بعد.'), findsOneWidget);
    expect(find.text('القادمة'), findsNothing);
    expect(find.text('السابقة'), findsNothing);

    await tester.tap(find.text('فتح إعدادات التنبيهات'));
    await tester.pumpAndSettle();

    expect(find.byType(RemindersScreen), findsOneWidget);
  });

  testWidgets('a missing permission shows a banner that asks for it', (
    tester,
  ) async {
    final _FakeBackend backend = _FakeBackend(enabled: false);
    final base = (await tester.runAsync(openTestServices))!;
    final NotificationService notifications = NotificationService(
      user: base.user,
      backend: backend,
    );
    await tester.runAsync(notifications.init);
    final services = (await tester.runAsync(
      () => openTestServices(notifications: notifications),
    ))!;

    await pumpScreen(tester, services, const NotificationsScreen());

    expect(find.byIcon(Icons.notifications_off_outlined), findsOneWidget);
    expect(find.text('تفعيل'), findsOneWidget);

    await tester.tap(find.text('تفعيل'));
    await tester.pumpAndSettle();

    expect(backend.requestCalls, 1);
    expect(find.byIcon(Icons.notifications_off_outlined), findsNothing);
    notifications.dispose();
  });

  testWidgets('no overflow at 320 dp and 1.5x text', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;
    await tester.runAsync(
      () => _seed(services, <LoggedNotification>[
        _entry(
          DateTime(2026, 12, 25, 9),
          title: 'عنوان تنبيه طويل جداً لاختبار الاقتطاع في الشاشة الضيقة',
          body: 'نص تجريبي طويل جداً لاختبار عدم فيض الصف عند تكبير الخط.',
        ),
        _entry(DateTime(2026, 12, 25, 8), payload: 'adhkar:before_sleep'),
        _entry(DateTime(2026, 12, 25, 10), payload: 'wird:1'),
        _entry(DateTime(2026, 12, 25, 11), payload: 'custom:1'),
      ], DateTime(2026, 12, 25, 7)),
    );

    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpScreen(
      tester,
      services,
      const MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(1.5)),
        child: NotificationsScreen(),
      ),
    );

    expect(tester.takeException(), isNull);
    for (int i = 0; i < 6; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}
