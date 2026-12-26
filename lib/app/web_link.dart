/// Links to the app's screens on the web, such as
/// `https://wanas-elmuslim.com/quran/2/255`. Anyone can send one, so only the
/// shapes listed here are read and everything else is ignored.
library;

import '../data/quran_models.dart';

const Set<String> kLinkHosts = {'wanas-elmuslim.com', 'www.wanas-elmuslim.com'};

/// Longer than any link of ours, with room for the tracking query that social
/// networks append.
const int kMaxLinkLength = 512;

const int _surahCount = 114;
const int _longestSurah = 286;

final RegExp _segment = RegExp(r'^[a-z0-9-]{1,32}$');
final RegExp _number = RegExp(r'^[1-9][0-9]{0,2}$');

/// The `openLink` form of [url], or null when it is not one of ours. The query
/// and the fragment are never read.
String? linkFromWeb(String url) {
  if (url.length > kMaxLinkLength) return null;
  final uri = Uri.tryParse(url);
  if (uri == null ||
      uri.scheme != 'https' ||
      !kLinkHosts.contains(uri.host) ||
      uri.userInfo.isNotEmpty ||
      uri.port != 443) {
    return null;
  }
  final List<String> path;
  try {
    path = [...uri.pathSegments];
  } on FormatException {
    // Percent escapes that do not decode.
    return null;
  }
  if (path.isNotEmpty && path.last.isEmpty) path.removeLast();
  if (path.length > 3 || !path.every(_segment.hasMatch)) return null;

  return switch (path) {
    ['quran'] => 'quran',
    ['quran', 'page', final page] => _numbered(
      'quran:page',
      _within(page, kMushafPageCount),
    ),
    ['quran', final surah] => _numbered('quran', _within(surah, _surahCount)),
    // Whether that surah has this many ayahs is checked against the mushaf.
    ['quran', final surah, final ayah] => switch ((
      _within(surah, _surahCount),
      _within(ayah, _longestSurah),
    )) {
      (final int s, final int a) => 'quran:$s:$a',
      _ => null,
    },
    ['adhkar'] => 'adhkar',
    // A section by its number, or by name for those that have one.
    ['adhkar', final section] => 'adhkar:${section.replaceAll('-', '_')}',
    ['prayer'] => 'prayer',
    ['tasbih'] => 'tasbih',
    ['tasks'] => 'tasks',
    ['calendar'] => 'calendar',
    _ => null,
  };
}

/// [text] as a plain number in 1..[max].
int? _within(String text, int max) {
  if (!_number.hasMatch(text)) return null;
  final n = int.parse(text);
  return n <= max ? n : null;
}

String? _numbered(String prefix, int? n) => n == null ? null : '$prefix:$n';
