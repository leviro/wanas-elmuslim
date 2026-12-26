import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/data/official_pages.dart';
import 'package:wanasmuslim/data/quran_models.dart';

void main() {
  test('a press picks the ayah that ends at or after it', () {
    const page = PageImage(
      width: 1,
      height: 1,
      // Two medallions on the second line, one on the last.
      marks: [(x: 0.6, y: 0.1), (x: 0.2, y: 0.1), (x: 0.3, y: 0.97)],
    );
    expect(medallionAt(page, 317, 0.9, 0.03), 0);
    expect(medallionAt(page, 317, 0.8, 0.1), 0);
    expect(medallionAt(page, 317, 0.4, 0.1), 1);
    expect(medallionAt(page, 317, 0.1, 0.1), 2);
    expect(medallionAt(page, 317, 0.9, 0.5), 2);
  });

  test('the index must cover every page', () {
    String index(int count) => jsonEncode({
      'pages': [
        for (var i = 0; i < count; i++)
          {'width': 1080, 'height': 1737, 'marks': <Object>[]},
      ],
    });
    expect(
      OfficialPages.parseIndex(index(kMushafPageCount)),
      hasLength(kMushafPageCount),
    );
    expect(() => OfficialPages.parseIndex(index(3)), throwsFormatException);
  });
}
