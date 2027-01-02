import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';
import 'package:wanasmuslim/data/reminders/notification_service.dart';
import 'package:wanasmuslim/data/reminders/reminder_plan.dart';
import 'package:wanasmuslim/data/reminders/reminder_settings.dart';
import 'package:wanasmuslim/features/reminders/reminders_screen.dart';
import 'package:wanasmuslim/features/settings/permissions.dart';
import 'dart:io';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wanasmuslim/app/app_scope.dart';
import 'package:wanasmuslim/data/user_store.dart';

import 'support.dart';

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

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    250,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('toggling a prayer adhan switch persists', (tester) async {
    tester.view.physicalSize = const Size(800, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(tester, services, const RemindersScreen());

    expect(services.user.reminders.alert(PrayerKind.fajr).adhan, isTrue);
    expect(find.text('الفجر'), findsOneWidget);
    expect(find.text('أذان'), findsWidgets);

    await _scrollTo(tester, find.text('الفجر'));
    final Finder fajrSwitch = find.descendant(
      of: find
          .ancestor(of: find.text('الفجر'), matching: find.byType(Row))
          .first,
      matching: find.byType(Switch),
    );
    await tester.tap(fajrSwitch.first);
    await tester.pumpAndSettle();

    final ReminderSettings saved = (await tester.runAsync(
      () async => services.user.reminders,
    ))!;
    expect(saved.alert(PrayerKind.fajr).adhan, isFalse);
    expect(find.text('متوقف'), findsWidgets);
  });

  testWidgets('prayer summary and row opens the prayer screen', (tester) async {
    tester.view.physicalSize = const Size(800, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final services = (await tester.runAsync(openTestServices))!;
    await tester.runAsync(
      () => services.user.setReminders(
        const ReminderSettings(
          prayers: <PrayerKind, PrayerAlert>{
            PrayerKind.fajr: PrayerAlert(
              adhan: true,
              beforeMinutes: 10,
              iqamaMinutes: 15,
            ),
            PrayerKind.dhuhr: PrayerAlert(adhan: false),
          },
        ),
      ),
    );
    await pumpScreen(tester, services, const RemindersScreen());

    expect(find.text('أذان · قبله ١٠ د · إقامة ١٥ د'), findsOneWidget);
    expect(
      find.textContaining(
        'للأذكار والتذكيرات. تنبيهات الصلاة تُجدول كمنبّه دائماً.',
      ),
      findsOneWidget,
    );

    final Finder fajrRow = find.text('أذان · قبله ١٠ د · إقامة ١٥ د');
    await _scrollTo(tester, fajrRow);
    await tester.tap(fajrRow);
    await tester.pumpAndSettle();

    expect(find.text('إعدادات صلاة الفجر'), findsOneWidget);
  });

  testWidgets('custom adhan volume persists', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(tester, services, const RemindersScreen());

    expect(find.text('صوت الأذان'), findsWidgets);
    final Finder label = find.text('مستوى صوت مخصص');
    await _scrollTo(tester, label);
    final Finder row = find.ancestor(of: label, matching: find.byType(Row));
    final Finder toggle = find.descendant(
      of: row,
      matching: find.byType(Switch),
    );

    // Full volume out of the box.
    expect(services.user.reminders.adhanVolume, 100);
    await tester.drag(find.byType(Slider), const Offset(80, 0));
    await tester.pumpAndSettle();
    expect(services.user.reminders.adhanVolume, lessThan(100));

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(services.user.reminders.adhanVolume, isNull);
    expect(find.byType(Slider), findsNothing);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(services.user.reminders.adhanVolume, 100);
  });

  testWidgets('adding a custom reminder persists', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;
    await tester.runAsync(() => services.user.addWird('قراءة سورة البقرة', 1));
    await pumpScreen(tester, services, const RemindersScreen());

    final Finder addButton = find.text('إضافة');
    await _scrollTo(tester, addButton);
    await tester.tap(addButton);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'سورة الملك');
    await tester.tap(find.text('قراءة سورة البقرة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();

    final ReminderSettings saved = (await tester.runAsync(
      () async => services.user.reminders,
    ))!;
    expect(saved.custom.length, 1);
    expect(saved.custom.first.title, 'سورة الملك');
    expect(saved.custom.first.wirdId, isNotNull);
    expect(saved.custom.first.on, isTrue);
    expect(find.text('سورة الملك'), findsOneWidget);
  });

  testWidgets('one-tap daily wird reminder persists', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(tester, services, const RemindersScreen());

    final Finder quickBtn = find.text('ذكرني بالورد اليومي');
    await _scrollTo(tester, quickBtn);
    await tester.tap(quickBtn);
    await tester.pumpAndSettle();

    final ReminderSettings saved = (await tester.runAsync(
      () async => services.user.reminders,
    ))!;
    expect(saved.custom.length, 1);
    expect(saved.custom.first.title, 'الورد اليومي');
    expect(saved.custom.first.weekdays.length, 7);
    expect(saved.custom.first.on, isTrue);
  });

  testWidgets(
    'missing permission banner shows and toggle requests permission',
    (tester) async {
      final backend = _FakeBackend(enabled: false);
      final base = (await tester.runAsync(openTestServices))!;
      final notifications = NotificationService(
        user: base.user,
        backend: backend,
      );
      await tester.runAsync(notifications.init);
      final services = (await tester.runAsync(
        () => openTestServices(notifications: notifications),
      ))!;

      await pumpScreen(tester, services, const RemindersScreen());
      expect(find.byType(PermissionsNotice), findsOneWidget);

      // Off and on again: turning something on asks for the permission.
      await _scrollTo(tester, find.text('الفجر'));
      final Finder fajrSwitch = find.descendant(
        of: find
            .ancestor(of: find.text('الفجر'), matching: find.byType(Row))
            .first,
        matching: find.byType(Switch),
      );
      await tester.tap(fajrSwitch.first);
      await tester.pumpAndSettle();
      await tester.tap(fajrSwitch.first);
      await tester.pumpAndSettle();

      expect(backend.requestCalls, 1);
      expect(find.byType(PermissionsNotice), findsNothing);
      expect(services.user.reminders.alert(PrayerKind.fajr).adhan, isTrue);
      notifications.dispose();
    },
  );

  testWidgets('no overflow at 360x640 with text scale 1.8', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpScreen(
      tester,
      services,
      const MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(1.8)),
        child: RemindersScreen(),
      ),
    );
    expect(tester.takeException(), isNull);
    for (int i = 0; i < 10; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('failed wird loading preserves linked reminders', (tester) async {
    final base = (await tester.runAsync(openTestServices))!;

    final directory = Directory.systemTemp.createTempSync(
      'wanas-reminders-test-',
    );

    final path = '${directory.path}/user.db';
    final factory = databaseFactoryFfiNoIsolate;

    final user = (await tester.runAsync(
      () => UserStore.open(path, factory: factory),
    ))!;

    addTearDown(() async {
      await user.close();
      await directory.delete(recursive: true);
    });

    await tester.runAsync(() async {
      await user.setReminders(
        const ReminderSettings(
          custom: [
            CustomReminder(
              id: 1,
              title: 'تذكير اختبار',
              minutes: 1200,
              weekdays: {1, 2, 3, 4, 5, 6, 7},
              wirdId: 1,
              on: true,
            ),
          ],
        ),
      );

      final db = await factory.openDatabase(path);
      await db.execute('DROP TABLE wird_items');
    });

    AppScope scope(Widget child) {
      final original = base.scope(child);

      return AppScope(
        quran: original.quran,
        adhkar: original.adhkar,
        user: user,
        manifest: original.manifest,
        pages: original.pages,
        recitations: original.recitations,
        notifications: original.notifications,
        clock: original.clock,
        report: original.report,
        child: child,
      );
    }

    final services = TestServices(scope, user, base.quran, base.adhkar);

    await pumpScreen(tester, services, const RemindersScreen());

    await _scrollTo(tester, find.text('تعذّر تحميل الأوراد.'));

    expect(find.text('تعذّر تحميل الأوراد.'), findsOneWidget);

    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'إضافة'))
          .onPressed,
      isNull,
    );

    await _scrollTo(tester, find.text('تعديل'));

    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'تعديل'))
          .onPressed,
      isNull,
    );

    expect(find.text('الوِرد المرتبط محذوف'), findsNothing);

    expect(user.reminders.custom.single.wirdId, 1);
    expect(tester.takeException(), isNull);
  });
}
