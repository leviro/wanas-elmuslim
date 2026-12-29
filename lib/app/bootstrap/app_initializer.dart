import 'dart:async';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:wanasmuslim/app/app_scope.dart';
import 'package:wanasmuslim/app/bootstrap/bootstrap_result.dart';
import 'package:wanasmuslim/data/adhkar_repository.dart';
import 'package:wanasmuslim/data/app_settings.dart';
import 'package:wanasmuslim/data/content_database.dart';
import 'package:wanasmuslim/data/official_pages.dart';
import 'package:wanasmuslim/data/prayer/location.dart';
import 'package:wanasmuslim/data/prayer/places.dart';
import 'package:wanasmuslim/data/prayer/prayer_config.dart';
import 'package:wanasmuslim/data/quran_repository.dart';
import 'package:wanasmuslim/data/rating.dart';
import 'package:wanasmuslim/data/recitations.dart';
import 'package:wanasmuslim/data/reminders/notification_service.dart';
import 'package:wanasmuslim/data/user_store.dart';

class AppInitializer {
  static Future<BootstrapResult> openServices() async {
    final manifest = ContentManifest.parse(
      await rootBundle.loadString('assets/content/manifest.json'),
    );
    final directory = await getDatabasesPath();
    final content = await openContentDatabase(
      manifest,
      directory: directory,
      loadAsset: (asset) async {
        final data = await rootBundle.load(asset);
        return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      },
    );
    final user = await UserStore.open('$directory/user.db');
    await _nameSavedPosition(user);
    final pages = await OfficialPages.load(rootBundle);
    final quran = QuranRepository(content);
    final adhkar = AdhkarRepository(content);
    final recitations = Recitations(directory: getApplicationSupportDirectory);
    NotificationService? notifications;
    try {
      final service = NotificationService(user: user);
      if (await service.init()) {
        notifications = service;
      }
    } catch (_) {
      // A plugin failure must never stop the app from opening.
    }
    // Once the app is on screen; does nothing until it has been used two days.
    unawaited(
      Future<void>.delayed(
        const Duration(seconds: 4),
        () => maybeAskForRating(user, DateTime.now()),
      ).catchError((Object _) {}),
    );
    return (
      scope: (child) => AppScope(
        quran: quran,
        adhkar: adhkar,
        user: user,
        manifest: manifest,
        pages: pages,
        recitations: recitations,
        notifications: notifications,
        child: child,
      ),
      user: user,
      notifications: notifications,
    );
  }

  /// Versions before the place list saved a GPS position without its name.
  static Future<void> _nameSavedPosition(UserStore user) async {
    final config = user.prayerConfig;
    final place = config.place;
    if (place.name != kUnnamedPlace) return;
    final name = await nearestPlaceName(place.latitude, place.longitude);
    if (name == null) return;
    await user.setPrayerConfig(
      config.copyWith(
        place: PrayerPlace(
          name: name,
          latitude: place.latitude,
          longitude: place.longitude,
        ),
      ),
    );
  }
}
