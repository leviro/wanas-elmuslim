import 'package:sqflite/sqflite.dart';

/// A report from one of the two Sahihs, with where it is from.
typedef Hadith = ({String book, int number, String chapter, String text});

class AdhkarCategory {
  const AdhkarCategory({
    required this.id,
    required this.title,
    required this.seed,
    required this.itemCount,
  });

  final int id;
  final String title;

  /// One of `morning_evening`, `before_sleep`, `on_waking`, `after_prayer`,
  /// or null.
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

class AdhkarRepository {
  AdhkarRepository(this._db);

  final Database _db;
  List<AdhkarCategory>? _categories;

  Future<List<AdhkarCategory>> categories() async => _categories ??= [
    for (final r in await _db.rawQuery(
      'SELECT c.id, c.title, c.seed, COUNT(i.id) AS n '
      'FROM adhkar_categories c JOIN adhkar_items i ON i.category_id = c.id '
      'GROUP BY c.id ORDER BY c.id',
    ))
      AdhkarCategory(
        id: r['id'] as int,
        title: r['title'] as String,
        seed: r['seed'] as String?,
        itemCount: r['n'] as int,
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
