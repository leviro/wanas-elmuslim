import 'package:geolocator/geolocator.dart';

import 'package:wanasmuslim/data/prayer/places.dart';
import 'package:wanasmuslim/data/prayer/prayer_config.dart';

/// Label of a position no city could be matched to.
const String kUnnamedPlace = 'موقعي الحالي';

/// A location problem the user can act on. [message] is Arabic and user-facing.
class PrayerLocationException implements Exception {
  const PrayerLocationException(this.message, {this.openSettings});

  final String message;

  /// Opens the settings page that fixes it, when there is one.
  final Future<bool> Function()? openSettings;

  @override
  String toString() => message;
}

/// Resolves the device's coarse position as a [PrayerPlace] named after the
/// nearest listed city, fully offline (no network lookup).
///
/// Flow: location service on, permission checked then requested, coarse
/// (`LocationAccuracy.low`) fix with a 20 s limit. Every failure — service
/// off, permission denied, timeout or platform error — is rethrown as a
/// [PrayerLocationException].
Future<PrayerPlace> currentGpsPlace() async {
  final position = await currentPosition(LocationAccuracy.low);
  return PrayerPlace(
    name:
        await nearestPlaceName(position.latitude, position.longitude) ??
        kUnnamedPlace,
    latitude: position.latitude,
    longitude: position.longitude,
  );
}

/// A fix at [accuracy], asking for what it needs. Every failure is a
/// [PrayerLocationException].
Future<Position> currentPosition(LocationAccuracy accuracy) async {
  try {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw const PrayerLocationException(
        'خدمة الموقع معطّلة. افتح إعدادات الموقع وشغّلها ثم حاول مرة أخرى.',
        openSettings: Geolocator.openLocationSettings,
      );
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.unableToDetermine) {
      permission = await Geolocator.requestPermission();
    }
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      throw const PrayerLocationException(
        'لم يُسمح للتطبيق بموقعك. افتح إعدادات التطبيق واسمح بالموقع.',
        openSettings: Geolocator.openAppSettings,
      );
    }

    return await Geolocator.getCurrentPosition(
      locationSettings: LocationSettings(
        accuracy: accuracy,
        timeLimit: const Duration(seconds: 20),
      ),
    );
  } on PrayerLocationException {
    rethrow;
  } catch (_) {
    throw const PrayerLocationException('تعذّر تحديد موقعك. حاول مرة أخرى.');
  }
}
