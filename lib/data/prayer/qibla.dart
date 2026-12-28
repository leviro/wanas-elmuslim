/// Direction of the Kaaba, calculated on the phone.
library;

import 'dart:math';

const double _kaabaLatitude = 21.422487;
const double _kaabaLongitude = 39.826206;

/// Degrees clockwise from true north, along the shortest path to the Kaaba.
double qiblaBearing(double latitude, double longitude) {
  const toRadians = pi / 180;
  final from = latitude * toRadians;
  const to = _kaabaLatitude * toRadians;
  final east = (_kaabaLongitude - longitude) * toRadians;
  final angle = atan2(
    sin(east) * cos(to),
    cos(from) * sin(to) - sin(from) * cos(to) * cos(east),
  );
  return (angle / toRadians + 360) % 360;
}

/// Kilometres to the Kaaba over the earth's surface.
double kaabaDistanceKm(double latitude, double longitude) {
  const toRadians = pi / 180;
  final from = latitude * toRadians;
  const to = _kaabaLatitude * toRadians;
  final north = to - from;
  final east = (_kaabaLongitude - longitude) * toRadians;
  final half =
      pow(sin(north / 2), 2) + cos(from) * cos(to) * pow(sin(east / 2), 2);
  return 2 * 6371 * asin(sqrt(half));
}

/// How far to turn from [heading] to face [bearing], in (-180, 180].
/// Positive is clockwise.
double turnTo(double bearing, double heading) {
  final turn = (bearing - heading) % 360;
  return turn > 180 ? turn - 360 : turn;
}
