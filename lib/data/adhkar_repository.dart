import 'dart:convert';

import 'package:sqflite/sqflite.dart';

/// A report from one of the two Sahihs, with where it is from.
typedef Hadith = ({String book, int number, String chapter, String text});

/// One of the names of Allah. [disputed] marks those some scholars do not find
/// in the Quran or the Sunnah.
typedef DivineName = ({int number, String name, String meaning, bool disputed});

/// One of al-Nawawi's Forty with its explanation.
typedef FortyHadith = ({
  int number,
  String title,
  String text,
  String explanation,
  List<String> hints,
  String grade,
  String attribution,
});

class AdhkarCategory {
  const AdhkarCategory({
    required this.id,
    required this.title,
    required this.seed,
    required this.itemCount,
  });

  final int id;
  final String title;

  /// One of `morning`, `evening`, `before_sleep`, `on_waking`, `after_prayer`,
  /// `virtues`, `salawat`, or null.
  final String? seed;
  final int itemCount;
}

class DhikrItem {
  const DhikrItem({
    required this.id,
    required this.categoryId,
    required this.position,
    required this.text,
    required this.count,
  });

  /// Stable key, `rn0x:<category>:<position>`.
  final String id;
  final int categoryId;
  final int position;
  final String text;

  /// Repetition count as stated by the source.
  final int count;
}

class TaharaHadith {
  const TaharaHadith({
    required this.topic,
    required this.title,
    required this.text,
    required this.explanation,
    required this.grade,
    required this.attribution,
  });

  /// `ghusl`, `causes`, `manners`, `men` or `women`.
  final String topic;
  final String title;
  final String text;
  final String explanation;
  final String grade;
  final String attribution;
}

class AdhkarRepository {
  AdhkarRepository(this._db);

  final Database _db;
  List<AdhkarCategory>? _categories;

  Future<List<AdhkarCategory>> categories() async => _categories ??= [
    for (final r in await _db.rawQuery(
      'SELECT c.id, c.title, c.seed, COUNT(i.id) AS n '
      'FROM adhkar_categories c JOIN adhkar_items i ON i.category_id = c.id '
      // The evening set is listed right after the morning one.
      "GROUP BY c.id ORDER BY CASE c.seed WHEN 'evening' THEN 1 ELSE c.id END, c.id",
    ))
      AdhkarCategory(
        id: r['id'] as int,
        title: r['title'] as String,
        seed: r['seed'] as String?,
        itemCount: r['n'] as int,
      ),
  ];

  /// The ahadith on purification, by topic, in reading order.
  Future<List<TaharaHadith>> tahara() async => [
    for (final r in await _db.rawQuery(
      'SELECT * FROM tahara ORDER BY position',
    ))
      TaharaHadith(
        topic: r['topic'] as String,
        title: r['title'] as String,
        text: r['text'] as String,
        explanation: r['explanation'] as String,
        grade: r['grade'] as String,
        attribution: r['attribution'] as String,
      ),
  ];

  /// The ninety-nine names, in the order of the narration that lists them.
  Future<List<DivineName>> names() async => [
    for (final r in await _db.rawQuery('SELECT * FROM names ORDER BY number'))
      (
        number: r['number'] as int,
        name: r['name'] as String,
        meaning: r['meaning'] as String,
        disputed: r['disputed'] == 1,
      ),
  ];

  /// Al-Nawawi's Forty, in his order.
  Future<List<FortyHadith>> forty() async => [
    for (final r in await _db.rawQuery('SELECT * FROM nawawi ORDER BY number'))
      (
        number: r['number'] as int,
        title: r['title'] as String,
        text: r['text'] as String,
        explanation: r['explanation'] as String,
        hints: (jsonDecode(r['hints'] as String) as List).cast<String>(),
        grade: r['grade'] as String,
        attribution: r['attribution'] as String,
      ),
  ];

  /// The ahadith on [topic], `prayer` or `dhikr`, as the content database
  /// holds them.
  Future<List<Hadith>> hadiths(String topic) async => [
    for (final r in await _db.rawQuery(
      'SELECT book, number, chapter, text FROM hadiths WHERE topic = ? '
      'ORDER BY book, number',
      [topic],
    ))
      (
        book: r['book'] as String,
        number: r['number'] as int,
        chapter: r['chapter'] as String,
        text: r['text'] as String,
      ),
  ];

  Future<List<DhikrItem>> items(int categoryId) async => _items(
    await _db.rawQuery(
      'SELECT * FROM adhkar_items WHERE category_id = ? ORDER BY position',
      [categoryId],
    ),
  );

  Future<List<DhikrItem>> itemsByIds(Iterable<String> ids) async {
    if (ids.isEmpty) return const [];
    final list = ids.toList();
    final marks = List.filled(list.length, '?').join(',');
    return _items(
      await _db.rawQuery(
        'SELECT * FROM adhkar_items WHERE id IN ($marks) '
        'ORDER BY category_id, position',
        list,
      ),
    );
  }

  static List<DhikrItem> _items(List<Map<String, Object?>> rows) => [
    for (final r in rows)
      DhikrItem(
        id: r['id'] as String,
        categoryId: r['category_id'] as int,
        position: r['position'] as int,
        text: r['text'] as String,
        count: r['count'] as int,
      ),
  ];
}
