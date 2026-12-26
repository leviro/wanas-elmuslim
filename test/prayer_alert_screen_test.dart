import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/data/app_settings.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';
import 'package:wanasmuslim/data/reminders/adhan_backend.dart';
import 'package:wanasmuslim/data/reminders/notification_service.dart';
import 'package:wanasmuslim/data/reminders/reminder_plan.dart';
import 'package:wanasmuslim/data/reminders/reminder_settings.dart';
import 'package:wanasmuslim/features/prayer/prayer_alert_screen.dart';
import 'package:wanasmuslim/features/prayer/prayer_screen.dart';
import 'package:wanasmuslim/features/reminders/reminders_screen.dart';

import 'support.dart';

class _FakeNotificationBackend implements NotificationBackend {
  _FakeNotificationBackend({this.enabled = true});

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

class _FakeAdhanBackend implements AdhanBackend {
  Set<AdhanPermission> missingPermissions = <AdhanPermission>{};
  final List<AdhanAlarm> tested = <AdhanAlarm>[];
  final List<AdhanPermission> requested = <AdhanPermission>[];
  int stopCalls = 0;
  int pickCalls = 0;

  bool reciter = false;

  @override
  Future<bool> hasDhikrVoice() async => false;

  @override
  Future<bool> hasReciter() async => reciter;

  @override
  Future<void> schedule(List<AdhanAlarm> alarms) async {}

  @override
  Future<void> test(AdhanAlarm alarm) async => tested.add(alarm);

  @override
  Future<void> stop() async => stopCalls++;

  @override
  Future<({String uri, String name})?> pickSound() async {
    pickCalls++;
    return (uri: '/sounds/device-adhan.mp3', name: 'تسجيل الهاتف');
  }

  @override
  Future<Set<AdhanPermission>> missing() async => <AdhanPermission>{
    ...missingPermissions,
  };

  @override
  Future<void> request(AdhanPermission permission) async {
    requested.add(permission);
    missingPermissions.remove(permission);
  }
}

Future<TestServices> _openWithFakes(
  WidgetTester tester,
  _FakeAdhanBackend adhan, {
  bool notificationsEnabled = true,
  _FakeNotificationBackend? notificationBackend,
}) async {
  final base = (await tester.runAsync(openTestServices))!;
  final backend =
      notificationBackend ??
      _FakeNotificationBackend(enabled: notificationsEnabled);
  final notifications = NotificationService(
    user: base.user,
    backend: backend,
    adhan: adhan,
  );
  await tester.runAsync(notifications.init);
  final services = (await tester.runAsync(
    () => openTestServices(notifications: notifications),
  ))!;
  addTearDown(notifications.dispose);
  return services;
}

Finder _sectionCard(String title) => find
    .ancestor(of: find.text(title).first, matching: find.byType(Card))
    .first;

Finder _sectionSwitch(String title) => find
    .descendant(of: _sectionCard(title), matching: find.byType(Switch))
    .first;

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    250,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('offset buttons change the stored prayer config', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(
      tester,
      services,
      const PrayerAlertScreen(kind: PrayerKind.fajr),
    );

    expect(find.text('إعدادات صلاة الفجر'), findsOneWidget);
    expect(find.text('تعديل الوقت'), findsOneWidget);
    expect(find.text('بدون تعديل'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pumpAndSettle();
    expect(find.text('+١ د'), findsOneWidget);
    expect(services.user.prayerConfig.offsets[PrayerKind.fajr], 1);

    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pumpAndSettle();
    expect(find.text('+٢ د'), findsOneWidget);
    expect(services.user.prayerConfig.offsets[PrayerKind.fajr], 2);

    await tester.tap(find.byIcon(Icons.remove).first);
    await tester.pumpAndSettle();
    expect(services.user.prayerConfig.offsets[PrayerKind.fajr], 1);

    await tester.tap(find.text('إعادة تعيين'));
    await tester.pumpAndSettle();
    expect(find.text('بدون تعديل'), findsOneWidget);
    expect(services.user.prayerConfig.offsets[PrayerKind.fajr], isNull);
    expect(
      services.user.prayerConfig.offsets.containsKey(PrayerKind.fajr),
      isFalse,
    );
  });

  testWidgets('section switches and minute choices persist', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(
      tester,
      services,
      const PrayerAlertScreen(kind: PrayerKind.dhuhr),
    );

    expect(find.text('قبل الأذان'), findsOneWidget);
    expect(find.text('الأذان'), findsOneWidget);
    expect(find.text('الإقامة'), findsOneWidget);
    // Before and iqama start off and collapsed.
    expect(
      find.descendant(
        of: _sectionCard('قبل الأذان'),
        matching: find.byType(ChoiceChip),
      ),
      findsNothing,
    );

    await _scrollTo(tester, find.text('قبل الأذان'));
    await tester.tap(_sectionSwitch('قبل الأذان'));
    await tester.pumpAndSettle();
    expect(services.user.reminders.alert(PrayerKind.dhuhr).beforeMinutes, 10);

    expect(
      find.descendant(
        of: _sectionCard('قبل الأذان'),
        matching: find.text('٢٠ د'),
      ),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(
        of: _sectionCard('قبل الأذان'),
        matching: find.text('٢٠ د'),
      ),
    );
    await tester.pumpAndSettle();
    expect(services.user.reminders.alert(PrayerKind.dhuhr).beforeMinutes, 20);

    // Stepper moves by one minute.
    await tester.tap(
      find.descendant(
        of: _sectionCard('قبل الأذان'),
        matching: find.byIcon(Icons.add),
      ),
    );
    await tester.pumpAndSettle();
    expect(services.user.reminders.alert(PrayerKind.dhuhr).beforeMinutes, 21);

    await _scrollTo(tester, find.text('الإقامة'));
    await tester.tap(_sectionSwitch('الإقامة'));
    await tester.pumpAndSettle();
    expect(services.user.reminders.alert(PrayerKind.dhuhr).iqamaMinutes, 15);

    await tester.tap(_sectionSwitch('الأذان'));
    await tester.pumpAndSettle();
    expect(services.user.reminders.alert(PrayerKind.dhuhr).adhan, isFalse);
  });

  testWidgets('popup, silent ring and sound choices persist', (tester) async {
    final adhan = _FakeAdhanBackend();
    final services = await _openWithFakes(tester, adhan);
    await pumpScreen(
      tester,
      services,
      const PrayerAlertScreen(kind: PrayerKind.fajr),
    );

    await _scrollTo(tester, find.text('شاشة منبثقة').first);
    // Adhan style defaults to a popup that rings in silent mode.
    expect(
      services.user.reminders
          .alert(PrayerKind.fajr)
          .style(AlertEvent.adhan)
          .popup,
      isTrue,
    );

    await tester.tap(
      find.descendant(of: _sectionCard('الأذان'), matching: find.text('إشعار')),
    );
    await tester.pumpAndSettle();
    expect(
      services.user.reminders
          .alert(PrayerKind.fajr)
          .style(AlertEvent.adhan)
          .popup,
      isFalse,
    );

    final Finder ringSwitch = find
        .descendant(of: _sectionCard('الأذان'), matching: find.byType(Switch))
        .at(1);
    await tester.tap(ringSwitch);
    await tester.pumpAndSettle();
    expect(
      services.user.reminders
          .alert(PrayerKind.fajr)
          .style(AlertEvent.adhan)
          .ringInSilent,
      isFalse,
    );

    expect(
      find.text('يمكنك إضافة تسجيل لأذان الفجر من هاتفك.'),
      findsOneWidget,
    );
    expect(find.text('الأذان المرفق'), findsOneWidget);

    await tester.tap(find.text('الأذان المرفق'));
    await tester.pumpAndSettle();
    expect(find.text('اختر ملفاً من الهاتف'), findsOneWidget);
    await tester.tap(find.text('اختر ملفاً من الهاتف'));
    await tester.pumpAndSettle();

    expect(adhan.pickCalls, 1);
    final AlertStyle style = services.user.reminders
        .alert(PrayerKind.fajr)
        .style(AlertEvent.adhan);
    expect(style.sound, '/sounds/device-adhan.mp3');
    expect(style.soundName, 'تسجيل الهاتف');
    expect(find.text('تسجيل الهاتف'), findsOneWidget);
  });

  testWidgets('an official build names the reciter and drops the Fajr hint', (
    tester,
  ) async {
    final adhan = _FakeAdhanBackend()..reciter = true;
    final services = await _openWithFakes(tester, adhan);
    await pumpScreen(
      tester,
      services,
      const PrayerAlertScreen(kind: PrayerKind.fajr),
    );
    await _scrollTo(tester, find.text('أذان الشيخ حسام حسنين'));
    expect(find.text('يمكنك إضافة تسجيل لأذان الفجر من هاتفك.'), findsNothing);

    // The other bundled adhan and a file from the phone are choices too.
    await tester.tap(find.text('أذان الشيخ حسام حسنين'));
    await tester.pumpAndSettle();
    expect(find.text('اختر ملفاً من الهاتف'), findsOneWidget);
    await tester.tap(find.text('أذان آخر'));
    await tester.pumpAndSettle();
    expect(
      services.user.reminders
          .alert(PrayerKind.fajr)
          .style(AlertEvent.adhan)
          .sound,
      'raw:adhan',
    );
  });

  testWidgets('test and stop use the fake adhan backend', (tester) async {
    final adhan = _FakeAdhanBackend();
    final services = await _openWithFakes(tester, adhan);
    await pumpScreen(
      tester,
      services,
      const PrayerAlertScreen(kind: PrayerKind.maghrib),
    );

    expect(find.text('يمكنك إضافة تسجيل لأذان الفجر من هاتفك.'), findsNothing);
    await _scrollTo(tester, find.text('تجربة').first);

    await tester.tap(find.text('تجربة').first);
    await tester.pumpAndSettle();
    expect(adhan.tested, hasLength(1));
    expect(adhan.tested.single.prayer, 'maghrib');
    expect(adhan.tested.single.event, 'adhan');
    expect(adhan.tested.single.at, DateTime(2026, 12, 25, 9, 30));
    expect(adhan.tested.single.popup, isTrue);

    await tester.tap(find.text('إيقاف').first);
    await tester.pumpAndSettle();
    expect(adhan.stopCalls, 1);
  });

  testWidgets('without notifications there are no test, stop or picking', (
    tester,
  ) async {
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(
      tester,
      services,
      const PrayerAlertScreen(kind: PrayerKind.fajr),
    );

    expect(find.text('تجربة'), findsNothing);
    expect(find.text('إيقاف'), findsNothing);
    expect(find.text('اختر ملفاً من الهاتف'), findsNothing);
  });

  testWidgets('permission rows show and request with a fake backend', (
    tester,
  ) async {
    final adhan = _FakeAdhanBackend()
      ..missingPermissions = <AdhanPermission>{
        AdhanPermission.overlay,
        AdhanPermission.fullScreen,
        AdhanPermission.battery,
      };
    final services = await _openWithFakes(tester, adhan);
    await pumpScreen(
      tester,
      services,
      const PrayerAlertScreen(kind: PrayerKind.fajr),
    );

    await _scrollTo(tester, find.text('السماح بالعمل في الخلفية'));
    expect(find.text('السماح بالظهور فوق التطبيقات'), findsOneWidget);
    expect(find.text('السماح بالظهور على شاشة القفل'), findsOneWidget);
    expect(find.text('السماح بالعمل في الخلفية'), findsOneWidget);

    final Finder overlayRow = find.ancestor(
      of: find.text('السماح بالظهور فوق التطبيقات'),
      matching: find.byType(Row),
    );
    await tester.tap(
      find.descendant(of: overlayRow, matching: find.text('السماح')),
    );
    await tester.pumpAndSettle();
    expect(adhan.requested, contains(AdhanPermission.overlay));
  });

  testWidgets('overlay rows hide when no active style uses a popup', (
    tester,
  ) async {
    final adhan = _FakeAdhanBackend()
      ..missingPermissions = <AdhanPermission>{
        AdhanPermission.overlay,
        AdhanPermission.fullScreen,
        AdhanPermission.battery,
      };
    final services = await _openWithFakes(tester, adhan);
    await tester.runAsync(
      () => services.user.setReminders(
        ReminderSettings(
          prayers: <PrayerKind, PrayerAlert>{
            PrayerKind.fajr: PrayerAlert(
              adhan: true,
            ).withStyle(AlertEvent.adhan, const AlertStyle(popup: false)),
          },
        ),
      ),
    );
    await pumpScreen(
      tester,
      services,
      const PrayerAlertScreen(kind: PrayerKind.fajr),
    );

    await _scrollTo(tester, find.text('السماح بالعمل في الخلفية'));
    expect(find.text('السماح بالظهور فوق التطبيقات'), findsNothing);
    expect(find.text('السماح بالظهور على شاشة القفل'), findsNothing);
    expect(find.text('السماح بالعمل في الخلفية'), findsOneWidget);
  });

  testWidgets('turning a section on requests notification permission', (
    tester,
  ) async {
    final adhan = _FakeAdhanBackend();
    final backend = _FakeNotificationBackend(enabled: false);
    final services = await _openWithFakes(
      tester,
      adhan,
      notificationBackend: backend,
    );
    await pumpScreen(
      tester,
      services,
      const PrayerAlertScreen(kind: PrayerKind.isha),
    );

    await tester.tap(_sectionSwitch('قبل الأذان'));
    await tester.pumpAndSettle();

    expect(backend.requestCalls, 1);
    expect(services.user.reminders.alert(PrayerKind.isha).beforeMinutes, 10);
  });

  testWidgets('reminder and prayer rows open this screen', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(tester, services, const RemindersScreen());
    await tester.tap(find.text('العشاء'));
    await tester.pumpAndSettle();
    expect(find.byType(PrayerAlertScreen), findsOneWidget);
    expect(find.text('إعدادات صلاة العشاء'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await pumpScreen(tester, services, const PrayerScreen());
    await tester.pump();
    expect(find.byIcon(Icons.tune_rounded), findsWidgets);
    await tester.tap(find.text('العصر'));
    await tester.pumpAndSettle();
    expect(find.byType(PrayerAlertScreen), findsOneWidget);
    expect(find.text('إعدادات صلاة العصر'), findsOneWidget);
  });

  testWidgets('no overflow at 320 dp with 1.5x text', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpScreen(
      tester,
      services,
      const MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(1.5)),
        child: PrayerAlertScreen(kind: PrayerKind.fajr),
      ),
    );
    expect(tester.takeException(), isNull);

    await tester.tap(_sectionSwitch('قبل الأذان'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await _scrollTo(tester, find.text('الإقامة'));
    await tester.tap(_sectionSwitch('الإقامة'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    for (int i = 0; i < 10; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'scroll step $i');
    }
  });
}
