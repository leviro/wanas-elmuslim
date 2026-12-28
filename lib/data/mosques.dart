/// The mosques around a point, from Google Places (New) Nearby Search. The
/// point goes to Google and is not kept.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

class Mosque {
  const Mosque({
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.meters,
  });

  /// Google's place id.
  final String id;
  final String name;
  final String address;
  final double latitude;
  final double longitude;

  /// Straight-line distance from where the user is.
  final double meters;
}

class MosqueSearchException implements Exception {
  const MosqueSearchException(this.message);

  /// Arabic, for the user.
  final String message;

  @override
  String toString() => message;
}

final Uri _endpoint = Uri.parse(
  'https://places.googleapis.com/v1/places:searchNearby',
);

/// Only what is shown, since each field asked for is billed.
const String _fields =
    'places.id,places.displayName,places.formattedAddress,places.location';

/// Far enough for a village, near enough to walk or drive.
const double _radius = 5000;

double metersBetween(double lat1, double lon1, double lat2, double lon2) {
  const toRadians = pi / 180;
  final north = (lat2 - lat1) * toRadians;
  final east = (lon2 - lon1) * toRadians;
  final half =
      pow(sin(north / 2), 2) +
      cos(lat1 * toRadians) * cos(lat2 * toRadians) * pow(sin(east / 2), 2);
  return 2 * 6371000 * asin(sqrt(half));
}

/// The places in a Nearby Search answer, nearest first.
List<Mosque> parseMosques(String body, double latitude, double longitude) {
  final places = (jsonDecode(body) as Map<String, Object?>)['places'];
  final mosques = <Mosque>[];
  for (final place in places as List<Object?>? ?? const []) {
    if (place case {
      'id': final String id,
      'displayName': {'text': final String name},
      'location': {'latitude': final num lat, 'longitude': final num lon},
    }) {
      mosques.add(
        Mosque(
          id: id,
          name: name,
          address: place['formattedAddress'] as String? ?? '',
          latitude: lat.toDouble(),
          longitude: lon.toDouble(),
          meters: metersBetween(
            latitude,
            longitude,
            lat.toDouble(),
            lon.toDouble(),
          ),
        ),
      );
    }
  }
  return mosques..sort((a, b) => a.meters.compareTo(b.meters));
}

/// Up to twenty mosques around the point. [access] is from `placesAccess`.
Future<List<Mosque>> nearbyMosques(
  double latitude,
  double longitude,
  Map<String, String> access,
) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final request = await client.postUrl(_endpoint);
    request.headers
      ..contentType = ContentType.json
      ..set('X-Goog-Api-Key', access['key']!)
      ..set('X-Goog-FieldMask', _fields)
      ..set('X-Android-Package', access['package']!)
      ..set('X-Android-Cert', access['cert']!);
    request.add(
      utf8.encode(
        jsonEncode({
          'includedTypes': ['mosque'],
          'maxResultCount': 20,
          'rankPreference': 'DISTANCE',
          'languageCode': 'ar',
          'locationRestriction': {
            'circle': {
              'center': {'latitude': latitude, 'longitude': longitude},
              'radius': _radius,
            },
          },
        }),
      ),
    );
    final response = await request.close().timeout(const Duration(seconds: 20));
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode != HttpStatus.ok) {
      throw const MosqueSearchException('خرائط Google لم ترد. حاول لاحقًا.');
    }
    return parseMosques(body, latitude, longitude);
  } on MosqueSearchException {
    rethrow;
  } on Exception {
    throw const MosqueSearchException(
      'تعذّر الاتصال بخرائط Google. تأكد من الإنترنت.',
    );
  } finally {
    client.close(force: true);
  }
}
