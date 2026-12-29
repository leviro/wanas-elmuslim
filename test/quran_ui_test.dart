import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/core/dates.dart';
import 'package:wanasmuslim/data/app_settings.dart';
import 'package:wanasmuslim/data/quran_models.dart';
import 'package:wanasmuslim/features/quran/ayah_toolbar.dart';
import 'package:wanasmuslim/features/quran/mushaf_screen.dart';
import 'package:wanasmuslim/features/quran/mushaf_text.dart';
import 'package:wanasmuslim/features/quran/quran_home_screen.dart';
import 'package:wanasmuslim/theme/app_theme.dart';

import 'support.dart';

/// Real fonts, so that word widths and overflow checks mean something.
Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(
        Future.value(ByteData.sublistView(File(file).readAsBytesSync())),
      );
    }
    return loader.load();
  }

  await load(kQuranFont, ['assets/fonts/AmiriQuran-Regular.ttf']);
  await load(kUiFont, [
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold'])
      'assets/fonts/IBMPlexSansArabic-$weight.ttf',
  ]);
}

void _useScreen(WidgetTester tester, Size size, {double textScale = 1}) {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = size * 2;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<TestServices> _open(WidgetTester tester) async {
  final services = (await tester.runAsync(openTestServices))!;
  // The in-memory user database is shared by the tests of one file.
  await tester.runAsync(services.user.deleteEverything);
  return services;
}

Future<MushafPage> _page(
  WidgetTester tester,
  TestServices services,
  int number,
) async => (await tester.runAsync(() => services.quran.page(number)))!;

Finder _line(int page, int line) =>
    find.byKey(ValueKey('mushaf-line-$page-$line'));

/// The words drawn on one line, in widget (reading) order.
List<String> _wordsOf(WidgetTester tester, Finder line) => [
  for (final text in tester.widgetList<RichText>(
    find.descendant(of: line, matching: find.byType(RichText)),
  ))
    text.text.toPlainText(),
];

/// Picks a view from the reader's options sheet.
Future<void> _choose(WidgetTester tester, String view) async {
  await tester.tap(find.byTooltip('المزيد'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(view));
  await tester.pumpAndSettle();
}

String _subtitle(int page, int juz) =>
    'صفحة ${arabicDigits(page)}، جزء ${arabicDigits(juz)}';

Future<void> _show(
  WidgetTester tester,
  TestServices services,
  int page, {
  AyahRef? highlight,
}) async {
  // A new key each time, so the reader starts from scratch.
  await pumpScreen(
    tester,
    services,
    MushafScreen(key: UniqueKey(), page: page, highlight: highlight),
  );
}

/// Move the outer Quran header out of the way, or reveal it again.
Future<void> _scrollQuranHeader(
  WidgetTester tester, {
  required bool collapsed,
}) async {
  final nested = tester.state<NestedScrollViewState>(
    find.byType(NestedScrollView),
  );
  if (!collapsed && nested.innerController.hasClients) {
    nested.innerController.jumpTo(0);
  }
  final outer = nested.outerController;
  outer.jumpTo(
    collapsed ? outer.position.maxScrollExtent : outer.position.minScrollExtent,
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
  });

  testWidgets('page 317 is drawn as its 15 printed lines, justified', (
    tester,
  ) async {
    _useScreen(tester, const Size(360, 780));
    final s = await _open(tester);
    final page = await _page(tester, s, 317);
    await _show(tester, s, 317);

    expect(find.text(_subtitle(317, 16)), findsOneWidget);
    expect(find.text('سُورَةُ طه'), findsOneWidget);
    expect(_line(317, 16), findsNothing);
    final first = page.lines.first.words.first;
    expect(AyahRef(first.surah, first.ayah), const AyahRef(20, 77));
    expect(
      find.descendant(
        of: _line(317, 1),
        matching: find.text(first.text, findRichText: true),
      ),
      findsOneWidget,
    );

    // Same words on the same lines as the data, each line edge to edge.
    double? left, right;
    double? previousTop;
    for (final line in page.lines) {
      final finder = _line(317, line.number);
      expect(_wordsOf(tester, finder), [for (final w in line.words) w.text]);
      final words = find.descendant(
        of: finder,
        matching: find.byType(RichText),
      );
      final start = tester.getRect(words.first).right;
      final end = tester.getRect(words.last).left;
      right ??= start;
      left ??= end;
      expect(start, moreOrLessEquals(right, epsilon: 0.5));
      expect(end, moreOrLessEquals(left, epsilon: 0.5));
      // Right to left: the first word of the line is the rightmost.
      expect(start, greaterThan(tester.getRect(words.last).right));
      final top = tester.getTopLeft(finder).dy;
      if (previousTop != null) expect(top, greaterThan(previousTop));
      previousTop = top;
    }
    expect(right! - left!, greaterThan(340));
    expect(find.byType(SingleChildScrollView), findsNothing);
  });

  testWidgets('page 604 frames its surahs and centres the short lines', (
    tester,
  ) async {
    _useScreen(tester, const Size(360, 780));
    final s = await _open(tester);
    await _show(tester, s, 604);

    for (final name in ['الإخلاص', 'الفلق', 'الناس']) {
      expect(
        find.descendant(
          of: find.byType(SurahFrame),
          matching: find.text('سُورَةُ $name'),
        ),
        findsOneWidget,
      );
    }
    Rect ink(int line) {
      final words = find.descendant(
        of: _line(604, line),
        matching: find.byType(RichText),
      );
      return tester
          .getRect(words.first)
          .expandToInclude(tester.getRect(words.last));
    }

    expect(ink(3).width, greaterThan(340)); // justified
    expect(ink(15).width, lessThan(260)); // closing line, centred
    expect(ink(15).center.dx, moreOrLessEquals(180, epsilon: 1));
  });

  testWidgets('switching to the list persists and keeps the page', (
    tester,
  ) async {
    _useScreen(tester, const Size(360, 780));
    final s = await _open(tester);
    final page = await _page(tester, s, 317);
    final word = page.lines.first.words.first.text;
    await _show(tester, s, 317);

    await _choose(tester, 'آيات متتالية');
    expect(s.user.quranViewChoice, QuranViewMode.list);
    expect(_line(317, 1), findsNothing);
    expect(find.text(_subtitle(317, 16)), findsOneWidget);
    expect(
      find.textContaining(word, findRichText: true),
      findsAtLeastNWidgets(1),
    );

    await _show(tester, s, 317);
    expect(_line(317, 1), findsNothing);

    await _choose(tester, 'مصحف التجويد');
    expect(s.user.quranViewChoice, QuranViewMode.page);
    expect(_line(317, 1), findsOneWidget);
  });

  testWidgets('the list shows the header and basmala where a surah starts', (
    tester,
  ) async {
    _useScreen(tester, const Size(360, 780));
    final s = await _open(tester);
    await tester.runAsync(() => s.user.setQuranViewMode(QuranViewMode.list));
    final opening = await _page(tester, s, 1);
    final basmala = opening.lines[1].words
        .where((w) => !w.isAyahEnd)
        .map((w) => w.text)
        .join(' ');

    await _show(tester, s, 604);
    expect(find.byType(SurahFrame), findsNWidgets(3));
    expect(find.text(basmala, findRichText: true), findsNWidgets(3));

    // Al-Fatiha's basmala is its first ayah, not an extra line.
    await _show(tester, s, 1);
    expect(find.byType(SurahFrame), findsOneWidget);
    expect(find.text(basmala, findRichText: true), findsNothing);

    // At-Tawbah has no basmala.
    await _show(tester, s, 187);
    expect(find.byType(SurahFrame), findsOneWidget);
    expect(find.text(basmala, findRichText: true), findsNothing);
  });

  testWidgets('the highlighted ayah is scrolled into view in the list', (
    tester,
  ) async {
    _useScreen(tester, const Size(360, 640));
    final s = await _open(tester);
    await tester.runAsync(() => s.user.setQuranViewMode(QuranViewMode.list));
    final page = await _page(tester, s, 317);
    final medallion = page.lines.last.words.last.text;
    await _show(tester, s, 317, highlight: const AyahRef(20, 87));

    final ayah = find.textContaining(medallion, findRichText: true);
    final rect = tester.getRect(ayah.last);
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.bottom, lessThanOrEqualTo(640));
    final saved = await tester.runAsync(s.user.lastRead);
    expect(saved, const AyahRef(20, 87));
  });

  testWidgets('swiping right advances, like a book', (tester) async {
    _useScreen(tester, const Size(360, 780));
    final s = await _open(tester);
    await _show(tester, s, 317);
    expect(await tester.runAsync(s.user.lastRead), const AyahRef(20, 77));

    await tester.drag(find.byType(PageView), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.text(_subtitle(318, 16)), findsOneWidget);
    final next = await tester.runAsync(() => s.quran.firstAyahOn(318));
    expect(await tester.runAsync(s.user.lastRead), next);

    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text(_subtitle(316, 16)), findsOneWidget);
  });

  testWidgets('page 1 is the rightmost page', (tester) async {
    _useScreen(tester, const Size(360, 780));
    final s = await _open(tester);
    await _show(tester, s, 1);
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text(_subtitle(1, 1)), findsOneWidget);
    await tester.drag(find.byType(PageView), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.text(_subtitle(2, 1)), findsOneWidget);
  });

  testWidgets('the bookmark in the bar persists', (tester) async {
    _useScreen(tester, const Size(360, 780));
    final s = await _open(tester);
    await _show(tester, s, 317);

    await tester.tap(find.byTooltip('إضافة علامة'));
    await tester.pumpAndSettle();
    final saved = (await tester.runAsync(s.user.bookmarks))!;
    expect([for (final b in saved) b.ayah], [const AyahRef(20, 77)]);

    await _show(tester, s, 317);
    expect(find.byTooltip('إزالة العلامة'), findsOneWidget);
    await tester.tap(find.byTooltip('إزالة العلامة'));
    await tester.pumpAndSettle();
    expect(await tester.runAsync(s.user.bookmarks), isEmpty);
  });

  testWidgets('long press opens the ayah toolbar for copy and save', (
    tester,
  ) async {
    _useScreen(tester, const Size(360, 780));
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final s = await _open(tester);
    final page = await _page(tester, s, 317);
    final text = await tester.runAsync(
      () => s.quran.ayahText(const AyahRef(20, 77)),
    );
    await _show(tester, s, 317);

    await tester.longPress(
      find.text(page.lines.first.words.first.text, findRichText: true),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AyahToolbar), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(AyahToolbar),
        matching: find.byTooltip('نسخ الآية'),
      ),
    );
    await tester.pumpAndSettle();
    expect(copied, ['$text [طه: ٧٧]']);

    final medallion = page.lines[2].words.firstWhere((w) => w.isAyahEnd);
    await tester.longPress(find.text(medallion.text, findRichText: true));
    await tester.pumpAndSettle();
    expect(find.byType(AyahToolbar), findsOneWidget);
    // The reading place is kept by itself; a bookmark is the way to keep one.
    for (final gone in ['حفظ موضع القراءة', 'ملاحظة مراجعة']) {
      expect(find.byTooltip(gone), findsNothing);
    }
  });

  testWidgets('a tap on the page hides and shows the bar', (tester) async {
    _useScreen(tester, const Size(360, 780));
    final s = await _open(tester);
    await _show(tester, s, 317);
    final between = tester.getRect(_line(317, 1)).bottomCenter;

    await tester.tapAt(Offset(2, between.dy));
    await tester.pumpAndSettle();
    expect(find.text(_subtitle(317, 16)), findsNothing);
    // Quiet header and footer appear without covering the page text.
    expect(find.text('سُورَةُ طه'), findsOneWidget);
    expect(find.text('الجزء ١٦'), findsOneWidget);
    expect(find.text('٣١٧'), findsOneWidget);
    expect(
      tester.getRect(find.text('سُورَةُ طه')).bottom,
      lessThanOrEqualTo(tester.getRect(_line(317, 1)).top),
    );
    expect(
      tester.getRect(find.text('٣١٧')).top,
      greaterThanOrEqualTo(tester.getRect(_line(317, 15)).bottom),
    );

    await tester.tapAt(Offset(2, between.dy));
    await tester.pumpAndSettle();
    expect(find.text(_subtitle(317, 16)), findsOneWidget);
  });

  testWidgets('a tap keeps the page reading reached', (tester) async {
    _useScreen(tester, const Size(360, 780));
    final s = await _open(tester);
    await _show(tester, s, 317);
    for (var i = 0; i < 2; i++) {
      await tester.drag(find.byType(PageView), const Offset(300, 0));
      await tester.pumpAndSettle();
    }
    final at = tester.getRect(_line(319, 1)).bottomCenter.dy;

    // Hiding the bar, then showing it again.
    for (var tap = 0; tap < 2; tap++) {
      await tester.tapAt(Offset(2, at));
      await tester.pumpAndSettle();
      expect(_line(319, 1), findsOneWidget);
      expect(_line(317, 1), findsNothing);
    }
    expect(find.text(_subtitle(319, 16)), findsOneWidget);
  });

  testWidgets('with animations off the bar and mode switch are instant', (
    tester,
  ) async {
    _useScreen(tester, const Size(360, 780));
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final s = await _open(tester);
    await _show(tester, s, 317);

    await tester.tapAt(Offset(2, tester.getCenter(_line(317, 8)).dy));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text(_subtitle(317, 16)), findsNothing);
    await tester.tapAt(Offset(2, tester.getCenter(_line(317, 8)).dy));
    await tester.pumpAndSettle();

    await _choose(tester, 'آيات متتالية');
    expect(tester.takeException(), isNull);
    expect(_line(317, 1), findsNothing);
  });

  testWidgets('a build without the printed pages says so', (tester) async {
    _useScreen(tester, const Size(360, 780));
    final s = await _open(tester);
    await _show(tester, s, 317);
    await _choose(tester, 'مصحف المدينة');
    expect(find.textContaining('غير مضمّنة'), findsOneWidget);
  });

  testWidgets('the options sheet goes to a page and turns tajweed off', (
    tester,
  ) async {
    _useScreen(tester, const Size(360, 780));
    final s = await _open(tester);
    await _show(tester, s, 317);

    Future<void> openSheet() async {
      await tester.tap(find.byTooltip('المزيد'));
      await tester.pumpAndSettle();
    }

    await openSheet();
    await tester.tap(find.text('دليل ألوان التجويد'));
    await tester.pumpAndSettle();
    for (final group in TajweedGroup.values) {
      expect(find.text(group.arabicName), findsOneWidget);
    }
    await tester.tap(find.text('إغلاق'));
    await tester.pumpAndSettle();

    await openSheet();
    await tester.tap(find.text('ألوان التجويد'));
    await tester.pumpAndSettle();
    expect(s.user.tajweedEnabled, isFalse);
    await tester.tap(find.text('الانتقال إلى صفحة'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '٧٠٠');
    await tester.tap(find.text('انتقال'));
    await tester.pumpAndSettle();
    expect(find.text('اكتب رقماً من ١ إلى ٦٠٤'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '٦٠٤');
    await tester.tap(find.text('انتقال'));
    await tester.pumpAndSettle();
    expect(find.text(_subtitle(604, 30)), findsOneWidget);
  });

  testWidgets('search finds ayat and opens one', (tester) async {
    _useScreen(tester, const Size(360, 780));
    final s = await _open(tester);
    await pumpScreen(tester, s, const QuranHomeScreen());

    await tester.enterText(find.byType(TextField), 'العالمين');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    final first = find.text('سورة الفاتحة، آية ٢، صفحة ١');
    expect(first, findsOneWidget);

    await tester.tap(first);
    await tester.pumpAndSettle();
    expect(find.text(_subtitle(1, 1)), findsOneWidget);
  });

  testWidgets('home lists surahs, juz and bookmarks, and resumes', (
    tester,
  ) async {
    _useScreen(tester, const Size(360, 780));
    final s = await _open(tester);
    await tester.runAsync(() async {
      await s.user.toggleBookmark(const AyahRef(2, 255));
      await s.user.recordReading(
        const AyahRef(20, 78),
        317,
        DateTime(2026, 12, 25),
      );
    });
    await pumpScreen(tester, s, const QuranHomeScreen());

    expect(find.text('واصل قراءتك'), findsOneWidget);
    expect(find.text('فتح المصحف الشريف'), findsOneWidget);
    expect(find.text('سورة طه، آية ٧٨، صفحة ٣١٧'), findsOneWidget);
    await _scrollQuranHeader(tester, collapsed: true);
    expect(find.text('الفاتحة'), findsOneWidget);
    expect(find.text('مكية، آياتها ٧'), findsOneWidget);

    await tester.tap(find.text('الأجزاء'));
    await tester.pumpAndSettle();
    expect(find.text('الجزء ١'), findsOneWidget);

    await tester.tap(find.text('العلامات'));
    await tester.pumpAndSettle();
    expect(find.textContaining('سورة البقرة، آية ٢٥٥'), findsOneWidget);
    await tester.tap(find.byTooltip('إزالة العلامة'));
    await tester.pumpAndSettle();
    expect(await tester.runAsync(s.user.bookmarks), isEmpty);
    expect(find.textContaining('لا توجد علامات بعد'), findsOneWidget);

    await _scrollQuranHeader(tester, collapsed: false);
    final resume = find.text('فتح المصحف الشريف');
    await tester.ensureVisible(resume);
    await tester.pumpAndSettle();
    await tester.tap(resume);
    await tester.pumpAndSettle();
    expect(find.text(_subtitle(317, 16)), findsOneWidget);
  });

  testWidgets('no overflow at 360x640 with large text', (tester) async {
    _useScreen(tester, const Size(360, 640), textScale: 1.8);
    final s = await _open(tester);
    for (final mode in QuranViewMode.values) {
      await tester.runAsync(() => s.user.setQuranViewMode(mode));
      for (final number in [1, 2, 317, 604]) {
        await _show(tester, s, number);
        expect(tester.takeException(), isNull, reason: '$mode page $number');
        if (mode == QuranViewMode.page) {
          // Fitted to the screen, not scrolled.
          expect(find.byType(SingleChildScrollView), findsNothing);
          final page = await _page(tester, s, number);
          final last = tester.getRect(_line(number, page.lines.last.number));
          expect(last.bottom, lessThanOrEqualTo(640));
        }
      }
    }

    // The floating ayah toolbar, the options sheet, and the home screen.
    await tester.runAsync(() => s.user.setQuranViewMode(QuranViewMode.page));
    await _show(tester, s, 317);
    final page = await _page(tester, s, 317);
    await tester.longPress(
      find.text(page.lines.first.words.first.text, findRichText: true),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(AyahToolbar), findsOneWidget);
    expect(find.byTooltip('نسخ الآية'), findsOneWidget);
    await tester.tapAt(const Offset(2, 300));
    await tester.pumpAndSettle();
    expect(find.byType(AyahToolbar), findsNothing);

    await tester.tap(find.byTooltip('المزيد'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    await tester.runAsync(() => s.user.toggleBookmark(const AyahRef(2, 282)));
    await pumpScreen(tester, s, QuranHomeScreen(key: UniqueKey()));
    expect(tester.takeException(), isNull, reason: 'Quran home header');
    await _scrollQuranHeader(tester, collapsed: true);
    for (final tab in ['الأجزاء', 'العلامات', 'السور']) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }
    await _scrollQuranHeader(tester, collapsed: false);
    await tester.ensureVisible(find.byType(TextField));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'العالمين');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the keyboard does not squeeze the page', (tester) async {
    await _loadFonts();
    _useScreen(tester, const Size(360, 780));
    final services = await _open(tester);
    await _show(tester, services, 317);
    Rect line(int n) => tester.getRect(_line(317, n));
    final before = [line(1), line(15)];

    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    await tester.pumpAndSettle();
    expect([line(1), line(15)], before);
  });

  testWidgets('landscape scrolls the page rather than shrinking it', (
    tester,
  ) async {
    _useScreen(tester, const Size(640, 360));
    final s = await _open(tester);
    await _show(tester, s, 317);
    expect(tester.takeException(), isNull);
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(tester.getSize(_line(317, 1)).height, greaterThan(40));
  });

  testWidgets('tajweed colouring does not change shaping', (tester) async {
    final s = await _open(tester);
    double width(InlineSpan span) {
      final painter = TextPainter(
        text: TextSpan(
          style: quranStyle(40, AppColors.dark.mushafInk),
          children: [span],
        ),
        textDirection: TextDirection.rtl,
        locale: kQuranLocale,
      )..layout();
      final result = painter.width;
      painter.dispose();
      return result;
    }

    var coloured = 0;
    var brokenWouldShow = 0;
    for (final number in [1, 2, 317, 604]) {
      final page = await _page(tester, s, number);
      for (final word in page.lines.expand((line) => line.words)) {
        if (word.isAyahEnd || word.spans.isEmpty) continue;
        coloured++;
        final plain = width(TextSpan(text: word.text));
        final painted = width(
          wordSpan(word, colors: AppColors.dark, tajweed: true),
        );
        expect(painted, moreOrLessEquals(plain, epsilon: 0.01));

        // Control: shaping the parts separately does change the width, so the
        // check above would catch colouring that broke the joining.
        final cut = word.spans.first.end;
        if (cut < word.text.length) {
          final apart =
              width(TextSpan(text: word.text.substring(0, cut))) +
              width(TextSpan(text: word.text.substring(cut)));
          if ((apart - plain).abs() > 0.5) brokenWouldShow++;
        }
      }
    }
    expect(coloured, greaterThan(100));
    expect(brokenWouldShow, greaterThan(20));
  });
}
