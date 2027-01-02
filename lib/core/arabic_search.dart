/// Derived search-index normalization ONLY.
///
/// NEVER use this function to transform Quran verses, hadith, or adhkar for
/// display, copying, or sharing. Canonical religious text must always be
/// rendered byte-for-byte from the verified source store.
///
/// Mirrors `normalize_arabic_for_search` in `tools/content/import_quran.py`.
String normalizeArabicForSearch(String input) {
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    // Strip diacritics (U+064B..U+065F), superscript alef (U+0670),
    // Quranic annotation marks (U+06D6..U+06ED), tatweel (U+0640), and the
    // open tanween (U+08F0..U+08F2).
    if ((rune >= 0x064B && rune <= 0x065F) ||
        rune == 0x0670 ||
        (rune >= 0x06D6 && rune <= 0x06ED) ||
        rune == 0x0640 ||
        (rune >= 0x08F0 && rune <= 0x08F2)) {
      continue;
    }
    switch (rune) {
      case 0x0622: // آ -> ا
      case 0x0623: // أ -> ا
      case 0x0625: // إ -> ا
      case 0x0671: // ٱ -> ا
        buffer.writeCharCode(0x0627);
      case 0x0629: // ة -> ه
        buffer.writeCharCode(0x0647);
      case 0x0649: // ى -> ي
        buffer.writeCharCode(0x064A);
      default:
        buffer.writeCharCode(rune);
    }
  }
  return buffer.toString().trim().replaceAll(RegExp(r'\s+'), ' ');
}
