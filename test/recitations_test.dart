import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/data/quran_models.dart';
import 'package:wanasmuslim/data/recitations.dart';
import 'package:wanasmuslim/features/quran/recitation_sheet.dart';

import 'support.dart';

const _reciter = 'nasser-qatami';

/// A surah file of 100 known bytes. Ayahs 1 and 2 share bytes 39 and 40, as
/// neighbouring ayahs share a frame of audio.
final _audio = List<int>.generate(100, (i) => i);
final _index = jsonEncode({
  'surahs': {
    '1': [
      [10, 40, 0, 1],
      [39, 69, 1, 2],
      [70, 99, 2, 3],
    ],
  },
});

/// The CDN, in chunks of seven bytes, remembering what was asked for.
class _Cdn {
  final List<String> ranges = [];

  /// Bytes left out of the end of each answer.
  int missing = 0;

  Stream<List<int>> fetch(Uri url, {int? first, int? last}) async* {
    if (url.path.endsWith('.json')) {
      yield utf8.encode(_index);
      return;
    }
    ranges.add('${url.pathSegments.last} $first-$last');
    final end = last! + 1 - missing;
    for (var at = first!; at < end; at += 7) {
      yield _audio.sublist(at, at + 7 < end ? at + 7 : end);
    }
  }
}

void main() {
  late Directory root;
  late _Cdn cdn;
  late Recitations recitations;

  setUp(() {
    root = Directory.systemTemp.createTempSync('recitations');
    cdn = _Cdn();
    recitations = Recitations(directory: () async => root, fetch: cdn.fetch);
  });
  tearDown(() => root.deleteSync(recursive: true));

  Future<List<int>> bytesOf(AyahRef ayah) async =>
      (await recitations.files(_reciter, [ayah])).single.readAsBytes();

  const first = AyahRef(1, 1), second = AyahRef(1, 2), third = AyahRef(1, 3);

  test('one request is cut into one file for each ayah', () async {
    expect(await recitations.download(_reciter, [first, second, third]), true);
    expect(cdn.ranges, ['001.mp3 10-99']);
    expect(await bytesOf(first), _audio.sublist(10, 41));
    expect(await bytesOf(second), _audio.sublist(39, 70));
    expect(await bytesOf(third), _audio.sublist(70, 100));
    expect(await recitations.downloaded(_reciter), {first, second, third});
    expect(recitations.job, isNull);
  });

  test('what is on the phone is not fetched again', () async {
    await recitations.download(_reciter, [second]);
    cdn.ranges.clear();
    await recitations.download(_reciter, [first, second, third]);
    expect(cdn.ranges, ['001.mp3 10-40', '001.mp3 70-99']);
  });

  test('an answer cut short leaves only whole ayahs', () async {
    cdn.missing = 5;
    expect(await recitations.download(_reciter, [first, second, third]), false);
    expect(await recitations.downloaded(_reciter), {first, second});
    expect(
      Directory('${root.path}/recitations/$_reciter').listSync(),
      hasLength(2),
    );
  });

  test('delete removes the chosen ayahs only', () async {
    await recitations.download(_reciter, [first, second, third]);
    await recitations.delete(_reciter, [second]);
    expect(await recitations.downloaded(_reciter), {first, third});
  });

  test('a damaged index is refused', () {
    for (final bad in [
      '[]',
      '{"surahs": {"1": [[5, 4]]}}',
      '{"surahs": {"1": [[-1, 4]]}}',
      '{"surahs": {"1": [[0, 99999999999]]}}',
    ]) {
      expect(() => parseReciterIndex(bad), throwsFormatException, reason: bad);
    }
  });

  test('size is shown in megabytes, then gigabytes', () {
    expect(recitationSize(500), 'أقل من ١ ميجا');
    expect(recitationSize(12400000), '١٢ ميجا');
    expect(recitationSize(1670000000), '١٫٧ جيجا');
  });

  test('a juz, a page and the whole Quran come from the mushaf', () async {
    final services = await openTestServices();
    expect(await services.quran.ayahs(), hasLength(6236));
    expect(await services.quran.ayahs(surah: 2), hasLength(286));
    expect(await services.quran.ayahs(page: 1), hasLength(7));
    final juz = await services.quran.ayahs(juz: 30);
    expect(juz.first, const AyahRef(78, 1));
    expect(juz.last, const AyahRef(114, 6));
  });

  testWidgets('the sheet offers every unit and says when it cannot download', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 900);
    addTearDown(tester.view.reset);
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(
      tester,
      services,
      const Scaffold(body: RecitationSheet(anchor: AyahRef(1, 1))),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
    for (final unit in RecitationUnit.values) {
      expect(find.text(unit.label), findsWidgets);
    }
    for (final name in kReciters.values) {
      expect(find.text(name), findsOneWidget);
    }
    await tester.tap(find.text('تحميل'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('تعذّر إكمال التحميل'), findsOneWidget);
  });
}
