/// Real content database and a fresh in-memory user store for tests.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wanasmuslim/app/app.dart';
import 'package:wanasmuslim/app/app_scope.dart';
import 'package:wanasmuslim/data/adhkar_repository.dart';
import 'package:wanasmuslim/data/content_database.dart';
import 'package:wanasmuslim/data/official_pages.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';
import 'package:wanasmuslim/data/quran_repository.dart';
import 'package:wanasmuslim/data/recitations.dart';
import 'package:wanasmuslim/data/reports.dart';
import 'package:wanasmuslim/data/reminders/notification_service.dart';
import 'package:wanasmuslim/data/reminders/reminder_settings.dart';
import 'package:wanasmuslim/data/user_store.dart';

class TestServices {
  TestServices(this.scope, this.user, this.quran, this.adhkar);

  final AppScope Function(Widget) scope;
  final UserStore user;
  final QuranRepository quran;
  final AdhkarRepository adhkar;
}

/// In `testWidgets` call it as `(await tester.runAsync(openTestServices))!`,
/// and wrap any direct database call in `tester.runAsync` too.
Future<TestServices> openTestServices({
  DateTime Function()? clock,
  NotificationService? notifications,
  Future<bool> Function(ContentReport report)? report,
  Recitations? recitations,
}) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  final factory = databaseFactoryFfiNoIsolate;
  final manifest = ContentManifest.parse(
    File('assets/content/manifest.json').readAsStringSync(),
  );
  final content = await factory.openDatabase(
    File('assets/content/content.db').absolute.path,
    options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
  );
  final user = await UserStore.open(inMemoryDatabasePath, factory: factory);
  // The in-memory database is shared within a test file; start each test clean.
  await user.deleteEverything();
  final quran = QuranRepository(content);
  final adhkar = AdhkarRepository(content);
  // Offline, with nothing downloaded, unless a test brings its own.
  final audio =
      recitations ??
      Recitations(
        directory: () async =>
            Directory('${Directory.systemTemp.path}/wanas-no-recitations'),
        fetch: (url, {first, last}) =>
            Stream.error(const SocketException('offline')),
      );
  AppScope scope(Widget child) => AppScope(
    quran: quran,
    adhkar: adhkar,
    user: user,
    manifest: manifest,
    // Independent of whether the images were built on this machine.
    pages: const OfficialPages.none(),
    recitations: audio,
    notifications: notifications,
    clock: clock ?? () => DateTime(2026, 12, 25, 9, 30),
    report: report ?? (_) async => true,
    child: child,
  );
  return TestServices(scope, user, quran, adhkar);
}

/// Pumps [screen] inside the real theme, RTL direction and services.
Future<void> pumpScreen(
  WidgetTester tester,
  TestServices services,
  Widget screen,
) async {
  await tester.pumpWidget(
    WanasApp(scope: services.scope, user: services.user, home: screen),
  );
  await tester.pumpAndSettle();
}

/// Every adhan switched off, for tests that are about other reminders.
const Map<PrayerKind, PrayerAlert> kNoAdhan = {
  PrayerKind.fajr: PrayerAlert(adhan: false),
  PrayerKind.dhuhr: PrayerAlert(adhan: false),
  PrayerKind.asr: PrayerAlert(adhan: false),
  PrayerKind.maghrib: PrayerAlert(adhan: false),
  PrayerKind.isha: PrayerAlert(adhan: false),
};
const AdhkarNudge kNoNudge = AdhkarNudge(on: false);
const ReminderSettings kQuiet = ReminderSettings(
  prayers: kNoAdhan,
  morning: kNoNudge,
  evening: kNoNudge,
  askAfterPrayer: false,
);
