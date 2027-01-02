import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/app/app.dart';
import 'package:wanasmuslim/app/app_scope.dart';
import 'package:wanasmuslim/data/app_settings.dart';
import 'package:wanasmuslim/data/official_pages.dart';
import 'package:wanasmuslim/data/quran_models.dart';
import 'package:wanasmuslim/features/quran/ayah_toolbar.dart';
import 'package:wanasmuslim/features/quran/mushaf_lines_page.dart';
import 'package:wanasmuslim/features/quran/mushaf_list_page.dart';
import 'package:wanasmuslim/features/quran/mushaf_screen.dart';
import 'package:wanasmuslim/features/quran/mushaf_text.dart';
import 'package:wanasmuslim/features/quran/official_page.dart';
import 'package:wanasmuslim/theme/app_theme.dart';

import 'support.dart';

const _deviceChannel = MethodChannel('wanas/device');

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
  await tester.runAsync(services.user.deleteEverything);
  return services;
}

Future<OfficialPages> _loadOfficialPages() async {
  final file = File('assets/pages/official/index.json');
  if (file.existsSync()) {
    return OfficialPages(OfficialPages.parseIndex(file.readAsStringSync()));
  }
  return const OfficialPages.none();
}

Future<void> _pumpWith(
  WidgetTester tester,
  TestServices services,
  Widget screen, {
  OfficialPages? pages,
  ThemeMode themeMode = ThemeMode.light,
}) async {
  if (themeMode != ThemeMode.system) {
    await tester.runAsync(() => services.user.setThemeMode(themeMode));
  }
  if (pages == null) {
    await pumpScreen(tester, services, screen);
    return;
  }
  AppScope scope(Widget child) => AppScope(
    quran: services.quran,
    adhkar: services.adhkar,
    user: services.user,
    manifest: services.scope(const SizedBox()).manifest,
    pages: pages,
    recitations: services.scope(const SizedBox()).recitations,
    clock: () => DateTime(2026, 12, 25, 9, 30),
    child: child,
  );
  await tester.pumpWidget(
    WanasApp(scope: scope, user: services.user, home: screen),
  );
  await tester.pumpAndSettle();
}

void _expectReaderControls({required bool visible}) {
  expect(
    find.byTooltip('طريقة العرض'),
    visible ? findsOneWidget : findsNothing,
  );
  expect(find.byKey(const ValueKey('mushaf-page-number-317')), findsOneWidget);
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
  });

  testWidgets(
    'ayahTint is a translucent blue with strong contrast and readable ink',
    (tester) async {
      late Color lightTint;
      late Color darkTint;
      await tester.pumpWidget(
        Theme(
          data: buildTheme(Brightness.light),
          child: Builder(
            builder: (context) {
              lightTint = ayahTint(context);
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpWidget(
        Theme(
          data: buildTheme(Brightness.dark),
          child: Builder(
            builder: (context) {
              darkTint = ayahTint(context);
              return const SizedBox();
            },
          ),
        ),
      );
      double contrast(Color a, Color b) {
        final la = a.computeLuminance();
        final lb = b.computeLuminance();
        final hi = la > lb ? la : lb;
        final lo = la > lb ? lb : la;
        return (hi + 0.05) / (lo + 0.05);
      }

      expect(lightTint, isNot(darkTint));
      expect(lightTint.a, greaterThan(0.2));
      expect(lightTint.a, lessThan(0.6));
      expect(lightTint.b, greaterThan(lightTint.r));
      expect(lightTint.b, greaterThan(lightTint.g));
      expect(darkTint.a, greaterThan(0.2));
      expect(darkTint.a, lessThan(0.6));
      expect(darkTint.b, greaterThan(darkTint.r));
      expect(darkTint.b, greaterThan(darkTint.g));

      final lightBlended = Color.alphaBlend(
        lightTint,
        AppColors.light.mushafPaper,
      );
      final darkBlended = Color.alphaBlend(
        darkTint,
        AppColors.dark.mushafPaper,
      );

      // Clearly strong contrast against both light cream and dark paper.
      expect(
        contrast(lightBlended, AppColors.light.mushafPaper),
        greaterThan(1.9),
      );
      expect(
        contrast(darkBlended, AppColors.dark.mushafPaper),
        greaterThan(2.0),
      );

      // Ayah text remains highly readable (WCAG AAA >= 7:1).
      expect(
        contrast(AppColors.light.mushafInk, lightBlended),
        greaterThan(7.0),
      );
      expect(contrast(AppColors.dark.mushafInk, darkBlended), greaterThan(7.0));
    },
  );

  testWidgets('selection and toolbar lifecycle in tajweed page view', (
    tester,
  ) async {
    _useScreen(tester, const Size(360, 780));
    final haptics = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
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
    final page = (await tester.runAsync(() => s.quran.page(317)))!;
    await _pumpWith(tester, s, MushafScreen(key: UniqueKey(), page: 317));

    final ayah77Word = page.lines.first.words.first.text;
    final ayah82Word = page.lines[9].words.first.text;
    final ayah82Ref = AyahRef(
      page.lines[9].words.first.surah,
      page.lines[9].words.first.ayah,
    );

    // 1. With nothing selected, tapping an ayah toggles the top bar.
    await tester.tap(find.text(ayah77Word, findRichText: true));
    await tester.pumpAndSettle();
    _expectReaderControls(visible: false);
    expect(find.byType(AyahToolbar), findsNothing);

    await tester.tap(find.text(ayah77Word, findRichText: true));
    await tester.pumpAndSettle();
    _expectReaderControls(visible: true);
    // 2. Long press on line 1 highlights the ayah, fires light haptic, and
    // flips the toolbar below it because there is no room above line 1.
    await tester.longPress(find.text(ayah77Word, findRichText: true));
    await tester.pumpAndSettle();
    expect(haptics, contains('HapticFeedbackType.lightImpact'));
    expect(find.byType(AyahToolbar), findsOneWidget);
    expect(
      tester.widget<MushafLinesPage>(find.byType(MushafLinesPage)).marked,
      const AyahRef(20, 77),
    );
    expect(
      tester.getRect(find.byType(AyahToolbar)).top,
      greaterThanOrEqualTo(
        tester.getRect(find.text(ayah77Word, findRichText: true)).bottom,
      ),
    );

    // 3. While selected, tap on another ayah moves highlight & hides toolbar,
    // without toggling the top bar.
    await tester.tap(find.text(ayah82Word, findRichText: true));
    await tester.pumpAndSettle();
    expect(find.byType(AyahToolbar), findsNothing);
    _expectReaderControls(visible: true);
    expect(
      tester.widget<MushafLinesPage>(find.byType(MushafLinesPage)).marked,
      ayah82Ref,
    );

    // 4. Long press on another ayah moves highlight and shows toolbar again
    // (above a lower line).
    await tester.longPress(find.text(ayah82Word, findRichText: true));
    await tester.pumpAndSettle();
    expect(find.byType(AyahToolbar), findsOneWidget);
    expect(
      tester.widget<MushafLinesPage>(find.byType(MushafLinesPage)).marked,
      ayah82Ref,
    );
    expect(
      tester.getRect(find.byType(AyahToolbar)).bottom,
      lessThanOrEqualTo(
        tester.getRect(find.text(ayah82Word, findRichText: true)).top,
      ),
    );

    // 5. Tap on the selected ayah clears selection without toggling top bar.
    await tester.tap(find.text(ayah82Word, findRichText: true));
    await tester.pumpAndSettle();
    expect(find.byType(AyahToolbar), findsNothing);
    _expectReaderControls(visible: true);
    expect(
      tester.widget<MushafLinesPage>(find.byType(MushafLinesPage)).marked,
      isNull,
    );

    // 6. Tap on blank space while selected clears selection without toggling bar.
    await tester.longPress(find.text(ayah82Word, findRichText: true));
    await tester.pumpAndSettle();
    expect(find.byType(AyahToolbar), findsOneWidget);
    await tester.tapAt(const Offset(2, 400));
    await tester.pumpAndSettle();
    expect(find.byType(AyahToolbar), findsNothing);
    _expectReaderControls(visible: true);
    expect(
      tester.widget<MushafLinesPage>(find.byType(MushafLinesPage)).marked,
      isNull,
    );

    // 7. Turning the page clears selection and hides toolbar.
    await tester.longPress(find.text(ayah82Word, findRichText: true));
    await tester.pumpAndSettle();
    expect(find.byType(AyahToolbar), findsOneWidget);
    await tester.dragFrom(const Offset(40, 200), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.byType(AyahToolbar), findsNothing);
    expect(
      tester.widget<MushafLinesPage>(find.byType(MushafLinesPage)).marked,
      isNull,
    );
  });

  testWidgets('opening with highlight starts highlighted with no toolbar', (
    tester,
  ) async {
    _useScreen(tester, const Size(360, 780));
    final s = await _open(tester);
    await _pumpWith(
      tester,
      s,
      MushafScreen(
        key: UniqueKey(),
        page: 317,
        highlight: const AyahRef(20, 78),
      ),
    );
    expect(
      tester.widget<MushafLinesPage>(find.byType(MushafLinesPage)).marked,
      const AyahRef(20, 78),
    );
    expect(find.byType(AyahToolbar), findsNothing);

    // Tapping blank space clears the initial highlight without hiding top bar.
    await tester.tapAt(const Offset(2, 400));
    await tester.pumpAndSettle();
    expect(
      tester.widget<MushafLinesPage>(find.byType(MushafLinesPage)).marked,
      isNull,
    );
    _expectReaderControls(visible: true);
  });

  testWidgets('selection and toolbar work in verse list view', (tester) async {
    _useScreen(tester, const Size(360, 780));
    final s = await _open(tester);
    await tester.runAsync(() => s.user.setQuranViewMode(QuranViewMode.list));
    await _pumpWith(tester, s, MushafScreen(key: UniqueKey(), page: 317));

    final tile77 = find.byKey(const ValueKey('ayah-20-77'));
    final tile79 = find.byKey(const ValueKey('ayah-20-79'));

    await tester.longPress(tile77);
    await tester.pumpAndSettle();
    expect(find.byType(AyahToolbar), findsOneWidget);
    expect(
      tester.widget<MushafListPage>(find.byType(MushafListPage)).marked,
      const AyahRef(20, 77),
    );

    // Tap another ayah moves highlight and hides toolbar.
    await tester.tap(tile79);
    await tester.pumpAndSettle();
    expect(find.byType(AyahToolbar), findsNothing);
    expect(
      tester.widget<MushafListPage>(find.byType(MushafListPage)).marked,
      const AyahRef(20, 79),
    );

    // Tap the selected ayah clears selection without toggling top bar.
    await tester.tap(find.byKey(const ValueKey('ayah-20-79')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<MushafListPage>(find.byType(MushafListPage)).marked,
      isNull,
    );
    _expectReaderControls(visible: true);
  });

  testWidgets('selection and toolbar work on the printed page', (tester) async {
    final pages = await _loadOfficialPages();
    if (!pages.available) return;

    _useScreen(tester, const Size(360, 780));
    final s = await _open(tester);
    await tester.runAsync(() => s.user.setQuranViewMode(QuranViewMode.madani));
    await _pumpWith(
      tester,
      s,
      MushafScreen(key: UniqueKey(), page: 317),
      pages: pages,
    );

    final official = find.byType(OfficialPage);
    expect(official, findsOneWidget);
    final rect = tester.getRect(find.byType(Image));

    // Long press on row 1 (right side) -> selects first ayah on page 317 (20:77).
    final row1Point = Offset(
      rect.left + rect.width * 0.85,
      rect.top + rect.height * (0.5 / 15),
    );
    await tester.longPressAt(row1Point);
    await tester.pumpAndSettle();
    expect(find.byType(AyahToolbar), findsOneWidget);
    expect(tester.widget<OfficialPage>(official).marked, const AyahRef(20, 77));

    // Tap on row 8 -> moves highlight and hides toolbar.
    final row8Point = Offset(
      rect.left + rect.width * 0.5,
      rect.top + rect.height * (7.5 / 15),
    );
    await tester.tapAt(row8Point);
    await tester.pumpAndSettle();
    expect(find.byType(AyahToolbar), findsNothing);
    expect(
      tester.widget<OfficialPage>(official).marked,
      isNot(const AyahRef(20, 77)),
    );
    expect(tester.widget<OfficialPage>(official).marked, isNotNull);

    // Tap margin outside text clears selection without hiding top bar.
    await tester.tapAt(const Offset(2, 400));
    await tester.pumpAndSettle();
    expect(tester.widget<OfficialPage>(official).marked, isNull);
    _expectReaderControls(visible: true);
  });

  testWidgets('toolbar bookmark toggles icon and share sends ayah text', (
    tester,
  ) async {
    _useScreen(tester, const Size(360, 780));
    final deviceCalls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      _deviceChannel,
      (call) async {
        deviceCalls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        _deviceChannel,
        null,
      ),
    );

    final s = await _open(tester);
    final page = (await tester.runAsync(() => s.quran.page(317)))!;
    final expectedText = await tester.runAsync(
      () => s.quran.ayahText(const AyahRef(20, 77)),
    );
    await _pumpWith(tester, s, MushafScreen(key: UniqueKey(), page: 317));

    // keepScreenOn(true) called when reader opened.
    expect(
      deviceCalls.any((c) => c.method == 'keepScreenOn' && c.arguments == true),
      isTrue,
    );

    await tester.longPress(
      find.text(page.lines.first.words.first.text, findRichText: true),
    );
    await tester.pumpAndSettle();

    final toolbar = find.byType(AyahToolbar);
    expect(toolbar, findsOneWidget);

    // Bookmark icon is initially unfilled, then becomes filled on tap.
    expect(
      find.descendant(
        of: toolbar,
        matching: find.byIcon(Icons.bookmark_border_outlined),
      ),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(of: toolbar, matching: find.byTooltip('إضافة علامة')),
    );
    await tester.pumpAndSettle();

    final saved = (await tester.runAsync(s.user.bookmarks))!;
    expect([for (final b in saved) b.ayah], [const AyahRef(20, 77)]);
    expect(
      find.descendant(of: toolbar, matching: find.byIcon(Icons.bookmark)),
      findsOneWidget,
    );

    // Sharing as words sends the exact same formatted text as copy.
    await tester.tap(
      find.descendant(of: toolbar, matching: find.byTooltip('مشاركة الآية')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('كنص'));
    await tester.pumpAndSettle();
    expect(
      deviceCalls.any(
        (c) => c.method == 'share' && c.arguments == '$expectedText [طه: ٧٧]',
      ),
      isTrue,
    );

    // Disposing the reader calls keepScreenOn(false).
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(
      deviceCalls.any(
        (c) => c.method == 'keepScreenOn' && c.arguments == false,
      ),
      isTrue,
    );
  });

  testWidgets('bottom controls expose reader actions and switch views', (
    tester,
  ) async {
    _useScreen(tester, const Size(360, 780));
    final s = await _open(tester);
    await _pumpWith(tester, s, MushafScreen(key: UniqueKey(), page: 317));

    expect(find.byIcon(Icons.more_vert), findsNothing);
    expect(find.byTooltip('طريقة العرض'), findsOneWidget);
    expect(find.byTooltip('ألوان التجويد'), findsOneWidget);
    expect(find.byTooltip('الانتقال إلى صفحة'), findsOneWidget);
    expect(find.byTooltip('دليل ألوان التجويد'), findsOneWidget);
    expect(find.byTooltip('رأسي متصل'), findsOneWidget);

    await tester.tap(find.byTooltip('طريقة العرض'));
    await tester.pumpAndSettle();
    expect(find.text('مصحف المدينة'), findsOneWidget);
    expect(find.text('مصحف التجويد'), findsOneWidget);
    expect(find.text('آيات متتالية'), findsOneWidget);

    await tester.tap(find.text('آيات متتالية'));
    await tester.pumpAndSettle();
    expect(s.user.quranViewChoice, QuranViewMode.list);
    expect(find.byType(MushafListPage), findsOneWidget);

    await tester.tap(find.byTooltip('طريقة العرض'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('مصحف التجويد'));
    await tester.pumpAndSettle();
    expect(s.user.quranViewChoice, QuranViewMode.page);
    expect(find.byType(MushafLinesPage), findsOneWidget);
  });

  testWidgets('no overflow at 320 dp width with 1.5x text in light and dark', (
    tester,
  ) async {
    _useScreen(tester, const Size(320, 640), textScale: 1.5);
    final s = await _open(tester);
    final pages = await _loadOfficialPages();
    final page = (await tester.runAsync(() => s.quran.page(317)))!;

    for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
      await tester.runAsync(() => s.user.setQuranViewMode(QuranViewMode.page));
      await _pumpWith(
        tester,
        s,
        MushafScreen(key: UniqueKey(), page: 317),
        pages: pages,
        themeMode: themeMode,
      );
      expect(tester.takeException(), isNull);

      // Floating toolbar on line 1 (flips below) and line 10 (sits above) stays
      // fully inside the 320x640 screen.
      await tester.longPress(
        find.text(page.lines.first.words.first.text, findRichText: true),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final toolbarRect = tester.getRect(find.byType(AyahToolbar));
      expect(toolbarRect.left, greaterThanOrEqualTo(0));
      expect(toolbarRect.right, lessThanOrEqualTo(320));
      expect(toolbarRect.top, greaterThanOrEqualTo(0));
      expect(toolbarRect.bottom, lessThanOrEqualTo(640));

      // Clear selection and hide top bar -> quiet header/footer without overflow.
      await tester.tapAt(const Offset(2, 400));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(2, 400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('٣١٧'), findsOneWidget);

      // Show top bar and open the options sheet -> no overflow at 320 dp 1.5x.
      await tester.tapAt(const Offset(2, 400));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('طريقة العرض'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Switch to verse list and printed page -> no overflow.
      await tester.tap(find.text('آيات متتالية'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('طريقة العرض'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('مصحف المدينة'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}
