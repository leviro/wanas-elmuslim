import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/app/web_link.dart';

void main() {
  const site = 'https://wanas-elmuslim.com';

  test('every kind of address reads as an app link', () {
    const links = {
      '/quran': 'quran',
      '/quran/': 'quran',
      '/quran/2': 'quran:2',
      '/quran/2/255': 'quran:2:255',
      '/quran/page/604': 'quran:page:604',
      '/adhkar': 'adhkar',
      '/adhkar/morning-evening': 'adhkar:morning_evening',
      '/adhkar/27': 'adhkar:27',
      '/prayer': 'prayer',
      '/tasbih': 'tasbih',
      '/tasks': 'tasks',
      '/calendar': 'calendar',
    };
    for (final MapEntry(:key, :value) in links.entries) {
      expect(linkFromWeb('$site$key'), value, reason: key);
    }
    expect(linkFromWeb('https://www.wanas-elmuslim.com/prayer'), 'prayer');
    // What social networks append is ignored.
    expect(linkFromWeb('$site/quran/1/1?fbclid=abc&x=%00#top'), 'quran:1:1');
  });

  test('anything else is ignored', () {
    final bad = [
      'http://wanas-elmuslim.com/prayer',
      'wanas://prayer',
      'https://example.com/prayer',
      'https://wanas-elmuslim.com.example.com/prayer',
      'https://wanas-elmuslim.com@example.com/prayer',
      'https://user@wanas-elmuslim.com/prayer',
      'https://wanas-elmuslim.com:8443/prayer',
      site,
      '$site/',
      '$site/settings',
      '$site/Quran',
      '$site/quran/0',
      '$site/quran/115',
      '$site/quran/02',
      '$site/quran/+2',
      '$site/quran/-2',
      '$site/quran/0x2',
      '$site/quran/٢',
      '$site/quran/2/287',
      '$site/quran/2/255/1',
      '$site/quran/page',
      '$site/quran/page/605',
      '$site/quran/99999999999999999999',
      '$site/quran//2',
      '$site/adhkar/%2e%2e%2fprayer',
      '$site/adhkar/a%00',
      '$site/adhkar/a:b',
      '$site/adhkar/%ff',
      '$site/adhkar/${'a' * 33}',
      '$site/prayer?q=${'a' * 600}',
      'not a url',
      '',
    ];
    for (final url in bad) {
      expect(linkFromWeb(url), isNull, reason: url);
    }
  });
}
