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
import 'package:wanasmuslim/features/settings/permissions.dart';
import 'package:wanasmuslim/features/prayer/prayer_screen.dart';
import 'package:wanasmuslim/features/reminders/reminders_screen.dart';
import 'package:wanasmuslim/features/settings/settings_screen.dart';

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
  bool silent = false;

  @override
  Future<bool> phoneSilent() async => silent;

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
    // Tall enough to build all three sections of the list at once.
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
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

    // Do Not Disturb has a switch of its own, on by default for the adhan.
    await tester.tap(
      find
          .descendant(of: _sectionCard('الأذان'), matching: find.byType(Switch))
          .at(2),
    );
    await tester.pumpAndSettle();
    expect(
      services.user.reminders
          .alert(PrayerKind.fajr)
          .style(AlertEvent.adhan)
          .ringInDnd,
      isFalse,
    );

    expect(
      find.text('اختر أذان الفجر لأحمد خلف، أو أضف تسجيلاً من هاتفك.'),
      findsOneWidget,
    );
    expect(find.text('أذان آدم سيناجدا'), findsOneWidget);

    await tester.tap(find.text('أذان آدم سيناجدا'));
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
    expect(
      find.text('اختر أذان الفجر لأحمد خلف، أو أضف تسجيلاً من هاتفك.'),
      findsNothing,
    );

    // The other bundled adhan and a file from the phone are choices too.
    await tester.tap(find.text('أذان الشيخ حسام حسنين'));
    await tester.pumpAndSettle();
    expect(find.text('اختر ملفاً من الهاتف'), findsOneWidget);
    await tester.tap(find.text('أذان آدم سيناجدا'));
    await tester.pumpAndSettle();
    expect(
      services.user.reminders
          .alert(PrayerKind.fajr)
          .style(AlertEvent.adhan)
          .sound,
      'raw:adhan',
    );
  });

  testWidgets('the muezzins are offered, the Fajr one for Fajr only', (
    tester,
  ) async {
    final services = await _openWithFakes(tester, _FakeAdhanBackend());
    await pumpScreen(
      tester,
      services,
      const PrayerAlertScreen(kind: PrayerKind.dhuhr),
    );
    await _scrollTo(tester, find.text('أذان آدم سيناجدا'));
    await tester.tap(find.text('أذان آدم سيناجدا'));
    await tester.pumpAndSettle();
    expect(find.text('أذان الفجر لأحمد خلف'), findsNothing);
    expect(find.text('أذان المسجد النبوي'), findsOneWidget);
    await tester.tap(find.text('أذان أحمد خلف ٢'));
    await tester.pumpAndSettle();
    expect(
      services.user.reminders
          .alert(PrayerKind.dhuhr)
          .style(AlertEvent.adhan)
          .sound,
      'raw:adhan_khalaf_2',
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

    expect(
      find.text('اختر أذان الفجر لأحمد خلف، أو أضف تسجيلاً من هاتفك.'),
      findsNothing,
    );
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

  testWidgets('a silent phone is named where the alert stays quiet', (
    tester,
  ) async {
    final adhan = _FakeAdhanBackend()..silent = true;
    final services = await _openWithFakes(tester, adhan);
    await pumpScreen(
      tester,
      services,
      const PrayerAlertScreen(kind: PrayerKind.fajr),
    );

    const hint = 'هاتفك على الصامت الآن، فلن تسمع هذا التنبيه.';
    // The adhan rings on a silent phone by default, so nothing is said.
    expect(find.text(hint), findsNothing);
    await _scrollTo(tester, find.text('قبل الأذان'));
    await tester.tap(
      find.descendant(
        of: find.ancestor(
          of: find.text('قبل الأذان'),
          matching: find.byType(Row),
        ),
        matching: find.byType(Switch),
      ),
    );
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.text(hint));
    expect(find.text(hint), findsOneWidget);
  });

  testWidgets('settings says what is missing and opens the list', (
    tester,
  ) async {
    final adhan = _FakeAdhanBackend()
      ..missingPermissions = <AdhanPermission>{AdhanPermission.overlay};
    final services = await _openWithFakes(tester, adhan);
    await pumpScreen(tester, services, const SettingsScreen());

    await tester.tap(find.textContaining('غير مفعّل'));
    await tester.pumpAndSettle();
    expect(find.byType(PermissionsScreen), findsOneWidget);
    expect(find.text('الظهور فوق التطبيقات'), findsOneWidget);
  });

  testWidgets('a missing permission leads to the list that grants it', (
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

    const notice = 'ينقص إذن حتى يعمل الأذان كما ينبغي.';
    await _scrollTo(tester, find.text(notice));
    await tester.tap(find.text(notice));
    await tester.pumpAndSettle();
    expect(find.byType(PermissionsScreen), findsOneWidget);
    expect(find.text('الظهور فوق التطبيقات'), findsOneWidget);
    expect(find.text('الظهور على شاشة القفل'), findsOneWidget);
    expect(find.text('العمل في الخلفية'), findsOneWidget);

    final Finder overlayRow = find.ancestor(
      of: find.text('الظهور فوق التطبيقات'),
      matching: find.byType(ListTile),
    );
    await tester.tap(
      find.descendant(of: overlayRow, matching: find.text('سماح')),
    );
    await tester.pumpAndSettle();
    expect(adhan.requested, contains(AdhanPermission.overlay));
  });

  testWidgets('no notice when only an unused window is not allowed', (
    tester,
  ) async {
    final adhan = _FakeAdhanBackend()
      ..missingPermissions = <AdhanPermission>{
        AdhanPermission.overlay,
        AdhanPermission.fullScreen,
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

    await _scrollTo(tester, find.text('الإقامة'));
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.byType(PermissionsNotice), findsNothing);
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
    await _scrollTo(tester, find.text('العشاء'));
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
