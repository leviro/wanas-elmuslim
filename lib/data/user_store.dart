/// The user's own local state (ADR-0002, ADR-0004): no sync, no telemetry.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../core/dates.dart';
import 'quran_models.dart';

class Bookmark {
  const Bookmark(this.ayah, this.createdMs);

  final AyahRef ayah;
  final int createdMs;
}

class Wird {
  const Wird({
    required this.id,
    required this.label,
    required this.target,
    required this.done,
    this.period = WirdPeriod.day,
    this.unit = '',
  });

  final int id;
  final String label;

  /// Optional goal for one [period].
  final int? target;

  final WirdPeriod period;

  /// What is counted, for example صفحة. May be empty.
  final String unit;

  /// Count recorded in the period holding the requested day.
  final int done;
}

/// What was done in one past or running period of a wird.
typedef WirdRecord = ({DateTime start, int done});

class JourneyDay {
  const JourneyDay({
    required this.day,
    required this.pages,
    required this.adhkar,
    required this.wird,
  });

  final String day;

  /// Distinct mushaf pages opened that day.
  final int pages;
  final int adhkar;
  final int wird;
}

/// A remark the user records while reviewing the content.
class ReviewNote {
  const ReviewNote({
    required this.id,
    required this.ref,
    required this.text,
    required this.createdMs,
  });

  final int id;

  /// What the note is about, e.g. `quran 2:255` or `dhikr rn0x:1:2`.
  final String ref;
  final String text;
  final int createdMs;
}

/// A reminder the app scheduled, as the notification centre lists it.
class LoggedNotification {
  const LoggedNotification({
    required this.at,
    required this.title,
    required this.body,
    required this.payload,
  });

  final DateTime at;
  final String title;
  final String body;

  /// Where a tap leads, in the form `openLink` reads.
  final String payload;
}

class UnsupportedDatabaseVersionException implements Exception {
  const UnsupportedDatabaseVersionException({
    required this.databaseVersion,
    required this.supportedVersion,
  });

  final int databaseVersion;
  final int supportedVersion;

  @override
  String toString() =>
      'قاعدة البيانات من إصدار أحدث من التطبيق. '
      'يرجى تحديث التطبيق للوصول إلى بياناتك. '
      'لم يتم حذف بياناتك.';
}

/// Writable SQLite store. Notifies listeners after every change.
class UserStore extends ChangeNotifier {
  UserStore._(this._db, this._settings, this.recoveredFromCorruption);

  final Database _db;
  final Map<String, String> _settings;

  /// True when a damaged database was set aside and a new one created.
  final bool recoveredFromCorruption;

  /// Bumped only when a setting changes, so the theme can rebuild cheaply.
  final ValueNotifier<int> settingsRevision = ValueNotifier(0);

  static const int schemaVersion = 7;

  static const _tables = [
    'bookmarks',
    'resume',
    'wird_items',
    'wird_progress',
    'dhikr_counts',
    'dhikr_favorites',
    'journey_days',
    'read_pages',
    'app_settings',
    'notes',
    'checks',
    'notification_log',
    'prayer_answers',
  ];

  static const _coreSchema = [
    'CREATE TABLE IF NOT EXISTS bookmarks (surah INTEGER NOT NULL, '
        'ayah INTEGER NOT NULL, created_ms INTEGER NOT NULL, '
        'PRIMARY KEY (surah, ayah))',
    'CREATE TABLE IF NOT EXISTS resume (id INTEGER PRIMARY KEY CHECK (id = 1), '
        'surah INTEGER NOT NULL, ayah INTEGER NOT NULL, '
        'updated_ms INTEGER NOT NULL)',
    'CREATE TABLE IF NOT EXISTS wird_items (id INTEGER PRIMARY KEY '
        'AUTOINCREMENT, label TEXT NOT NULL, target INTEGER, '
        'created_ms INTEGER NOT NULL, '
        "period TEXT NOT NULL DEFAULT 'day', unit TEXT NOT NULL DEFAULT '')",
    'CREATE TABLE IF NOT EXISTS wird_progress (wird_id INTEGER NOT NULL, '
        'day TEXT NOT NULL, count INTEGER NOT NULL, PRIMARY KEY (wird_id, day))',
    'CREATE TABLE IF NOT EXISTS journey_days (day TEXT PRIMARY KEY, '
        'ayat_read INTEGER NOT NULL DEFAULT 0, '
        'adhkar_done INTEGER NOT NULL DEFAULT 0, '
        'wird_done INTEGER NOT NULL DEFAULT 0)',
    'CREATE TABLE IF NOT EXISTS app_settings (key TEXT PRIMARY KEY, '
        'value TEXT NOT NULL)',
    'CREATE TABLE IF NOT EXISTS dhikr_counts (dhikr_id TEXT NOT NULL, '
        'day TEXT NOT NULL, count INTEGER NOT NULL, PRIMARY KEY (dhikr_id, day))',
    'CREATE TABLE IF NOT EXISTS dhikr_favorites (dhikr_id TEXT PRIMARY KEY, '
        'created_ms INTEGER NOT NULL)',
    'CREATE TABLE IF NOT EXISTS read_pages (day TEXT NOT NULL, '
        'page INTEGER NOT NULL, PRIMARY KEY (day, page))',
    'CREATE TABLE IF NOT EXISTS notes (id INTEGER PRIMARY KEY AUTOINCREMENT, '
        'ref TEXT NOT NULL, text TEXT NOT NULL, created_ms INTEGER NOT NULL)',
    'CREATE TABLE IF NOT EXISTS checks (day TEXT NOT NULL, '
        'item TEXT NOT NULL, PRIMARY KEY (day, item))',
    'CREATE TABLE IF NOT EXISTS notification_log (id INTEGER PRIMARY KEY '
        'AUTOINCREMENT, at_ms INTEGER NOT NULL, title TEXT NOT NULL, '
        'body TEXT NOT NULL, payload TEXT NOT NULL)',
    'CREATE TABLE IF NOT EXISTS prayer_answers (day TEXT NOT NULL, '
        'prayer TEXT NOT NULL, place TEXT, obstacle TEXT, '
        'PRIMARY KEY (day, prayer))',
  ];

  static Future<void> _createSchema(Database db) async {
    for (final statement in _coreSchema) {
      await db.execute(statement);
    }
  }

  /// Carries older versions forward without losing what the user saved.
  static Future<void> _upgrade(Database db, int from, int to) async {
    await _createSchema(db);
    final columns = {
      for (final c in await db.rawQuery('PRAGMA table_info(wird_items)'))
        c['name'],
    };
    if (!columns.contains('period')) {
      await db.execute(
        "ALTER TABLE wird_items ADD COLUMN period TEXT NOT NULL DEFAULT 'day'",
      );
      await db.execute(
        "ALTER TABLE wird_items ADD COLUMN unit TEXT NOT NULL DEFAULT ''",
      );
    }
    Future<bool> exists(String table) async => (await db.rawQuery(
      "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?",
      [table],
    )).isNotEmpty;

    if (await exists('favorites')) {
      await db.execute(
        'INSERT OR IGNORE INTO dhikr_favorites (dhikr_id, created_ms) '
        'SELECT item_key, created_ms FROM favorites',
      );
      await db.execute('DROP TABLE favorites');
    }
    if (await exists('counter_state')) {
      await db.execute(
        'INSERT OR IGNORE INTO dhikr_counts (dhikr_id, day, count) '
        'SELECT item_key, day, count FROM counter_state',
      );
      await db.execute('DROP TABLE counter_state');
    }
    if (await exists('error_reports')) {
      await db.execute(
        'INSERT INTO notes (ref, text, created_ms) '
        "SELECT COALESCE(content_key, ''), details, created_ms "
        'FROM error_reports',
      );
      await db.execute('DROP TABLE error_reports');
    }
  }

  /// Opens the store at [path].
  ///
  /// Only a damaged file is set aside and replaced. Any other failure (no
  /// space, permissions) is rethrown so the user's data is left untouched.
  static Future<UserStore> open(String path, {DatabaseFactory? factory}) async {
    final db = factory ?? databaseFactory;
    Future<Database> openIt() => db.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onCreate: (d, _) => _createSchema(d),
        onUpgrade: _upgrade,
        onDowngrade: (db, oldVersion, newVersion) async {
          throw UnsupportedDatabaseVersionException(
            databaseVersion: oldVersion,
            supportedVersion: newVersion,
          );
        },
      ),
    );

    Database? opened;
    var damaged = false;
    try {
      opened = await openIt();
      final check = await opened.rawQuery('PRAGMA quick_check');
      damaged = check.first.values.first != 'ok';
    } on DatabaseException catch (e) {
      // SQLITE_CORRUPT and SQLITE_NOTADB.
      final code = (e.getResultCode() ?? 0) & 0xff;
      if (code != 11 && code != 26) rethrow;
      damaged = true;
    }
    if (damaged) {
      await opened?.close();
      final file = File(path);
      if (await file.exists()) {
        await file.rename(
          '$path.corrupt.${DateTime.now().millisecondsSinceEpoch}',
        );
      }
      opened = await openIt();
    }

    final database = opened!;
    final settings = {
      for (final r in await database.query('app_settings'))
        r['key'] as String: r['value'] as String,
    };
    return UserStore._(database, settings, damaged);
  }

  static int get _now => DateTime.now().millisecondsSinceEpoch;

  // --- settings -------------------------------------------------------------

  String? setting(String key) => _settings[key];

  Future<void> setSetting(String key, String value) async {
    if (_settings[key] == value) return;
    _settings[key] = value;
    settingsRevision.value++;
    notifyListeners();
    await _db.insert('app_settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // --- notification centre ----------------------------------------------------

  static const _seenKey = 'notifications_seen_ms';
  static const _logDays = 14;

  /// Replaces what is still to come with [plan] and drops entries older than
  /// two weeks. Entries whose time has passed stay as the history.
  Future<void> logPlan(Iterable<LoggedNotification> plan, DateTime now) async {
    final cutoff = now.subtract(const Duration(days: _logDays));
    await _db.transaction((txn) async {
      await txn.delete(
        'notification_log',
        where: 'at_ms > ? OR at_ms < ?',
        whereArgs: [now.millisecondsSinceEpoch, cutoff.millisecondsSinceEpoch],
      );
      final batch = txn.batch();
      for (final n in plan) {
        if (!n.at.isAfter(now)) continue;
        batch.insert('notification_log', {
          'at_ms': n.at.millisecondsSinceEpoch,
          'title': n.title,
          'body': n.body,
          'payload': n.payload,
        });
      }
      await batch.commit(noResult: true);
    });
    notifyListeners();
  }

  /// Reminders whose time has passed, newest first.
  Future<List<LoggedNotification>> deliveredNotifications(DateTime now) =>
      _logged('at_ms <= ?', [now.millisecondsSinceEpoch], 'at_ms DESC');

  /// Reminders due in the next [within], soonest first.
  Future<List<LoggedNotification>> upcomingNotifications(
    DateTime now, {
    Duration within = const Duration(hours: 24),
  }) => _logged('at_ms > ? AND at_ms <= ?', [
    now.millisecondsSinceEpoch,
    now.add(within).millisecondsSinceEpoch,
  ], 'at_ms');

  Future<List<LoggedNotification>> _logged(
    String where,
    List<Object> args,
    String orderBy,
  ) async => [
    for (final r in await _db.query(
      'notification_log',
      where: where,
      whereArgs: args,
      orderBy: orderBy,
    ))
      LoggedNotification(
        at: DateTime.fromMillisecondsSinceEpoch(r['at_ms'] as int),
        title: r['title'] as String,
        body: r['body'] as String,
        payload: r['payload'] as String,
      ),
  ];

  /// When the notification centre was last opened.
  DateTime get notificationsSeenAt => DateTime.fromMillisecondsSinceEpoch(
    int.tryParse(_settings[_seenKey] ?? '') ?? 0,
  );

  Future<int> unreadNotifications(DateTime now) async =>
      (await deliveredNotifications(
        now,
      )).where((n) => n.at.isAfter(notificationsSeenAt)).length;

  /// A read marker, so it does not count as a settings change.
  Future<void> markNotificationsSeen(DateTime now) async {
    final value = '${now.millisecondsSinceEpoch}';
    _settings[_seenKey] = value;
    notifyListeners();
    await _db.insert('app_settings', {
      'key': _seenKey,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // --- Quran ----------------------------------------------------------------

  Future<List<Bookmark>> bookmarks() async => [
    for (final r in await _db.query('bookmarks', orderBy: 'surah, ayah'))
      Bookmark(
        AyahRef(r['surah'] as int, r['ayah'] as int),
        r['created_ms'] as int,
      ),
  ];

  /// Returns true when the ayah is bookmarked after the call.
  Future<bool> toggleBookmark(AyahRef ref) async {
    final added = await _db.transaction((txn) async {
      final removed = await txn.delete(
        'bookmarks',
        where: 'surah = ? AND ayah = ?',
        whereArgs: [ref.surah, ref.ayah],
      );
      if (removed > 0) return false;
      await txn.insert('bookmarks', {
        'surah': ref.surah,
        'ayah': ref.ayah,
        'created_ms': _now,
      });
      return true;
    });
    notifyListeners();
    return added;
  }

  /// Where reading stopped.
  Future<AyahRef?> lastRead() async {
    final rows = await _db.query('resume', where: 'id = 1');
    if (rows.isEmpty) return null;
    return AyahRef(rows.first['surah'] as int, rows.first['ayah'] as int);
  }

  /// Saves the reading position and counts [page] as read on [day].
  Future<void> recordReading(AyahRef at, int page, DateTime day) async {
    await _db.transaction((txn) async {
      await txn.insert('resume', {
        'id': 1,
        'surah': at.surah,
        'ayah': at.ayah,
        'updated_ms': _now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.insert('read_pages', {
        'day': formatLocalDay(day),
        'page': page,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    });
    notifyListeners();
  }

  /// Distinct mushaf pages opened from [from] through [to].
  Future<int> pagesReadBetween(DateTime from, DateTime to) async =>
      Sqflite.firstIntValue(
        await _db.rawQuery(
          'SELECT COUNT(DISTINCT page) FROM read_pages '
          'WHERE day BETWEEN ? AND ?',
          [formatLocalDay(from), formatLocalDay(to)],
        ),
      )!;

  // --- daily checklist ------------------------------------------------------

  Future<Set<String>> checkedItems(DateTime day) async => {
    for (final r in await _db.query(
      'checks',
      where: 'day = ?',
      whereArgs: [formatLocalDay(day)],
    ))
      r['item'] as String,
  };

  /// Every item ever ticked whose id starts with [prefix], those of deleted
  /// tasks too.
  Future<Set<String>> checkedIds(String prefix) async => {
    for (final r in await _db.rawQuery(
      'SELECT DISTINCT item FROM checks WHERE item LIKE ?',
      ['$prefix%'],
    ))
      r['item'] as String,
  };

  Future<void> setChecked(String item, DateTime day, bool on) async {
    final row = {'day': formatLocalDay(day), 'item': item};
    if (on) {
      await _db.insert(
        'checks',
        row,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    } else {
      await _db.delete(
        'checks',
        where: 'day = ? AND item = ?',
        whereArgs: [row['day'], item],
      );
    }
    notifyListeners();
  }

  /// On how many days [item] was ticked from [from] (`yyyy-mm-dd`, empty for
  /// ever) up to, not including, [before].
  Future<int> checkedDays(
    String item, {
    required String from,
    required DateTime before,
  }) async => Sqflite.firstIntValue(
    await _db.rawQuery(
      'SELECT COUNT(*) FROM checks WHERE item = ? AND day >= ? AND day < ?',
      [item, from, formatLocalDay(before)],
    ),
  )!;

  /// Tells the screens to read again, after the home screen widget wrote to
  /// the database itself.
  void refresh() => notifyListeners();

  /// Distinct mushaf pages opened on [day].
  Future<int> pagesReadOn(DateTime day) async => Sqflite.firstIntValue(
    await _db.rawQuery('SELECT COUNT(*) FROM read_pages WHERE day = ?', [
      formatLocalDay(day),
    ]),
  )!;

  /// What was ticked on each day since [from], by the day's `yyyy-mm-dd`.
  /// What the user said about [prayer] on [day]: where, and what got in the way.
  Future<(String?, String?)?> prayerAnswer(DateTime day, String prayer) async {
    final rows = await _db.query(
      'prayer_answers',
      where: 'day = ? AND prayer = ?',
      whereArgs: [formatLocalDay(day), prayer],
    );
    return rows.isEmpty
        ? null
        : (rows.first['place'] as String?, rows.first['obstacle'] as String?);
  }

  Future<void> setPrayerAnswer(
    DateTime day,
    String prayer,
    String? place,
    String? obstacle,
  ) async {
    await _db.insert('prayer_answers', {
      'day': formatLocalDay(day),
      'prayer': prayer,
      'place': place,
      'obstacle': obstacle,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    notifyListeners();
  }

  /// Prayers said to be prayed in the mosque since [from].
  Future<int> mosquePrayers(DateTime from) async {
    final rows = await _db.rawQuery(
      "SELECT COUNT(*) AS n FROM prayer_answers WHERE place = 'mosque' "
      'AND day >= ?',
      [formatLocalDay(from)],
    );
    return rows.first['n'] as int;
  }

  Future<Map<String, Set<String>>> checkHistory(DateTime from) async {
    final days = <String, Set<String>>{};
    for (final r in await _db.query(
      'checks',
      where: 'day >= ?',
      whereArgs: [formatLocalDay(from)],
    )) {
      (days[r['day'] as String] ??= {}).add(r['item'] as String);
    }
    return days;
  }

  // --- wird -----------------------------------------------------------------

  /// Every wird with what was done in its period up to [day].
  Future<List<Wird>> wirds(DateTime day) async => [
    for (final r in await _db.query('wird_items', orderBy: 'id'))
      await _wirdFrom(r, day),
  ];

  /// One wird, or null when it was deleted.
  Future<Wird?> wird(int id, DateTime day) async {
    final rows = await _db.query(
      'wird_items',
      where: 'id = ?',
      whereArgs: [id],
    );
    return rows.isEmpty ? null : _wirdFrom(rows.first, day);
  }

  Future<Wird> _wirdFrom(Map<String, Object?> r, DateTime day) async {
    final period = WirdPeriod.values.asNameMap()[r['period']] ?? WirdPeriod.day;
    final sum = await _db.rawQuery(
      'SELECT COALESCE(SUM(count), 0) AS done FROM wird_progress '
      'WHERE wird_id = ? AND day BETWEEN ? AND ?',
      [r['id'], formatLocalDay(period.start(day)), formatLocalDay(day)],
    );
    return Wird(
      id: r['id'] as int,
      label: r['label'] as String,
      target: r['target'] as int?,
      period: period,
      unit: r['unit'] as String,
      done: sum.first['done'] as int,
    );
  }

  Future<void> addWird(
    String label,
    int? target, {
    WirdPeriod period = WirdPeriod.day,
    String unit = '',
  }) async {
    await _db.insert('wird_items', {
      'label': label,
      'target': target,
      'period': period.name,
      'unit': unit,
      'created_ms': _now,
    });
    notifyListeners();
  }

  Future<void> updateWird(
    int id, {
    required String label,
    required int? target,
    required WirdPeriod period,
    required String unit,
  }) async {
    await _db.update(
      'wird_items',
      {'label': label, 'target': target, 'period': period.name, 'unit': unit},
      where: 'id = ?',
      whereArgs: [id],
    );
    notifyListeners();
  }

  Future<void> tickWird(int id, DateTime day) => addWirdProgress(id, day, 1);

  /// Adds [amount] to what was done on [day]. A negative amount takes back
  /// what was entered that day and stops at zero.
  Future<void> addWirdProgress(int id, DateTime day, int amount) async {
    final key = formatLocalDay(day);
    await _db.transaction((txn) async {
      final rows = await txn.query(
        'wird_progress',
        where: 'wird_id = ? AND day = ?',
        whereArgs: [id, key],
      );
      final current = rows.isEmpty ? 0 : rows.first['count'] as int;
      final next = current + amount < 0 ? 0 : current + amount;
      if (next == current) return;
      await txn.insert('wird_progress', {
        'wird_id': id,
        'day': key,
        'count': next,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      // The journey counts the times something was recorded.
      if (amount > 0) await _bump(txn, key, 'wird_done');
    });
    notifyListeners();
  }

  /// The last [periods] periods of a wird, the running one first.
  Future<List<WirdRecord>> wirdHistory(
    int id,
    WirdPeriod period,
    DateTime day, {
    int periods = 8,
  }) async {
    final starts = [period.start(day)];
    while (starts.length < periods) {
      starts.add(period.previous(starts.last));
    }
    final done = List.filled(periods, 0);
    final rows = await _db.query(
      'wird_progress',
      where: 'wird_id = ? AND day BETWEEN ? AND ?',
      whereArgs: [id, formatLocalDay(starts.last), formatLocalDay(day)],
    );
    for (final r in rows) {
      final date = r['day'] as String;
      final index = starts.indexWhere(
        (s) => date.compareTo(formatLocalDay(s)) >= 0,
      );
      done[index] += r['count'] as int;
    }
    return [
      for (var i = 0; i < periods; i++) (start: starts[i], done: done[i]),
    ];
  }

  Future<void> deleteWird(int id) async {
    await _db.transaction((txn) async {
      await txn.delete('wird_progress', where: 'wird_id = ?', whereArgs: [id]);
      await txn.delete('wird_items', where: 'id = ?', whereArgs: [id]);
    });
    notifyListeners();
  }

  static Future<void> _bump(
    Transaction txn,
    String day,
    String column, {
    int amount = 1,
  }) async {
    await txn.rawInsert(
      'INSERT OR IGNORE INTO journey_days (day, $column) VALUES (?, 0)',
      [day],
    );
    await txn.rawUpdate(
      'UPDATE journey_days SET $column = $column + ? WHERE day = ?',
      [amount, day],
    );
  }

  // --- adhkar ---------------------------------------------------------------

  /// Dhikr id -> repetitions counted on [day].
  Future<Map<String, int>> dhikrCounts(DateTime day) async => {
    for (final r in await _db.query(
      'dhikr_counts',
      where: 'day = ?',
      whereArgs: [formatLocalDay(day)],
    ))
      r['dhikr_id'] as String: r['count'] as int,
  };

  /// Repetitions of [id] counted from [from] through [to].
  /// Everything ever counted on the sebha, whatever the phrase.
  Future<int> sebhaTotal() async => Sqflite.firstIntValue(
    await _db.rawQuery(
      "SELECT COALESCE(SUM(count), 0) FROM dhikr_counts "
      "WHERE dhikr_id = 'tasbih' OR dhikr_id LIKE 'tasbih:%'",
    ),
  )!;

  Future<int> dhikrSum(String id, DateTime from, DateTime to) async =>
      Sqflite.firstIntValue(
        await _db.rawQuery(
          'SELECT COALESCE(SUM(count), 0) FROM dhikr_counts '
          'WHERE dhikr_id = ? AND day BETWEEN ? AND ?',
          [id, formatLocalDay(from), formatLocalDay(to)],
        ),
      )!;

  /// Totals of [ids] per month (`yyyy-mm`), the newest month first.
  Future<List<({String month, String id, int count})>> dhikrByMonth(
    List<String> ids,
  ) async => [
    for (final r in await _db.rawQuery(
      'SELECT substr(day, 1, 7) AS month, dhikr_id, SUM(count) AS n '
      'FROM dhikr_counts '
      'WHERE dhikr_id IN (${List.filled(ids.length, '?').join(', ')}) '
      'GROUP BY month, dhikr_id ORDER BY month DESC',
      ids,
    ))
      (
        month: r['month'] as String,
        id: r['dhikr_id'] as String,
        count: r['n'] as int,
      ),
  ];

  /// Adds one repetition, never beyond [target]. Returns the new count.
  Future<int> tickDhikr(String id, DateTime day, int target) async {
    final key = formatLocalDay(day);
    final result = await _db.transaction((txn) async {
      final rows = await txn.query(
        'dhikr_counts',
        where: 'dhikr_id = ? AND day = ?',
        whereArgs: [id, key],
      );
      final current = rows.isEmpty ? 0 : rows.first['count'] as int;
      if (current >= target) return current;
      await txn.insert('dhikr_counts', {
        'dhikr_id': id,
        'day': key,
        'count': current + 1,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await _bump(txn, key, 'adhkar_done');
      return current + 1;
    });
    notifyListeners();
    return result;
  }

  /// Adds [amount] repetitions counted elsewhere, such as in a guided
  /// session.
  Future<void> addDhikr(String id, DateTime day, int amount) async {
    if (amount <= 0) return;
    final key = formatLocalDay(day);
    await _db.transaction((txn) async {
      await txn.rawInsert(
        'INSERT OR IGNORE INTO dhikr_counts (dhikr_id, day, count) VALUES (?, ?, 0)',
        [id, key],
      );
      await txn.rawUpdate(
        'UPDATE dhikr_counts SET count = count + ? WHERE dhikr_id = ? AND day = ?',
        [amount, id, key],
      );
      await _bump(txn, key, 'adhkar_done', amount: amount);
    });
    notifyListeners();
  }

  Future<void> resetDhikr(String id, DateTime day) async {
    await _db.delete(
      'dhikr_counts',
      where: 'dhikr_id = ? AND day = ?',
      whereArgs: [id, formatLocalDay(day)],
    );
    notifyListeners();
  }

  Future<Set<String>> favoriteDhikr() async => {
    for (final r in await _db.query('dhikr_favorites')) r['dhikr_id'] as String,
  };

  Future<void> toggleFavoriteDhikr(String id) async {
    await _db.transaction((txn) async {
      final removed = await txn.delete(
        'dhikr_favorites',
        where: 'dhikr_id = ?',
        whereArgs: [id],
      );
      if (removed == 0) {
        await txn.insert('dhikr_favorites', {
          'dhikr_id': id,
          'created_ms': _now,
        });
      }
    });
    notifyListeners();
  }

  // --- journey --------------------------------------------------------------

  /// Days with any activity since [from], newest first.
  Future<List<JourneyDay>> journey(DateTime from) async => [
    for (final r in await _db.rawQuery(
      'SELECT day, SUM(pages) AS pages, SUM(adhkar) AS adhkar, '
      'SUM(wird) AS wird FROM ('
      'SELECT day, 1 AS pages, 0 AS adhkar, 0 AS wird FROM read_pages '
      'UNION ALL SELECT day, 0, adhkar_done, wird_done FROM journey_days'
      ') WHERE day >= ? GROUP BY day ORDER BY day DESC',
      [formatLocalDay(from)],
    ))
      JourneyDay(
        day: r['day'] as String,
        pages: r['pages'] as int,
        adhkar: r['adhkar'] as int,
        wird: r['wird'] as int,
      ),
  ];

  // --- review notes ---------------------------------------------------------

  Future<void> addNote(String ref, String text) async {
    await _db.insert('notes', {'ref': ref, 'text': text, 'created_ms': _now});
    notifyListeners();
  }

  Future<List<ReviewNote>> notes() async => [
    for (final r in await _db.query(
      'notes',
      orderBy: 'created_ms DESC, id DESC',
    ))
      ReviewNote(
        id: r['id'] as int,
        ref: r['ref'] as String,
        text: r['text'] as String,
        createdMs: r['created_ms'] as int,
      ),
  ];

  Future<void> deleteNote(int id) async {
    await _db.delete('notes', where: 'id = ?', whereArgs: [id]);
    notifyListeners();
  }

  // --- privacy --------------------------------------------------------------

  Future<String> exportJson() async =>
      const JsonEncoder.withIndent('  ').convert({
        'schema_version': schemaVersion,
        'exported_at': DateTime.now().toUtc().toIso8601String(),
        for (final table in _tables) table: await _db.query(table),
      });

  Future<void> deleteEverything() async {
    await _db.transaction((txn) async {
      for (final table in _tables) {
        await txn.delete(table);
      }
    });
    _settings.clear();
    settingsRevision.value++;
    notifyListeners();
  }

  Future<void> close() => _db.close();
}
