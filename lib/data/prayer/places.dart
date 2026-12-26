/// Names a position from the bundled GeoNames list, without any network call,
/// so coordinates never leave the phone.
library;

import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:math';

import 'package:flutter/services.dart';

/// Farther than this from a listed city, the name is prefixed with "قرب".
const double _insideKm = 12;

/// The nearest listed city to a position, or null when the list is empty.
Future<String?> nearestPlaceName(double latitude, double longitude) async {
  final data = await rootBundle.load('assets/places/places.tsv.gz');
  final text = utf8.decode(
    gzip.decode(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    ),
  );
  // Degrees of longitude shrink towards the poles.
  final shrink = cos(latitude * pi / 180);
  String? best;
  var bestSquared = double.infinity;
  for (final line in const LineSplitter().convert(text)) {
    final [lat, lon, name] = line.split('\t');
    var east = (double.parse(lon) - longitude).abs();
    if (east > 180) east = 360 - east;
    east *= shrink;
    final north = double.parse(lat) - latitude;
    final squared = east * east + north * north;
    if (squared < bestSquared) {
      bestSquared = squared;
      best = name;
    }
  }
  if (best == null) return null;
  return sqrt(bestSquared) * 111 > _insideKm ? 'قرب $best' : best;
}
