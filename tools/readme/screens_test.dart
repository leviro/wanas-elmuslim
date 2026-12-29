/// Renders the screens shown in the README, with sample data, so that no
/// picture comes from a real phone. Run it through tools/readme/build.py.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/app/app.dart';
import 'package:wanasmuslim/app/app_scope.dart';
import 'package:wanasmuslim/data/app_settings.dart';
import 'package:wanasmuslim/data/companion.dart';
import 'package:wanasmuslim/data/content_database.dart';
import 'package:wanasmuslim/data/official_pages.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';
import 'package:wanasmuslim/data/quran_models.dart';
import 'package:wanasmuslim/data/tasks.dart';
import 'package:wanasmuslim/features/adhkar/adhkar_category_screen.dart';
import 'package:wanasmuslim/features/calendar/hijri_calendar_screen.dart';
import 'package:wanasmuslim/features/companion/follow_up_screen.dart';
import 'package:wanasmuslim/features/home/home_screen.dart';
import 'package:wanasmuslim/features/prayer/prayer_screen.dart';
import 'package:wanasmuslim/features/quran/mushaf_screen.dart';
import 'package:wanasmuslim/features/tasbih/tasbih_screen.dart';
import 'package:wanasmuslim/theme/app_theme.dart';

import '../../test/support.dart';

/// The README shows a tall phone. Google Play takes nothing taller than 2:1,
/// so tools/readme/store.py asks for a shorter one.
final Size _screen = Size(
  360,
  double.parse(Platform.environment['SHOT_HEIGHT'] ?? '780'),
);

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
  // The icons come with the SDK: `flutter test` sets FLUTTER_ROOT.
  await load('MaterialIcons', [
    '${Platform.environment['FLUTTER_ROOT']}'
        '/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]);
}

void main() {
  final out = Directory(Platform.environment['SHOT_DIR'] ?? 'build/readme')
    ..createSync(recursive: true);

  Future<void> shoot(
    WidgetTester tester,
    String name,
    DateTime now,
    Future<Widget> Function(AppScope data) screen, {
    QuranViewMode? view,
  }) async {
    await tester.runAsync(_loadFonts);
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = _screen * 3;
    debugDisableShadows = false;
    addTearDown(tester.view.reset);

    final services = (await tester.runAsync(
      () => openTestServices(clock: () => now),
    ))!;
    final pages = (await tester.runAsync(
      () => OfficialPages.load(rootBundle),
    ))!;
    final manifest = ContentManifest.parse(
      File('assets/content/manifest.json').readAsStringSync(),
    );
    AppScope scope(Widget child) => AppScope(
      quran: services.quran,
      adhkar: services.adhkar,
      user: services.user,
      manifest: manifest,
      pages: pages,
      recitations: services.scope(const SizedBox()).recitations,
      clock: () => now,
      child: child,
    );
    final data = scope(const SizedBox.shrink());
    final home = (await tester.runAsync(() async {
      await data.user.setGender(Gender.man);
      if (view != null) await data.user.setQuranViewMode(view);
      await data.user.recordReading(const AyahRef(18, 1), 293, now);
      for (final task in data.user.tasks.take(3)) {
        await data.user.setChecked(task.id, now, true);
      }
      return screen(data);
    }))!;

    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: WanasApp(scope: scope, user: services.user, home: home),
      ),
    );
    // Data loads and images decode outside the test's fake clock.
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() async {
        for (final element in find.byType(Image).evaluate()) {
          await precacheImage((element.widget as Image).image, element);
        }
        await Future<void>.delayed(const Duration(milliseconds: 150));
      });
      await tester.pump(const Duration(milliseconds: 400));
    }
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File(
        '${out.path}/$name.png',
      ).writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    debugDisableShadows = true;
  }

  final morning = DateTime(2026, 12, 25, 9, 30);

  testWidgets('home', (tester) async {
    await shoot(tester, 'home', morning, (_) async => const HomeScreen());
  });
  testWidgets('mushaf', (tester) async {
    await shoot(
      tester,
      'mushaf',
      morning,
      (_) async => const MushafScreen(page: 293),
    );
  });
  testWidgets('tajweed', (tester) async {
    await shoot(
      tester,
      'tajweed',
      morning,
      (_) async => const MushafScreen(page: 293),
      view: QuranViewMode.page,
    );
  });
  testWidgets('adhkar', (tester) async {
    await shoot(tester, 'adhkar', morning, (data) async {
      final all = await data.adhkar.categories();
      return AdhkarCategoryScreen(
        category: all.firstWhere((c) => c.seed == 'morning'),
      );
    });
  });
  testWidgets('tasbih', (tester) async {
    await shoot(tester, 'tasbih', morning, (_) async => const TasbihScreen());
  });
  testWidgets('calendar', (tester) async {
    await shoot(
      tester,
      'calendar',
      morning,
      (_) async => const HijriCalendarScreen(),
    );
  });
  testWidgets('follow-up', (tester) async {
    await shoot(
      tester,
      'follow-up',
      DateTime(2026, 12, 25, 12, 30),
      (_) async => FollowUpScreen(prayer: PrayerKind.dhuhr, day: morning),
    );
  });
  testWidgets('prayer', (tester) async {
    await shoot(tester, 'prayer', morning, (_) async => const PrayerScreen());
  });
}
