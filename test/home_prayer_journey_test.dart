import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/core/dates.dart';
import 'package:wanasmuslim/data/quran_models.dart';
import 'package:wanasmuslim/data/user_store.dart';
import 'package:wanasmuslim/features/adhkar/adhkar_home_screen.dart';
import 'package:wanasmuslim/features/checklist/checklist_card.dart';
import 'package:wanasmuslim/features/home/daily_card.dart';
import 'package:wanasmuslim/features/home/home_screen.dart';
import 'package:wanasmuslim/features/journey/achievements.dart';
import 'package:wanasmuslim/features/journey/journey_screen.dart';
import 'package:wanasmuslim/features/prayer/prayer_screen.dart';
import 'package:wanasmuslim/features/qibla/qibla_screen.dart';
import 'package:wanasmuslim/features/tasbih/tasbih_screen.dart';

import 'support.dart';

void main() {
  final DateTime fixedNow = DateTime(2026, 12, 25, 9, 30);

  void mockCompass(WidgetTester tester) {
    const EventChannel channel = EventChannel('wanas/compass');
    tester.binding.defaultBinaryMessenger.setMockStreamHandler(
      channel,
      MockStreamHandler.inline(
        onListen: (_, events) => events.success({'heading': 0.0, 'poor': true}),
      ),
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockStreamHandler(
        channel,
        null,
      ),
    );
  }

  testWidgets('home puts adhkar and tasbih under the prayer card', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 1800);
    addTearDown(tester.view.reset);
    mockCompass(tester);
    final services = (await tester.runAsync(
      () => openTestServices(clock: () => fixedNow),
    ))!;
    addTearDown(() => tester.runAsync(services.user.close));

    await pumpScreen(tester, services, const HomeScreen());

    expect(find.text('الأذكار'), findsOneWidget);
    expect(find.text('التسبيح'), findsOneWidget);
    expect(find.byTooltip('القبلة'), findsOneWidget);
    expect(find.byKey(const ValueKey('wird-empty-card')), findsOneWidget);

    // The quick row sits between the prayer card and the dynamic sections.
    final double quickTop = tester.getTopLeft(find.text('الأذكار')).dy;
    final double checklistTop = tester
        .getTopLeft(find.byType(ChecklistCard))
        .dy;
    final double wirdTop = tester.getTopLeft(find.text('وِردك')).dy;
    final double dailyTop = tester.getTopLeft(find.byType(DailyCard)).dy;
    expect(quickTop, lessThan(checklistTop));
    // Wird comes right after the daily checklist card, before the daily card.
    expect(checklistTop, lessThan(wirdTop));
    expect(wirdTop, lessThan(dailyTop));

    // Empty wird card explains the idea and opens the form.
    await tester.tap(find.text('إضافة هدف'));
    await tester.pumpAndSettle();
    expect(find.text('إضافة وِرد'), findsOneWidget);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();

    // Quick entries open their screens.
    await tester.tap(find.text('الأذكار'));
    await tester.pumpAndSettle();
    expect(find.byType(AdhkarHomeScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('التسبيح'));
    await tester.pumpAndSettle();
    expect(find.byType(TasbihScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Header Qibla button opens QiblaScreen.
    await tester.tap(find.byTooltip('القبلة'));
    await tester.pumpAndSettle();
    expect(find.byType(QiblaScreen), findsOneWidget);
  });

  testWidgets(
    'prayer location buttons split evenly and mosques is full width',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 640);
      addTearDown(tester.view.reset);
      final services = (await tester.runAsync(
        () => openTestServices(clock: () => fixedNow),
      ))!;
      addTearDown(() => tester.runAsync(services.user.close));

      await pumpScreen(tester, services, const PrayerScreen());
      await tester.scrollUntilVisible(
        find.text('المساجد القريبة'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      final Rect city = tester.getRect(
        find.widgetWithText(OutlinedButton, 'اختيار مدينة'),
      );
      final Rect location = tester.getRect(
        find.widgetWithText(OutlinedButton, 'موقعي الحالي'),
      );
      final Rect mosques = tester.getRect(
        find.widgetWithText(OutlinedButton, 'المساجد القريبة'),
      );
      expect(city.top, closeTo(location.top, 0.5));
      expect(city.width, closeTo(location.width, 0.5));
      expect(mosques.top, greaterThan(city.bottom));
      expect(mosques.width, greaterThan(city.width * 1.6));
    },
  );

  testWidgets('prayer location buttons stack at large text', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final services = (await tester.runAsync(
      () => openTestServices(clock: () => fixedNow),
    ))!;
    addTearDown(() => tester.runAsync(services.user.close));

    await pumpScreen(tester, services, const PrayerScreen());
    await tester.scrollUntilVisible(
      find.text('المساجد القريبة'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    final Rect city = tester.getRect(
      find.widgetWithText(OutlinedButton, 'اختيار مدينة'),
    );
    final Rect location = tester.getRect(
      find.widgetWithText(OutlinedButton, 'موقعي الحالي'),
    );
    final Rect mosques = tester.getRect(
      find.widgetWithText(OutlinedButton, 'المساجد القريبة'),
    );
    expect(location.top, greaterThan(city.bottom));
    expect(mosques.top, greaterThan(location.bottom));
    expect(city.width, closeTo(location.width, 0.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('achievements grow with stored data and each has 8 levels', (
    tester,
  ) async {
    final services = (await tester.runAsync(
      () => openTestServices(clock: () => fixedNow),
    ))!;
    addTearDown(() => tester.runAsync(services.user.close));

    final List<Achievement> list = (await tester.runAsync(() async {
      await services.user.setChecked('adhkar:morning', fixedNow, true);
      await services.user.setChecked(
        'adhkar:morning',
        fixedNow.subtract(const Duration(days: 1)),
        true,
      );
      await services.user.setChecked('fast', fixedNow, true);
      await services.user.setPrayerAnswer(fixedNow, 'fajr', 'mosque', null);
      await services.user.addDhikr('tasbih', fixedNow, 50);
      await services.user.recordReading(const AyahRef(2, 255), 42, fixedNow);
      await services.user.addWird('وردي', 10);
      final Wird wird = (await services.user.wirds(fixedNow)).single;
      await services.user.addWirdProgress(wird.id, fixedNow, 3);
      return achievements(services.user, fixedNow, weeksWon: 2);
    }))!;

    expect(list.length, greaterThan(6));
    for (final Achievement a in list) {
      expect(a.levels.length, greaterThanOrEqualTo(5), reason: a.title);
      expect(a.levels.length, greaterThanOrEqualTo(8), reason: a.title);
      expect(a.next, anyOf(isNull, greaterThan(a.value)), reason: a.title);
      for (var i = 1; i < a.levels.length; i++) {
        expect(a.levels[i], greaterThan(a.levels[i - 1]), reason: a.title);
      }
    }

    Achievement byTitle(String title) =>
        list.firstWhere((a) => a.title == title);
    expect(byTitle('تحديات أسبوعية أتممتها').value, 2);
    expect(byTitle('صلوات في المسجد').value, 1);
    expect(byTitle('تسبيحات على السبحة').value, 50);
    expect(byTitle('أذكار عدّدتها').value, greaterThanOrEqualTo(50));
    expect(byTitle('أيام فيها أذكار').value, greaterThanOrEqualTo(1));
    expect(byTitle('أيام أذكار الصباح والمساء').value, 2);
    expect(byTitle('صفحات مختلفة من المصحف').value, greaterThanOrEqualTo(1));
    expect(byTitle('أيام قرأت فيها').value, greaterThanOrEqualTo(1));
    expect(byTitle('مرات تقدّم وردك').value, greaterThanOrEqualTo(1));
    expect(byTitle('أيام دوّنت فيها').value, greaterThanOrEqualTo(2));
    expect(byTitle('أيام صمتها هذا العام').value, greaterThanOrEqualTo(1));
    expect(byTitle('تسبيحات على السبحة').level, 2);
  });

  testWidgets('journey shows compact 3-column tiles and opens levels', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.reset);
    final services = (await tester.runAsync(
      () => openTestServices(clock: () => fixedNow),
    ))!;
    addTearDown(() => tester.runAsync(services.user.close));
    await tester.runAsync(() async {
      await services.user.addDhikr('tasbih', fixedNow, 100);
      await services.user.addWird('وردي', 10);
      final Wird wird = (await services.user.wirds(fixedNow)).single;
      await services.user.addWirdProgress(wird.id, fixedNow, 1);
    });

    await pumpScreen(tester, services, const JourneyScreen());
    final Finder tiles = find.byWidgetPredicate(
      (Widget w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('achievement-'),
    );
    expect(tiles, findsWidgets);

    final List<Rect> rects = [
      for (final Element e in tiles.evaluate())
        tester.getRect(find.byElementPredicate((x) => x == e)),
    ];
    expect(rects.length, greaterThan(6));
    expect(rects[0].top, closeTo(rects[1].top, 0.5));
    expect(rects[0].top, closeTo(rects[2].top, 0.5));
    expect(rects[3].top, greaterThan(rects[0].bottom));
    expect(rects[0].width, lessThan(120));

    // Tap a tile to see its levels and what remains.
    final Finder firstTile = find.byKey(
      const ValueKey('achievement-أيام متتالية على فرائضك'),
    );
    await tester.ensureVisible(firstTile);
    await tester.pumpAndSettle();
    await tester.tap(firstTile);
    await tester.pumpAndSettle();
    expect(find.textContaining('المستوى'), findsWidgets);
    expect(find.textContaining('بقي'), findsWidgets);
    expect(find.byType(ListTile), findsAtLeastNWidgets(5));
    // All eight level steps are in the scrollable list.
    await tester.scrollUntilVisible(
      find.textContaining('المستوى ${arabicDigits(9)}'),
      80,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty wird card and level sheet fit 360x640 at 1.8 text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final services = (await tester.runAsync(
      () => openTestServices(clock: () => fixedNow),
    ))!;
    addTearDown(() => tester.runAsync(services.user.close));

    await pumpScreen(tester, services, const HomeScreen());
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('wird-empty-card')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('إضافة هدف'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await pumpScreen(tester, services, const JourneyScreen());
    final Finder firstTile = find.byKey(
      const ValueKey('achievement-أيام متتالية على فرائضك'),
    );
    await tester.ensureVisible(firstTile);
    await tester.pumpAndSettle();
    await tester.tap(firstTile);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (var i = 0; i < 4; i++) {
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('journey achievements become one column at large text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final services = (await tester.runAsync(
      () => openTestServices(clock: () => fixedNow),
    ))!;
    addTearDown(() => tester.runAsync(services.user.close));

    await pumpScreen(tester, services, const JourneyScreen());
    final Finder tiles = find.byWidgetPredicate(
      (Widget w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('achievement-'),
    );
    final List<Rect> rects = [
      for (final Element e in tiles.evaluate())
        tester.getRect(find.byElementPredicate((x) => x == e)),
    ];
    expect(rects[1].top, greaterThan(rects[0].bottom));
    expect(rects[0].width, greaterThan(280));
    for (var i = 0; i < 5; i++) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}
