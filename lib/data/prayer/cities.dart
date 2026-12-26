import 'package:wanasmuslim/data/prayer/prayer_config.dart';

/// Offline city list: the 27 Egyptian governorate capitals first, then the
/// holy cities, then every Arab League capital, then major world cities.
///
/// Names are Arabic, coordinates are decimal degrees to 4 places.
const List<PrayerPlace> kCities = <PrayerPlace>[
  // 1..27 — Egyptian governorate capitals.
  PrayerPlace(name: 'القاهرة', latitude: 30.0444, longitude: 31.2357),
  PrayerPlace(name: 'الإسكندرية', latitude: 31.2001, longitude: 29.9187),
  PrayerPlace(name: 'بورسعيد', latitude: 31.2653, longitude: 32.3019),
  PrayerPlace(name: 'السويس', latitude: 29.9668, longitude: 32.5498),
  PrayerPlace(name: 'المنصورة', latitude: 31.0364, longitude: 31.3807),
  PrayerPlace(name: 'الزقازيق', latitude: 30.5877, longitude: 31.5020),
  PrayerPlace(name: 'بنها', latitude: 30.4660, longitude: 31.1844),
  PrayerPlace(name: 'كفر الشيخ', latitude: 31.1117, longitude: 30.9386),
  PrayerPlace(name: 'طنطا', latitude: 30.7865, longitude: 31.0004),
  PrayerPlace(name: 'شبين الكوم', latitude: 30.5590, longitude: 31.0100),
  PrayerPlace(name: 'دمنهور', latitude: 31.0341, longitude: 30.4690),
  PrayerPlace(name: 'الإسماعيلية', latitude: 30.6043, longitude: 32.2715),
  PrayerPlace(name: 'بني سويف', latitude: 29.0661, longitude: 31.0994),
  PrayerPlace(name: 'الفيوم', latitude: 29.3095, longitude: 30.8418),
  PrayerPlace(name: 'المنيا', latitude: 28.0871, longitude: 30.7618),
  PrayerPlace(name: 'أسيوط', latitude: 27.1783, longitude: 31.1859),
  PrayerPlace(name: 'سوهاج', latitude: 26.5560, longitude: 31.6940),
  PrayerPlace(name: 'قنا', latitude: 26.1642, longitude: 32.7264),
  PrayerPlace(name: 'الأقصر', latitude: 25.6872, longitude: 32.6396),
  PrayerPlace(name: 'أسوان', latitude: 24.0889, longitude: 32.8998),
  PrayerPlace(name: 'الغردقة', latitude: 27.2579, longitude: 33.8116),
  PrayerPlace(name: 'الخارجة', latitude: 25.4380, longitude: 30.5461),
  PrayerPlace(name: 'مطروح', latitude: 31.3543, longitude: 27.2373),
  PrayerPlace(name: 'العريش', latitude: 31.1261, longitude: 33.7965),
  PrayerPlace(name: 'شرم الشيخ', latitude: 27.9158, longitude: 34.3299),
  PrayerPlace(name: 'الجيزة', latitude: 30.0085, longitude: 31.2109),
  PrayerPlace(name: 'دمياط', latitude: 31.4167, longitude: 31.8133),

  // Holy cities.
  PrayerPlace(name: 'مكة المكرمة', latitude: 21.4225, longitude: 39.8262),
  PrayerPlace(name: 'المدينة المنورة', latitude: 24.4686, longitude: 39.6142),
  PrayerPlace(name: 'القدس', latitude: 31.7683, longitude: 35.2137),

  // Arab League capitals (Cairo and Jerusalem are listed above).
  PrayerPlace(name: 'تونس', latitude: 36.8065, longitude: 10.1815),
  PrayerPlace(name: 'الجزائر', latitude: 36.7538, longitude: 3.0588),
  PrayerPlace(name: 'الرباط', latitude: 34.0209, longitude: -6.8416),
  PrayerPlace(name: 'طرابلس', latitude: 32.8872, longitude: 13.1913),
  PrayerPlace(name: 'الخرطوم', latitude: 15.5007, longitude: 32.5599),
  PrayerPlace(name: 'بغداد', latitude: 33.3152, longitude: 44.3661),
  PrayerPlace(name: 'الكويت', latitude: 29.3759, longitude: 47.9774),
  PrayerPlace(name: 'الرياض', latitude: 24.7136, longitude: 46.6753),
  PrayerPlace(name: 'الدوحة', latitude: 25.2854, longitude: 51.5310),
  PrayerPlace(name: 'المنامة', latitude: 26.2285, longitude: 50.5860),
  PrayerPlace(name: 'مسقط', latitude: 23.5880, longitude: 58.3829),
  PrayerPlace(name: 'صنعاء', latitude: 15.3694, longitude: 44.1910),
  PrayerPlace(name: 'أبوظبي', latitude: 24.4539, longitude: 54.3773),
  PrayerPlace(name: 'عمّان', latitude: 31.9539, longitude: 35.9106),
  PrayerPlace(name: 'دمشق', latitude: 33.5138, longitude: 36.2765),
  PrayerPlace(name: 'بيروت', latitude: 33.8938, longitude: 35.5018),
  PrayerPlace(name: 'نواكشوط', latitude: 18.0735, longitude: -15.9582),
  PrayerPlace(name: 'موروني', latitude: 11.7172, longitude: 43.2473),
  PrayerPlace(name: 'جيبوتي', latitude: 11.5721, longitude: 43.1456),
  PrayerPlace(name: 'مقديشو', latitude: 2.0469, longitude: 45.3182),

  // Beyond the Arab League.
  PrayerPlace(name: 'إسطنبول', latitude: 41.0082, longitude: 28.9784),
  PrayerPlace(name: 'لندن', latitude: 51.5074, longitude: -0.1278),
  PrayerPlace(name: 'باريس', latitude: 48.8566, longitude: 2.3522),
  PrayerPlace(name: 'برلين', latitude: 52.5200, longitude: 13.4050),
  PrayerPlace(name: 'نيويورك', latitude: 40.7128, longitude: -74.0060),
  PrayerPlace(name: 'تورونتو', latitude: 43.6532, longitude: -79.3832),
  PrayerPlace(name: 'كوالالمبور', latitude: 3.1390, longitude: 101.6869),
  PrayerPlace(name: 'جاكرتا', latitude: -6.2088, longitude: 106.8456),
];
