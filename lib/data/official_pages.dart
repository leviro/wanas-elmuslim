/// The official King Fahd Complex page images, present when the build includes
/// them (see `tools/pages/build_pages.py`).
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'quran_models.dart';

class PageImage {
  const PageImage({
    required this.width,
    required this.height,
    required this.marks,
  });

  final int width;
  final int height;

  /// Centres of the ayah medallions as fractions of the page, in reading order.
  final List<({double x, double y})> marks;
}

/// Which ayah medallion a press at ([x], [y]) belongs to: the first one at or
/// after that place in reading order (right to left, top to bottom).
int medallionAt(PageImage page, int pageNumber, double x, double y) {
  // Half a line: pages 1 and 2 are set larger than the 15-line pages.
  final half = pageNumber <= 2 ? 1 / 22 : 1 / 30;
  for (var i = 0; i < page.marks.length; i++) {
    final mark = page.marks[i];
    if (mark.y > y + half) return i;
    if ((mark.y - y).abs() <= half && mark.x <= x + 0.04) return i;
  }
  return page.marks.length - 1;
}

class OfficialPages {
  const OfficialPages(this._pages);

  /// A build without the images.
  const OfficialPages.none() : _pages = null;

  final List<PageImage>? _pages;

  bool get available => _pages != null;

  PageImage page(int number) => _pages![number - 1];

  static const String folder = 'assets/pages/official';

  static String asset(int number) =>
      '$folder/${number.toString().padLeft(3, '0')}.webp';

  static Future<OfficialPages> load(AssetBundle bundle) async {
    final String raw;
    try {
      raw = await bundle.loadString('$folder/index.json', cache: false);
    } on FlutterError {
      return const OfficialPages.none();
    }
    return OfficialPages(parseIndex(raw));
  }

  static List<PageImage> parseIndex(String raw) {
    final pages = [
      for (final p in (jsonDecode(raw) as Map)['pages'] as List)
        PageImage(
          width: (p as Map)['width'] as int,
          height: p['height'] as int,
          marks: [
            for (final m in p['marks'] as List)
              (
                x: ((m as List)[0] as num).toDouble(),
                y: (m[1] as num).toDouble(),
              ),
          ],
        ),
    ];
    if (pages.length != kMushafPageCount) {
      throw const FormatException('the index must list every page');
    }
    return pages;
  }
}
