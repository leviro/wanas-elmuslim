import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../core/arabic_search.dart';
import 'quran_models.dart';

export 'quran_models.dart';

/// Read access to the bundled mushaf.
class QuranRepository {
  QuranRepository(this._db);

  final Database _db;
  List<Surah>? _surahs;
  List<JuzStart>? _juz;
  final Map<int, MushafPage> _pages = {};

  Future<List<Surah>> surahs() async => _surahs ??= [
    for (final r in await _db.rawQuery('SELECT * FROM surahs ORDER BY number'))
      Surah(
        number: r['number'] as int,
        name: _bare(r['name'] as String),
        ayahCount: r['ayah_count'] as int,
        startPage: r['start_page'] as int,
        isMeccan: r['is_meccan'] == 1,
      ),
  ];

  static String _bare(String name) => name.replaceFirst('سورة ', '');

  /// Page [number] in 1..[kMushafPageCount].
  Future<MushafPage> page(int number) async {
    final cached = _pages[number];
    if (cached != null) return cached;
    final rows = await _db.rawQuery(
      'SELECT line, kind, surah, words FROM lines WHERE page = ? ORDER BY line',
      [number],
    );
    if (rows.isEmpty) throw RangeError.range(number, 1, kMushafPageCount);
    final juz = await _db.rawQuery(
      'SELECT MIN(juz) AS juz FROM ayat WHERE page = ?',
      [number],
    );
    return _pages[number] = MushafPage(
      number: number,
      juz: juz.first['juz'] as int,
      lines: [
        for (final r in rows)
          MushafLine(
            number: r['line'] as int,
            kind: switch (r['kind']) {
              'surah' => MushafLineKind.surahName,
              'basmala' => MushafLineKind.basmala,
              _ => MushafLineKind.ayah,
            },
            surah: r['surah'] as int,
            words: _words(r['words'] as String),
          ),
      ],
    );
  }

  static List<MushafWord> _words(String encoded) => [
    for (final w in jsonDecode(encoded) as List)
      MushafWord(
        surah: (w as List)[0] as int,
        ayah: w[1] as int,
        isAyahEnd: w[2] == 1,
        text: w[3] as String,
        spans: [
          for (var i = 0; i < (w[4] as List).length; i += 3)
            TajweedSpan(
              (w[4] as List)[i] as int,
              (w[4] as List)[i + 1] as int,
              TajweedGroup.fromCode((w[4] as List)[i + 2] as String),
            ),
        ],
      ),
  ];

  Future<int> pageOf(AyahRef ref) async {
    final rows = await _db.rawQuery(
      'SELECT page FROM ayat WHERE surah = ? AND ayah = ?',
      [ref.surah, ref.ayah],
    );
    return rows.isEmpty ? 1 : rows.first['page'] as int;
  }

  Future<AyahRef> firstAyahOn(int page) async {
    final rows = await _db.rawQuery(
      'SELECT surah, ayah FROM ayat WHERE page = ? '
      'ORDER BY surah, ayah LIMIT 1',
      [page],
    );
    return AyahRef(rows.first['surah'] as int, rows.first['ayah'] as int);
  }

  /// Uthmani text of one ayah, for copying and listing.
  Future<String> ayahText(AyahRef ref) async {
    final rows = await _db.rawQuery(
      'SELECT text FROM ayat WHERE surah = ? AND ayah = ?',
      [ref.surah, ref.ayah],
    );
    return rows.first['text'] as String;
  }

  Future<List<JuzStart>> juzStarts() async => _juz ??= [
    for (final r in await _db.rawQuery(
      // One pass: the lowest (surah, ayah) of each juz.
      'SELECT juz, page, surah, ayah FROM ayat WHERE surah * 1000 + ayah IN '
      '(SELECT MIN(surah * 1000 + ayah) FROM ayat GROUP BY juz) ORDER BY juz',
    ))
      JuzStart(
        r['juz'] as int,
        r['page'] as int,
        AyahRef(r['surah'] as int, r['ayah'] as int),
      ),
  ];

  /// Ayat containing [query], matched on modern spelling without diacritics.
  Future<List<QuranSearchHit>> search(String query, {int limit = 100}) async {
    final needle = normalizeArabicForSearch(query);
    if (needle.isEmpty) return const [];
    final escaped = needle.replaceAllMapped(
      RegExp(r'[\\%_]'),
      (m) => '\\${m[0]}',
    );
    final rows = await _db.rawQuery(
      r"SELECT surah, ayah, page, text FROM ayat WHERE search LIKE ? ESCAPE '\' "
      'ORDER BY surah, ayah LIMIT ?',
      ['%$escaped%', limit],
    );
    return [
      for (final r in rows)
        QuranSearchHit(
          ayah: AyahRef(r['surah'] as int, r['ayah'] as int),
          page: r['page'] as int,
          text: r['text'] as String,
        ),
    ];
  }
}
