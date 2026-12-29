import 'package:material_ui/material_ui.dart';

import '../data/adhkar_repository.dart';
import '../data/content_database.dart';
import '../data/official_pages.dart';
import '../data/quran_repository.dart';
import '../data/recitations.dart';
import '../data/reports.dart';
import '../data/reminders/notification_service.dart';
import '../data/user_store.dart';

/// The services every screen needs, provided once above the navigator.
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.quran,
    required this.adhkar,
    required this.user,
    required this.manifest,
    required this.pages,
    required this.recitations,
    this.notifications,
    this.clock = DateTime.now,
    this.report = sendReport,
    required super.child,
  });

  final QuranRepository quran;
  final AdhkarRepository adhkar;
  final UserStore user;
  final ContentManifest manifest;
  final OfficialPages pages;
  final Recitations recitations;
  final NotificationService? notifications;

  /// Current local time; replaced in tests.
  final DateTime Function() clock;

  /// Sends a reported mistake; replaced in tests.
  final Future<bool> Function(ContentReport report) report;

  static AppScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!;

  @override
  bool updateShouldNotify(AppScope old) =>
      quran != old.quran ||
      user != old.user ||
      notifications != old.notifications ||
      manifest != old.manifest ||
      pages != old.pages ||
      recitations != old.recitations ||
      clock != old.clock ||
      report != old.report;
}
