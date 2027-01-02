/// The data layer against the real bundled content and real SQLite.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wanasmuslim/core/arabic_search.dart';
import 'package:wanasmuslim/core/dates.dart';
import 'package:wanasmuslim/data/content_database.dart';
import 'package:wanasmuslim/data/quran_repository.dart';
import 'package:wanasmuslim/data/user_store.dart';

import 'support.dart';

final _day = DateTime(2026, 12, 25);

void main() {
  late TestServices services;
  late Directory temp;

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    services = await openTestServices();
    temp = await Directory.systemTemp.createTemp('wanas');
  });

  tearDown(() async {
    await services.user.close();
    await temp.delete(recursive: true);
  });

  group('mushaf', () {
    test('604 pages hold all 6236 ayat once, in order, on 15 lines', () async {
      final seen = <AyahRef>[];
      final ayahPages = <AyahRef, int>{};
      for (var number = 1; number <= kMushafPageCount; number++) {
        final page = await services.quran.page(number);
        expect(page.hizbQuarter, inInclusiveRange(1, 240));
        expect(page.hizb, inInclusiveRange(1, 60));
        expect(page.quarter, inInclusiveRange(0, 3));

        expect(((page.hizb - 1) ~/ 2) + 1, page.juz, reason: 'page $number');
        expect(
          page.lines.map((l) => l.number),
          List.generate(number <= 2 ? 8 : 15, (i) => i + 1),
          reason: 'page $number',
        );
        for (final line in page.lines) {
          if (line.kind != MushafLineKind.ayah) continue;
          for (final word in line.words) {
            final ref = AyahRef(word.surah, word.ayah);
            expect(
              ayahPages.putIfAbsent(ref, () => number),
              number,
              reason: 'Ayah $ref must not span multiple pages',
            );
          }
          for (final word in line.words.where((w) => w.isAyahEnd)) {
            seen.add(AyahRef(word.surah, word.ayah));
          }
        }
      }
      final surahs = await services.quran.surahs();
      expect(surahs, hasLength(114));
      expect(seen, [
        for (final s in surahs)
          for (var a = 1; a <= s.ayahCount; a++) AyahRef(s.number, a),
      ]);
    });

    test('page 317 is Ta-Ha 77 to 87 in juz 16', () async {
      final page = await services.quran.page(317);
      final words = [for (final l in page.lines) ...l.words];
      expect(page.juz, 16);
      expect(
        AyahRef(words.first.surah, words.first.ayah),
        const AyahRef(20, 77),
      );
      expect(AyahRef(words.last.surah, words.last.ayah), const AyahRef(20, 87));
      expect(await services.quran.pageOf(const AyahRef(20, 80)), 317);
    });

    test('tajweed spans stay inside their word and never overlap', () async {
      for (var number = 1; number <= kMushafPageCount; number++) {
        for (final line in (await services.quran.page(number)).lines) {
          for (final word in line.words) {
            var end = 0;
            for (final span in word.spans) {
              expect(span.start, greaterThanOrEqualTo(end));
              expect(span.end, greaterThan(span.start));
              expect(span.end, lessThanOrEqualTo(word.text.length));
              end = span.end;
            }
          }
        }
      }
    });

    test('search accepts modern spelling and escapes wildcards', () async {
      for (final query in ['العالمين', 'الصلاة', 'السماوات', 'إبراهيم']) {
        expect(await services.quran.search(query), isNotEmpty, reason: query);
      }
      expect(await services.quran.search('%'), isEmpty);
      expect(await services.quran.search('   '), isEmpty);
    });

    test('thirty juz start in page order', () async {
      final watch = Stopwatch()..start();
      final starts = await services.quran.juzStarts();
      // The Quran tab waits for this; a quadratic query once took seconds.
      expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
      expect(starts.first.ayah, const AyahRef(1, 1));
      expect(starts.last.ayah, const AyahRef(78, 1));
      expect(starts, hasLength(30));
      expect(starts[15].number, 16);
      final pages = [for (final j in starts) j.page];
      expect(pages, [...pages]..sort());
    });

    test('hizb and quarter numbers are calculated correctly', () {
      for (final (index, hizb, quarter) in [
        (1, 1, 0),
        (2, 1, 1),
        (3, 1, 2),
        (4, 1, 3),
        (5, 2, 0),
        (237, 60, 0),
        (240, 60, 3),
      ]) {
        final page = MushafPage(
          number: 1,
          juz: ((index - 1) ~/ 8) + 1,
          hizbQuarter: index,
          lines: const [],
        );

        expect(page.hizb, hizb);
        expect(page.quarter, quarter);
      }
    });
  });

  test('search normalisation folds marks and letter variants', () {
    expect(normalizeArabicForSearch('  إِلَى   ٱلصَّلَوٰةِ '), 'الي الصلوه');
  });

  test('adhkar come with their source counts', () async {
    final categories = await services.adhkar.categories();
    expect(categories, hasLength(133));
    // The five of the day, and the two the dhikr of the day is taken from.
    expect(categories.where((c) => c.seed != null), hasLength(7));
    final morning = categories.firstWhere((c) => c.seed == 'morning');
    // Evening is listed right after morning.
    expect(categories[categories.indexOf(morning) + 1].seed, 'evening');
    final items = await services.adhkar.items(morning.id);
    expect(items, hasLength(25));
    // The long ones close the set.
    expect(items.reversed.take(3).map((i) => i.count), everyElement(100));
    expect(items.map((i) => i.count), contains(100));
    expect(await services.adhkar.itemsByIds([items.first.id]), hasLength(1));
  });

  group('content gate', () {
    final manifest = ContentManifest.parse(
      File('assets/content/manifest.json').readAsStringSync(),
    );
    Uint8List bytes() => File(manifest.dbAsset).readAsBytesSync();

    test('installs once and verifies the hash', () async {
      var loads = 0;
      Future<Uint8List> load(String _) async {
        loads++;
        return bytes();
      }

      for (var i = 0; i < 2; i++) {
        final db = await openContentDatabase(
          manifest,
          directory: temp.path,
          loadAsset: load,
          factory: databaseFactoryFfi,
        );
        await db.close();
      }
      expect(loads, 1);
    });

    test('refuses tampered bytes and unapproved datasets', () async {
      await expectLater(
        openContentDatabase(
          manifest,
          directory: temp.path,
          loadAsset: (_) async => bytes()..[5000] ^= 1,
          factory: databaseFactoryFfi,
        ),
        throwsA(isA<ContentException>()),
      );
      final raw =
          jsonDecode(File('assets/content/manifest.json').readAsStringSync())
              as Map<String, dynamic>;
      (raw['datasets'] as List).first['review_status'] = 'pending_owner_review';
      await expectLater(
        openContentDatabase(
          ContentManifest.parse(jsonEncode(raw)),
          directory: temp.path,
          loadAsset: (_) async => bytes(),
          factory: databaseFactoryFfi,
        ),
        throwsA(isA<ContentException>()),
      );
      expect(
        () => ContentManifest.parse('{}'),
        throwsA(isA<ContentException>()),
      );
    });
  });

  group('user store', () {
    test('bookmarks, reading position and journey', () async {
      final user = services.user;
      expect(await user.toggleBookmark(const AyahRef(2, 255)), isTrue);
      expect((await user.bookmarks()).single.ayah, const AyahRef(2, 255));
      expect(await user.toggleBookmark(const AyahRef(2, 255)), isFalse);

      await user.recordReading(const AyahRef(20, 77), 317, _day);
      await user.recordReading(const AyahRef(20, 77), 317, _day);
      await user.recordReading(const AyahRef(20, 88), 318, _day);
      expect(await user.lastRead(), const AyahRef(20, 88));
      expect((await user.journey(_day)).single.pages, 2);
    });

    test('dhikr stops at its target and counts only real taps', () async {
      final user = services.user;
      for (var i = 0; i < 5; i++) {
        await user.tickDhikr('rn0x:1:2', _day, 3);
      }
      expect((await user.dhikrCounts(_day))['rn0x:1:2'], 3);
      expect((await user.journey(_day)).single.adhkar, 3);
      await user.resetDhikr('rn0x:1:2', _day);
      expect(await user.dhikrCounts(_day), isEmpty);
    });

    test(
      'addDhikr accumulates repetitions and preserves journey counters',
      () async {
        final user = services.user;

        const id = 'tasbih';
        const otherId = 'other-dhikr';

        await user.addDhikr(id, _day, 5);
        expect((await user.dhikrCounts(_day))[id], 5);
        expect((await user.journey(_day)).single.adhkar, 5);

        await user.recordReading(const AyahRef(20, 77), 317, _day);
        expect((await user.journey(_day)).single.pages, 1);

        await user.addDhikr(id, _day, 3);
        expect((await user.dhikrCounts(_day))[id], 8);
        expect((await user.journey(_day)).single.adhkar, 8);

        await user.addDhikr(otherId, _day, 4);
        expect((await user.dhikrCounts(_day))[id], 8);
        expect((await user.dhikrCounts(_day))[otherId], 4);
        expect((await user.journey(_day)).single.adhkar, 12);

        await user.addDhikr(id, _day, 0);
        await user.addDhikr(id, _day, -2);

        expect((await user.dhikrCounts(_day))[id], 8);
        expect((await user.journey(_day)).single.adhkar, 12);
        expect((await user.journey(_day)).single.pages, 1);
      },
    );

    test('wird ticks are per day and deleting removes progress', () async {
      final user = services.user;
      await user.addWird('ورد', 2);
      final id = (await user.wirds(_day)).single.id;
      await user.tickWird(id, _day);
      expect((await user.wirds(_day)).single.done, 1);
      expect(
        (await user.wirds(_day.add(const Duration(days: 1)))).single.done,
        0,
      );
      await user.deleteWird(id);
      expect(await user.wirds(_day), isEmpty);
    });

    test('weekly and monthly wirds add up their own period', () async {
      final user = services.user;
      // 2026-12-25 is a Friday, so its week started on Saturday the 19th.
      await user.addWird('أسبوعي', 10, period: WirdPeriod.week, unit: 'صفحة');
      await user.addWird('شهري', 30, period: WirdPeriod.month);
      final [week, month] = await user.wirds(_day);
      for (final id in [week.id, month.id]) {
        await user.addWirdProgress(id, DateTime(2026, 12, 18), 4);
        await user.addWirdProgress(id, DateTime(2026, 12, 19), 3);
        await user.addWirdProgress(id, _day, 2);
      }
      expect((await user.wird(week.id, _day))!.done, 5);
      expect((await user.wird(month.id, _day))!.done, 9);
      final history = await user.wirdHistory(week.id, WirdPeriod.week, _day);
      expect(history.first, (start: DateTime(2026, 12, 19), done: 5));
      expect(history[1], (start: DateTime(2026, 12, 12), done: 4));

      await user.addWirdProgress(week.id, _day, -9);
      expect((await user.wird(week.id, _day))!.done, 3);
    });

    test('a wird can be edited', () async {
      final user = services.user;
      await user.addWird('ورد', null);
      final id = (await user.wirds(_day)).single.id;
      await user.updateWird(
        id,
        label: 'ختمة',
        target: 604,
        period: WirdPeriod.year,
        unit: 'صفحة',
      );
      final wird = (await user.wird(id, _day))!;
      expect(
        (wird.label, wird.target, wird.period, wird.unit),
        ('ختمة', 604, WirdPeriod.year, 'صفحة'),
      );
    });

    test('export includes every table and delete wipes all', () async {
      final user = services.user;
      await user.setSetting('theme', 'dark');
      await user.addNote('quran 2:255', 'ملاحظة');
      final export = jsonDecode(await user.exportJson()) as Map;
      expect(export['notes'], hasLength(1));
      expect(export['app_settings'], hasLength(1));
      await user.deleteEverything();
      expect(user.setting('theme'), isNull);
      expect(await user.notes(), isEmpty);
    });

    test('upgrades a version 2 database without losing anything', () async {
      final path = '${temp.path}/user.db';
      final old = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: (db, _) async {
            for (final statement in _schemaV2) {
              await db.execute(statement);
            }
            await db.execute('INSERT INTO bookmarks VALUES (2, 255, 1)');
            await db.execute("INSERT INTO favorites VALUES (1, 'rn0x:1:2', 1)");
            await db.execute(
              "INSERT INTO counter_state VALUES (1, 'rn0x:1:2', 2, "
              "'2026-12-25')",
            );
            await db.execute(
              'INSERT INTO error_reports (category, content_key, details, '
              "created_ms) VALUES ('text', '2:1', 'خطأ', 5)",
            );
            await db.execute("INSERT INTO app_settings VALUES ('a', 'b')");
            await db.execute(
              "INSERT INTO wird_items (label, created_ms) VALUES ('قديم', 1)",
            );
          },
        ),
      );
      await old.close();

      final user = await UserStore.open(path, factory: databaseFactoryFfi);
      expect((await user.bookmarks()).single.ayah, const AyahRef(2, 255));
      expect(await user.favoriteDhikr(), {'rn0x:1:2'});
      expect((await user.dhikrCounts(_day))['rn0x:1:2'], 2);
      expect((await user.notes()).single.ref, '2:1');
      expect(user.setting('a'), 'b');
      final wird = (await user.wirds(_day)).single;
      expect((wird.label, wird.period), ('قديم', WirdPeriod.day));
      await user.close();
    });

    test('rejects newer databases without losing user data', () async {
      final path = '${temp.path}/user.db';
      final factory = databaseFactoryFfi;

      final user = await UserStore.open(path, factory: factory);
      await user.setSetting('theme', 'dark');
      await user.close();

      final newer = await factory.openDatabase(path);
      final newerVersion = UserStore.schemaVersion + 1;

      await newer.setVersion(newerVersion);
      await newer.close();

      await expectLater(
        UserStore.open(path, factory: factory),
        throwsA(isA<UnsupportedDatabaseVersionException>()),
      );

      final preserved = await factory.openDatabase(path);

      try {
        expect(await preserved.getVersion(), newerVersion);

        final settings = await preserved.query(
          'app_settings',
          where: 'key = ?',
          whereArgs: ['theme'],
        );

        expect(settings.single['value'], 'dark');
      } finally {
        await preserved.close();
      }

      expect(
        temp.listSync().where((f) => f.path.contains('.corrupt.')),
        isEmpty,
      );
    });

    test('sets a damaged file aside and starts clean', () async {
      final path = '${temp.path}/user.db';
      await File(path).writeAsString('this is not a database' * 100);
      final user = await UserStore.open(path, factory: databaseFactoryFfi);
      expect(user.recoveredFromCorruption, isTrue);
      expect(
        temp.listSync().where((f) => f.path.contains('.corrupt.')),
        hasLength(1),
      );
      await user.close();
    });
  });
}

const _schemaV2 = [
  'CREATE TABLE bookmarks (surah INTEGER, ayah INTEGER, created_ms INTEGER, '
      'PRIMARY KEY (surah, ayah))',
  'CREATE TABLE resume (id INTEGER PRIMARY KEY, surah INTEGER, ayah INTEGER, '
      'updated_ms INTEGER)',
  'CREATE TABLE wird_items (id INTEGER PRIMARY KEY AUTOINCREMENT, label TEXT, '
      'target INTEGER, created_ms INTEGER)',
  'CREATE TABLE wird_progress (wird_id INTEGER, day TEXT, count INTEGER, '
      'PRIMARY KEY (wird_id, day))',
  'CREATE TABLE favorites (category_id INTEGER, item_key TEXT, '
      'created_ms INTEGER, PRIMARY KEY (category_id, item_key))',
  'CREATE TABLE counter_state (category_id INTEGER, item_key TEXT, '
      'count INTEGER, day TEXT, PRIMARY KEY (category_id, item_key, day))',
  'CREATE TABLE journey_days (day TEXT PRIMARY KEY, ayat_read INTEGER, '
      'adhkar_done INTEGER, wird_done INTEGER)',
  'CREATE TABLE app_settings (key TEXT PRIMARY KEY, value TEXT)',
  'CREATE TABLE error_reports (id INTEGER PRIMARY KEY AUTOINCREMENT, '
      'category TEXT, content_key TEXT, dataset_id TEXT, source_sha256 TEXT, '
      'details TEXT, created_ms INTEGER)',
];
