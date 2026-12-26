import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/data/prayer/places.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('names a position with the nearest city, offline', () async {
    expect(await nearestPlaceName(30.9706, 31.1669), 'المحلة الكبرى');
    expect(await nearestPlaceName(30.7865, 31.0004), 'طنطا');
    expect(await nearestPlaceName(31.0364, 31.3807), 'المنصورة');
    expect(await nearestPlaceName(30.0444, 31.2357), 'القاهرة');
    expect(await nearestPlaceName(51.5074, -0.1278), 'لندن');
  });

  test('says near when the position is outside the city', () async {
    // Open desert between Cairo and Suez.
    expect(await nearestPlaceName(30.05, 31.95), startsWith('قرب '));
  });
}
