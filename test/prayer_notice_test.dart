import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/app/widget_sync.dart';
import 'package:wanasmuslim/data/app_settings.dart';
import 'package:wanasmuslim/data/reminders/notification_service.dart';
import 'package:wanasmuslim/features/settings/settings_screen.dart';

import 'reminder_service_test.dart'
    show FakeAdhanBackend, FakeNotificationBackend;
import 'support.dart';

class _DenyNotificationBackend extends FakeNotificationBackend {
  _DenyNotificationBackend() : super(notificationsEnabled: false);

  @override
  Future<bool> requestNotificationsPermission() async {
    log.add('requestNotifications');
    return false;
  }
}

void main() {
  const channel = MethodChannel('wanas/widgets');

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets(
    'schedule JSON carries notice flag off by default and on when enabled',
    (tester) async {
      final services = (await tester.runAsync(openTestServices))!;
      addTearDown(() => tester.runAsync(services.user.close));
      final now = DateTime(2026, 12, 28, 9);

      final offJson =
          jsonDecode(widgetSchedule(services.user, now))
              as Map<String, Object?>;
      expect(services.user.prayerNotice, isFalse);
      expect(offJson['notice'], isFalse);

      await tester.runAsync(() => services.user.setPrayerNotice(true));
      final onJson =
          jsonDecode(widgetSchedule(services.user, now))
              as Map<String, Object?>;
      expect(services.user.prayerNotice, isTrue);
      expect(onJson['notice'], isTrue);

      await tester.runAsync(() => services.user.setPrayerNotice(false));
      final backOffJson =
          jsonDecode(widgetSchedule(services.user, now))
              as Map<String, Object?>;
      expect(services.user.prayerNotice, isFalse);
      expect(backOffJson['notice'], isFalse);
    },
  );

  testWidgets(
    'settings switch stays off when notification permission is refused',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final sent = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'update') sent.add(call.arguments as String);
            return null;
          });

      final base = (await tester.runAsync(openTestServices))!;
      final backend = _DenyNotificationBackend();
      final notifications = NotificationService(
        user: base.user,
        backend: backend,
        adhan: FakeAdhanBackend(),
      );
      await tester.runAsync(notifications.init);
      addTearDown(() {
        notifications.dispose();
        return tester.runAsync(base.user.close);
      });
      final services = (await tester.runAsync(
        () => openTestServices(notifications: notifications),
      ))!;
      addTearDown(() => tester.runAsync(services.user.close));

      await pumpScreen(tester, services, const SettingsScreen());
      final tile = find.widgetWithText(SwitchListTile, 'المواقيت في الإشعارات');
      expect(tile, findsOneWidget);
      expect(tester.widget<SwitchListTile>(tile).value, isFalse);

      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(backend.log, contains('requestNotifications'));
      expect(services.user.prayerNotice, isFalse);
      expect(sent, isEmpty);
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    },
  );

  testWidgets(
    'settings switch requests permission and syncs immediately on and off',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final sent = <Map<String, Object?>>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'update') {
              sent.add(
                jsonDecode(call.arguments as String) as Map<String, Object?>,
              );
            }
            return null;
          });

      final backend = FakeNotificationBackend(notificationsEnabled: false);
      final services = (await tester.runAsync(() async {
        final s = await openTestServices();
        final notifications = NotificationService(
          user: s.user,
          backend: backend,
          adhan: FakeAdhanBackend(),
        );
        await notifications.init();
        return (s, notifications);
      }))!;
      final (inner, notifications) = services;
      addTearDown(() {
        notifications.dispose();
        return tester.runAsync(inner.user.close);
      });
      final wired = (await tester.runAsync(
        () => openTestServices(notifications: notifications),
      ))!;
      addTearDown(() => tester.runAsync(wired.user.close));

      await pumpScreen(tester, wired, const SettingsScreen());
      final tile = find.widgetWithText(SwitchListTile, 'المواقيت في الإشعارات');

      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(backend.log, contains('requestNotifications'));
      expect(wired.user.prayerNotice, isTrue);
      expect(sent, isNotEmpty);
      expect(sent.last['notice'], isTrue);

      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(wired.user.prayerNotice, isFalse);
      expect(sent.last['notice'], isFalse);
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    },
  );

  testWidgets('iOS hides the prayer notice switch', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final services = (await tester.runAsync(openTestServices))!;
    addTearDown(() => tester.runAsync(services.user.close));

    await pumpScreen(tester, services, const SettingsScreen());
    expect(find.text('المواقيت في الإشعارات'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });
}
