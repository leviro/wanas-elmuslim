import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/data/app_settings.dart';
import 'package:wanasmuslim/data/quran_models.dart';
import 'package:wanasmuslim/features/quran/mushaf_lines_page.dart';
import 'package:wanasmuslim/features/quran/mushaf_screen.dart';
import 'package:wanasmuslim/features/quran/mushaf_text.dart';
import 'package:wanasmuslim/features/quran/quran_home_screen.dart';
import 'package:wanasmuslim/features/quran/recitation_bar.dart';
import 'package:wanasmuslim/theme/app_theme.dart';

import 'support.dart';

const _volumeKeysChannel = MethodChannel('wanas/volume_keys');
const _justAudioChannel = MethodChannel('com.ryanheise.just_audio.methods');
const _audioSessionChannel = MethodChannel('com.ryanheise.audio_session');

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

Future<void> _sendVolumeKey(WidgetTester tester, String direction) async {
  final message = const StandardMethodCodec().encodeMethodCall(
    MethodCall('key', direction),
  );
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    _volumeKeysChannel.name,
    message,
    (_) {},
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  testWidgets(
    'quranStyle synthesizes bolder ink without changing glyph advance widths',
    (tester) async {
      await tester.runAsync(() async {
        const sample = 'بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ';
        Future<({double width, int alpha})> render(TextStyle style) async {
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder);
          final painter = TextPainter(
            text: TextSpan(text: sample, style: style),
            textDirection: TextDirection.rtl,
            locale: kQuranLocale,
            maxLines: 1,
          )..layout();
          final width = painter.width;
          painter.paint(canvas, const Offset(10, 10));
          painter.dispose();
          final image = await recorder.endRecording().toImage(320, 120);
          final data = (await image.toByteData())!;
          image.dispose();
          var alpha = 0;
          for (var i = 3; i < data.lengthInBytes; i += 4) {
            alpha += data.getUint8(i);
          }
          return (width: width, alpha: alpha);
        }

        final styled = quranStyle(40, const Color(0xFF000000));
        final regular = styled.copyWith(fontWeight: FontWeight.w400);
        expect(styled.fontWeight, FontWeight.w600);

        final boldResult = await render(styled);
        final regularResult = await render(regular);
        expect(boldResult.width, regularResult.width);
        expect(boldResult.alpha, greaterThan(regularResult.alpha));
      });
    },
  );

  testWidgets(
    'MushafLinesPage highlights consecutive lines and words as one gapless block',
    (tester) async {
      _useScreen(tester, const Size(360, 780));
      final s = await _open(tester);
      final page = (await tester.runAsync(() => s.quran.page(317)))!;
      final surahs = (await tester.runAsync(s.quran.surahs))!;
      final measure = PageMeasure.of(page, surahs);

      // Ayah 20:77 spans lines 1, 2 and starts line 3 on page 317.
      final boundaryKey = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(Brightness.light),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              backgroundColor: AppColors.light.mushafPaper,
              body: RepaintBoundary(
                key: boundaryKey,
                child: ColoredBox(
                  color: AppColors.light.mushafPaper,
                  child: MushafLinesPage(
                    page: page,
                    measure: measure,
                    surahs: surahs,
                    tajweed: false,
                    marked: const AyahRef(20, 77),
                    onAyahTap: (_) {},
                    onAyahLongPress: (_) {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final line1 = tester.getRect(
        find.byKey(const ValueKey('mushaf-line-317-1')),
      );
      final line2 = tester.getRect(
        find.byKey(const ValueKey('mushaf-line-317-2')),
      );
      // Confirm line pitch is larger than the old 1.78 * fontSize band would be.
      expect(line1.bottom, moreOrLessEquals(line2.top, epsilon: 0.01));

      final wordsLine1 = tester
          .widgetList<RichText>(
            find.descendant(
              of: find.byKey(const ValueKey('mushaf-line-317-1')),
              matching: find.byType(RichText),
            ),
          )
          .toList();
      expect(wordsLine1.length, greaterThan(2));
      final w0Rect = tester.getRect(
        find
            .descendant(
              of: find.byKey(const ValueKey('mushaf-line-317-1')),
              matching: find.byType(RichText),
            )
            .at(0),
      );
      final w1Rect = tester.getRect(
        find
            .descendant(
              of: find.byKey(const ValueKey('mushaf-line-317-1')),
              matching: find.byType(RichText),
            )
            .at(1),
      );

      final image = await tester.runAsync(() async {
        final boundary =
            boundaryKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: 1);
        final bytes = (await img.toByteData())!;
        final width = img.width;
        img.dispose();
        return (bytes: bytes, width: width);
      });

      Color pixelAt(double x, double y) {
        final offset = (y.round() * image!.width + x.round()) * 4;
        return Color.fromARGB(
          image.bytes.getUint8(offset + 3),
          image.bytes.getUint8(offset),
          image.bytes.getUint8(offset + 1),
          image.bytes.getUint8(offset + 2),
        );
      }

      final expected = Color.alphaBlend(
        const Color(0xFF1565C0).withValues(alpha: 0.46),
        AppColors.light.mushafPaper,
      );

      void expectHighlightColor(Color actual, String where) {
        expect(
          (actual.r - expected.r).abs(),
          lessThan(0.03),
          reason: '$where red',
        );
        expect(
          (actual.g - expected.g).abs(),
          lessThan(0.03),
          reason: '$where green',
        );
        expect(
          (actual.b - expected.b).abs(),
          lessThan(0.03),
          reason: '$where blue',
        );
      }

      // Gap between two highlighted words on line 1 (RTL: w0 is to the right of w1).
      final gapX = (w1Rect.right + w0Rect.left) / 2;
      expectHighlightColor(pixelAt(gapX, line1.center.dy), 'gap between words');

      // Boundary between line 1 and line 2 (full line pitch, no stripe).
      expectHighlightColor(pixelAt(gapX, line1.bottom), 'line 1/2 seam');
      expectHighlightColor(pixelAt(gapX, line1.bottom - 1), 'line 1 bottom');
      expectHighlightColor(pixelAt(gapX, line2.top + 1), 'line 2 top');
    },
  );

  testWidgets(
    'volume key paging intercepts only when enabled, turns pages, releases on exit and on iOS',
    (tester) async {
      _useScreen(tester, const Size(360, 780));
      final interceptCalls = <bool>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        _volumeKeysChannel,
        (call) async {
          if (call.method == 'setIntercept') {
            interceptCalls.add(call.arguments as bool);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          _volumeKeysChannel,
          null,
        ),
      );

      final s = await _open(tester);
      expect(s.user.volumeKeyPaging, isFalse);

      await pumpScreen(tester, s, MushafScreen(key: UniqueKey(), page: 317));

      // Default off: no intercept enabled, and bottom controls still have 5 items.
      expect(interceptCalls, isEmpty);
      final bottomRow = tester.widget<Row>(
        find.descendant(
          of: find.byKey(const ValueKey('mushaf-reader-controls')),
          matching: find.byType(Row),
        ),
      );
      expect(bottomRow.children, hasLength(5));

      // Open settings sheet from the top bar and enable volume key paging.
      await tester.tap(find.byTooltip('إعدادات المصحف'));
      await tester.pumpAndSettle();
      expect(find.text('التصفح بمفاتيح الصوت'), findsOneWidget);
      await tester.tap(find.text('التصفح بمفاتيح الصوت'));
      await tester.pumpAndSettle();
      expect(s.user.volumeKeyPaging, isTrue);
      expect(interceptCalls, [true]);

      // Close sheet and press volume down (next page) and volume up (previous page).
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();

      await _sendVolumeKey(tester, 'down');
      expect(
        find.byKey(const ValueKey('mushaf-page-number-318')),
        findsOneWidget,
      );

      await _sendVolumeKey(tester, 'up');
      expect(
        find.byKey(const ValueKey('mushaf-page-number-317')),
        findsOneWidget,
      );

      // Leaving the reader releases interception.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(interceptCalls.last, isFalse);

      // On iOS, setting is hidden and interception is never enabled.
      interceptCalls.clear();
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await pumpScreen(tester, s, MushafScreen(key: UniqueKey(), page: 317));
      expect(interceptCalls, isEmpty);
      await tester.tap(find.byTooltip('إعدادات المصحف'));
      await tester.pumpAndSettle();
      expect(find.text('التصفح بمفاتيح الصوت'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    },
  );

  testWidgets('volume keys are not intercepted while recitation is playing', (
    tester,
  ) async {
    _useScreen(tester, const Size(360, 780));
    final interceptCalls = <bool>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      _volumeKeysChannel,
      (call) async {
        if (call.method == 'setIntercept') {
          interceptCalls.add(call.arguments as bool);
        }
        return null;
      },
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      _audioSessionChannel,
      (_) async => null,
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      _justAudioChannel,
      (call) async => <String, Object?>{},
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        _volumeKeysChannel,
        null,
      );
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        _audioSessionChannel,
        null,
      );
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        _justAudioChannel,
        null,
      );
    });

    final s = await _open(tester);
    await tester.runAsync(() => s.user.setVolumeKeyPaging(true));

    await pumpScreen(
      tester,
      s,
      MushafScreen(
        key: UniqueKey(),
        page: 317,
        recitation: (
          reciter: 'nasser-qatami',
          ayahs: const [AyahRef(20, 77)],
          start: 0,
        ),
      ),
    );
    expect(find.byType(RecitationBar), findsOneWidget);
    // Once recitation starts playing, interception must be off.
    expect(interceptCalls.last, isFalse);

    // Volume key while playing does not turn the page.
    await _sendVolumeKey(tester, 'down');
    expect(
      find.byKey(const ValueKey('mushaf-page-number-317')),
      findsOneWidget,
    );

    // Closing the recitation bar re-enables volume key interception.
    await tester.tap(find.byTooltip('إغلاق التلاوة'));
    await tester.pumpAndSettle();
    expect(find.byType(RecitationBar), findsNothing);
    expect(interceptCalls.last, isTrue);

    await _sendVolumeKey(tester, 'down');
    expect(
      find.byKey(const ValueKey('mushaf-page-number-318')),
      findsOneWidget,
    );
  });

  testWidgets(
    'hiding reader controls persists across openings and tap restores',
    (tester) async {
      _useScreen(tester, const Size(360, 780));
      final s = await _open(tester);
      await pumpScreen(tester, s, MushafScreen(key: UniqueKey(), page: 317));

      expect(s.user.readerControlsHidden, isFalse);
      expect(find.byTooltip('إعدادات المصحف'), findsOneWidget);

      // Hide via the explicit switch in "إعدادات المصحف".
      await tester.tap(find.byTooltip('إعدادات المصحف'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('إخفاء شريط التحكم'));
      await tester.pumpAndSettle();
      expect(s.user.readerControlsHidden, isTrue);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      expect(find.byType(Slider), findsNothing);
      expect(
        find.byKey(const ValueKey('mushaf-reader-controls')),
        findsNothing,
      );

      // Reopening a fresh MushafScreen keeps the control bars hidden.
      await pumpScreen(tester, s, MushafScreen(key: UniqueKey(), page: 317));
      expect(find.byType(Slider), findsNothing);
      expect(find.byTooltip('إعدادات المصحف'), findsNothing);
      expect(
        find.byKey(const ValueKey('mushaf-reader-controls')),
        findsNothing,
      );

      // Tapping the page brings the bars back and persists visibility.
      await tester.tapAt(const Offset(2, 390));
      await tester.pumpAndSettle();
      expect(s.user.readerControlsHidden, isFalse);
      expect(find.byType(Slider), findsOneWidget);
      expect(find.byTooltip('إعدادات المصحف'), findsOneWidget);

      // Tapping the page again hides them and persists across reopening.
      await tester.tapAt(const Offset(2, 390));
      await tester.pumpAndSettle();
      expect(s.user.readerControlsHidden, isTrue);

      await pumpScreen(tester, s, MushafScreen(key: UniqueKey(), page: 317));
      expect(find.byType(Slider), findsNothing);
    },
  );

  test(
    'readingMarkers tolerates damaged JSON and out-of-range values',
    () async {
      final s = await openTestServices();
      await s.user.deleteEverything();

      for (final bad in [
        '',
        '{not-json',
        '42',
        '{"page": 1}',
        '[null, "bad", 123]',
        '[{"page": 0, "surahName": "الفاتحة"}, {"page": 605}, {"page": "2"}]',
      ]) {
        await s.user.setSetting('quran_reading_markers', bad);
        expect(s.user.readingMarkers, [null, null, null], reason: bad);
      }

      // Partially damaged array keeps valid slots and drops only damaged ones.
      await s.user.setSetting(
        'quran_reading_markers',
        '[{"page": 317, "surah": 20, "surahName": "طه"}, '
            '{"page": 999, "surahName": "خطأ"}, '
            '{"page": 2, "surah": "x", "surahName": 5}, '
            '{"page": 10, "surahName": "extra"}]',
      );
      final markers = s.user.readingMarkers;
      expect(markers, hasLength(3));
      expect(
        markers[0],
        const ReadingMarker(slot: 0, page: 317, surah: 20, surahName: 'طه'),
      );
      expect(markers[1], isNull);
      expect(
        markers[2],
        const ReadingMarker(slot: 2, page: 2, surah: null, surahName: ''),
      );
    },
  );

  testWidgets(
    '3 reading markers save, replace, delete, jump from reader and Quran home, and fit 360x640 at 1.8x',
    (tester) async {
      _useScreen(tester, const Size(360, 780));
      final s = await _open(tester);
      await pumpScreen(tester, s, MushafScreen(key: UniqueKey(), page: 317));

      // Save page 317 (طه) into slot 1 via "إعدادات المصحف".
      await tester.tap(find.byTooltip('إعدادات المصحف'));
      await tester.pumpAndSettle();
      expect(find.text('علامات الموضع'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('reading-marker-slot-0')));
      await tester.pumpAndSettle();

      expect(s.user.readingMarkers[0]?.page, 317);
      expect(s.user.readingMarkers[0]?.surahName, 'طه');
      // Separate from ayah bookmarks.
      expect(await tester.runAsync(s.user.bookmarks), isEmpty);

      // Close sheet, jump to page 2, save into slot 2, then replace slot 2 with page 604.
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('الانتقال إلى صفحة'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '2');
      await tester.tap(find.text('انتقال'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('إعدادات المصحف'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('reading-marker-slot-1')));
      await tester.pumpAndSettle();
      expect(s.user.readingMarkers[1]?.page, 2);
      expect(s.user.readingMarkers[1]?.surahName, 'البقرة');

      // Jump to slot 1 (page 317) from inside the reader sheet.
      await tester.tap(find.byKey(const ValueKey('reading-marker-slot-0')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('mushaf-page-number-317')),
        findsOneWidget,
      );

      // Replace slot 2 with page 317 and save slot 3, then delete slot 3.
      await tester.tap(find.byTooltip('إعدادات المصحف'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('حفظ الصفحة الحالية في موضع ٢'));
      await tester.pumpAndSettle();
      expect(s.user.readingMarkers[1]?.page, 317);

      await tester.tap(find.byKey(const ValueKey('reading-marker-slot-2')));
      await tester.pumpAndSettle();
      expect(s.user.readingMarkers[2]?.page, 317);

      await tester.tap(find.byTooltip('حذف موضع ٣'));
      await tester.pumpAndSettle();
      expect(s.user.readingMarkers[2], isNull);

      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();

      // Prepare 3 distinct markers and test QuranHomeScreen jump + 360x640 at 1.8x.
      await tester.runAsync(() async {
        await s.user.recordReading(
          const AyahRef(20, 77),
          317,
          DateTime(2026, 12, 25),
        );
        await s.user.setReadingMarker(
          0,
          const ReadingMarker(slot: 0, page: 2, surah: 2, surahName: 'البقرة'),
        );
        await s.user.setReadingMarker(
          1,
          const ReadingMarker(
            slot: 1,
            page: 293,
            surah: 18,
            surahName: 'الكهف',
          ),
        );
        await s.user.setReadingMarker(
          2,
          const ReadingMarker(
            slot: 2,
            page: 604,
            surah: 112,
            surahName: 'الإخلاص',
          ),
        );
      });

      _useScreen(tester, const Size(360, 640), textScale: 1.8);
      await pumpScreen(tester, s, QuranHomeScreen(key: UniqueKey()));
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('quran-home-reading-markers')),
        findsOneWidget,
      );
      expect(find.text('علامات الموضع'), findsOneWidget);
      expect(find.text('سورة البقرة · صفحة ٢'), findsOneWidget);
      expect(find.text('سورة الكهف · صفحة ٢٩٣'), findsOneWidget);
      expect(find.text('سورة الإخلاص · صفحة ٦٠٤'), findsOneWidget);

      // Tap marker 2 (الكهف, page 293) on QuranHomeScreen -> opens reader at page 293.
      await tester.ensureVisible(
        find.byKey(const ValueKey('quran-home-marker-1')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('quran-home-marker-1')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('mushaf-page-number-293')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      // Open "إعدادات المصحف" sheet at 360x640, 1.8x with all 3 markers filled -> no overflow.
      await tester.tap(find.byTooltip('إعدادات المصحف'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
