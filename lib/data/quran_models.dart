/// Value types for the bundled mushaf. All text is stored and shown exactly as
/// imported; nothing here rewrites it.
library;

const int kMushafPageCount = 604;

/// Colour families of the tajweed overlay. The mapping from source rule names
/// lives in `tools/content/import_content.py`.
enum TajweedGroup {
  madd('m', 'المد اللازم والواجب'),
  heavy('h', 'التفخيم والقلقلة'),
  ghunnah('g', 'الغنة والإخفاء'),
  natural('n', 'المد الطبيعي (الألف الخنجرية)'),
  silent('s', 'حرف لا يُنطق');

  const TajweedGroup(this.code, this.arabicName);

  final String code;
  final String arabicName;

  static TajweedGroup fromCode(String code) =>
      values.firstWhere((g) => g.code == code);
}

class TajweedSpan {
  const TajweedSpan(this.start, this.end, this.group);

  /// UTF-16 offsets into [MushafWord.text].
  final int start;
  final int end;
  final TajweedGroup group;
}

class MushafWord {
  const MushafWord({
    required this.surah,
    required this.ayah,
    required this.isAyahEnd,
    required this.text,
    this.spans = const [],
  });

  final int surah;
  final int ayah;

  /// True for the ayah-number medallion that closes an ayah.
  final bool isAyahEnd;
  final String text;
  final List<TajweedSpan> spans;
}

enum MushafLineKind { ayah, surahName, basmala }

class MushafLine {
  const MushafLine({
    required this.number,
    required this.kind,
    required this.surah,
    this.words = const [],
  });

  /// 1-based line on the page.
  final int number;
  final MushafLineKind kind;

  /// The surah this line belongs to (for headers, the surah being opened).
  final int surah;

  /// Empty for surah-name lines.
  final List<MushafWord> words;
}

class MushafPage {
  const MushafPage({
    required this.number,
    required this.juz,
    required this.hizbQuarter,
    required this.lines,
  });

  final int number;
  final int juz;

  /// The Quran-wide quarter index (1–240).
  final int hizbQuarter;

  /// Hizb number (1–60).
  int get hizb => ((hizbQuarter - 1) ~/ 4) + 1;

  /// Position within the hizb (0–3).
  int get quarter => (hizbQuarter - 1) % 4;

  /// Every line of the page in order: 15, except pages 1 and 2 which have 8.
  final List<MushafLine> lines;
}

class Surah {
  const Surah({
    required this.number,
    required this.name,
    required this.ayahCount,
    required this.startPage,
    required this.isMeccan,
  });

  final int number;

  /// Arabic name without the word "سورة".
  final String name;
  final int ayahCount;
  final int startPage;
  final bool isMeccan;
}

class AyahRef {
  const AyahRef(this.surah, this.ayah);

  final int surah;
  final int ayah;

  @override
  bool operator ==(Object other) =>
      other is AyahRef && other.surah == surah && other.ayah == ayah;

  @override
  int get hashCode => Object.hash(surah, ayah);

  @override
  String toString() => '$surah:$ayah';
}

class JuzStart {
  const JuzStart(this.number, this.page, this.ayah);

  final int number;
  final int page;
  final AyahRef ayah;
}

class QuranSearchHit {
  const QuranSearchHit({
    required this.ayah,
    required this.page,
    required this.text,
  });

  final AyahRef ayah;
  final int page;

  /// Uthmani text of the whole ayah.
  final String text;
}

/// Number of saved reading position slots.
const int kReadingMarkerSlots = 3;

/// One saved reading position slot, separate from ayah bookmarks.
class ReadingMarker {
  const ReadingMarker({
    required this.slot,
    required this.page,
    required this.surahName,
    this.surah,
  });

  /// 0-based slot index (`0 .. kReadingMarkerSlots - 1`).
  final int slot;

  /// Printed mushaf page (`1 .. kMushafPageCount`).
  final int page;

  /// Surah number (`1 .. 114`) when known.
  final int? surah;

  /// Surah name without the word "سورة", may be empty if recovered from
  /// partial data.
  final String surahName;

  @override
  bool operator ==(Object other) =>
      other is ReadingMarker &&
      other.slot == slot &&
      other.page == page &&
      other.surah == surah &&
      other.surahName == surahName;

  @override
  int get hashCode => Object.hash(slot, page, surah, surahName);
}
