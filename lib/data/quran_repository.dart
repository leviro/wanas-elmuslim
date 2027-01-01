import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../core/arabic_search.dart';
import 'quran_models.dart';

export 'quran_models.dart';

typedef _Letters = ({
String text,
List<int> starts,
List<({int surah, int ayah, int index})> words,
Map<(int, int), int> counts,
});

/// Read access to the bundled mushaf.

class QuranRepository {
  QuranRepository(this._db);

  final Database _db;
  List<Surah>? _surahs;
  List<JuzStart>? _juz;
  Map<int, int>? _pageStartSurahs;
  static const _pageCacheLimit = 32;
  final Map<int, MushafPage> _pages = {};
  final Map<int, Future<MushafPage>> _pendingPages = {};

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

  /// Small index for the slider: the first surah on every printed page.
  /// No page text or images are loaded to build this index.
  Future<Map<int, int>> pageStartSurahs() async =>
      _pageStartSurahs ??= Map<int, int>.unmodifiable({
        for (final row in await _db.rawQuery(
          'SELECT page, MIN(surah) AS surah FROM ayat GROUP BY page',
        ))
          (row['page'] as int): row['surah'] as int,
      });

  /// Page [number] in 1..[kMushafPageCount].
  Future<MushafPage> page(int number) async {
    final cached = _pages.remove(number);
    if (cached != null) {
      _pages[number] = cached;
      return cached;
    }
    // A viewport and a reading-position save may request the same page.
    return _pendingPages.putIfAbsent(number, () {
      return _readPage(number).whenComplete(() {
        _pendingPages.remove(number);
      });
    });
  }

  Future<MushafPage> _readPage(int number) async {
    final rows = await _db.rawQuery(
      'SELECT line, kind, surah, words FROM lines WHERE page = ? ORDER BY line',
      [number],
    );
    if (rows.isEmpty) throw RangeError.range(number, 1, kMushafPageCount);
    final metadata = await _db.rawQuery(
      'SELECT juz, hizb_quarter FROM ayat '
          'WHERE page = ? ORDER BY surah, ayah LIMIT 1',
      [number],
    );
    final page = MushafPage(
      number: number,
      juz: metadata.first['juz'] as int,
      hizbQuarter: metadata.first['hizb_quarter'] as int,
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
    _pages[number] = page;
    while (_pages.length > _pageCacheLimit) {
      _pages.remove(_pages.keys.first);
    }
    return page;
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

  /// The ayahs of one surah, printed page or juz, or of the whole Quran, in
  /// order. An ayah that runs over two pages belongs to the one it starts on.
  Future<List<AyahRef>> ayahs({int? surah, int? page, int? juz}) async {
    final (column, value) = surah != null
        ? ('surah', surah)
        : page != null
        ? ('page', page)
        : juz != null
        ? ('juz', juz)
        : (null, null);
    final rows = await _db.rawQuery(
      'SELECT surah, ayah FROM ayat '
          '${column == null ? '' : 'WHERE $column = ? '}ORDER BY surah, ayah',
      [?value],
    );
    return [for (final r in rows) AyahRef(r['surah'] as int, r['ayah'] as int)];
  }

  Future<int> juzOf(AyahRef ref) async {
    final rows = await _db.rawQuery(
      'SELECT juz FROM ayat WHERE surah = ? AND ayah = ?',
      [ref.surah, ref.ayah],
    );
    return rows.isEmpty ? 1 : rows.first['juz'] as int;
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

  /// The short commentary (التفسير الميسر) on [ref].
  Future<String> tafsir(AyahRef ref) async {
    final rows = await _db.rawQuery(
      'SELECT text FROM tafsir WHERE surah = ? AND ayah = ?',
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

  final Map<String, Future<List<MushafWord>?>> _quotes = {};
  Future<_Letters>? _letters;

  /// The mushaf words of [quote], a quotation from the Quran in everyday
  /// spelling, or null when it is not found letter for letter. Marks, alefs and
  /// hamzas are ignored, since the two scripts write them differently. The same
  /// future is returned for the same quote.
  Future<List<MushafWord>?> quoted(String quote) =>
      _quotes[quote] ??= _find(quote);

  /// Alef and every hamza seat are dropped: the two spellings put them apart.
  static String _bareLetters(String word) => normalizeArabicForSearch(
    word,
  ).replaceAll(RegExp('[^\u0621-\u064A]|[\u0621\u0624\u0626\u0627]'), '');

  /// The whole Quran as one run of bare letters, and where each word starts.
  Future<_Letters> _quranLetters() async {
    final rows = await _db.rawQuery(
      'SELECT surah, ayah, search FROM ayat ORDER BY surah, ayah',
    );
    final text = StringBuffer();
    final starts = <int>[];
    final words = <({int surah, int ayah, int index})>[];
    final counts = <(int, int), int>{};
    for (final r in rows) {
      final surah = r['surah'] as int, ayah = r['ayah'] as int;
      final parts = (r['search'] as String).split(' ');
      counts[(surah, ayah)] = parts.length;
      for (var i = 0; i < parts.length; i++) {
        starts.add(text.length);
        words.add((surah: surah, ayah: ayah, index: i));
        text.write(_bareLetters(parts[i]));
      }
    }
    starts.add(text.length);
    return (
    text: text.toString(),
    starts: starts,
    words: words,
    counts: counts,
    );
  }

  Future<List<MushafWord>?> _find(String quote) async {
    final needle = quote.split(RegExp(r'\s+')).map(_bareLetters).join();
    if (needle.isEmpty) return null;
    final quran = await (_letters ??= _quranLetters());
    // Only a match that starts and ends on whole words counts.
    int? wordAt(int offset) {
      var low = 0, high = quran.starts.length - 1;
      while (low <= high) {
        final mid = (low + high) >> 1;
        if (quran.starts[mid] == offset) return mid;
        quran.starts[mid] < offset ? low = mid + 1 : high = mid - 1;
      }
      return null;
    }

    var at = quran.text.indexOf(needle);
    while (at >= 0) {
      final first = wordAt(at), end = wordAt(at + needle.length);
      if (first != null && end != null) {
        return _wordsOf(quran, quran.words.sublist(first, end));
      }
      at = quran.text.indexOf(needle, at + 1);
    }
    return null;
  }

  /// The mushaf's words for a run of search words, with the ayah medallions of
  /// the ayat it finishes.
  Future<List<MushafWord>?> _wordsOf(
      _Letters quran,
      List<({int surah, int ayah, int index})> run,
      ) async {
    final found = <MushafWord>[];
    var start = 0;
    while (start < run.length) {
      final (:surah, :ayah, index: from) = run[start];
      var next = start;
      while (next < run.length &&
          run[next].surah == surah &&
          run[next].ayah == ayah) {
        next++;
      }
      final to = run[next - 1].index;
      final number = await pageOf(AyahRef(surah, ayah));
      final all = [
        for (final line in (await page(number)).lines)
          if (line.kind == MushafLineKind.ayah)
            for (final word in line.words)
              if (word.surah == surah && word.ayah == ayah) word,
      ];
      final words = [
        for (final w in all)
          if (!w.isAyahEnd) w,
      ];
      // A few words are split differently by the two scripts, so a part of an
      // ayah is counted from whichever end it touches.
      final count = quran.counts[(surah, ayah)]!;
      if (from == 0 && to == count - 1) {
        found.addAll(words);
      } else if (from == 0 || words.length == count) {
        found.addAll(words.sublist(from, to + 1));
      } else if (to == count - 1) {
        found.addAll(words.sublist(words.length - (count - from)));
      } else {
        return null;
      }
      if (to == count - 1) found.addAll(all.where((w) => w.isAyahEnd));
      start = next;
    }
    return found;
  }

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