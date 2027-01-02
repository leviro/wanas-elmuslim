import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/features/adhkar/adhkar_ring.dart';
import 'package:wanasmuslim/data/daily.dart';
import 'package:wanasmuslim/data/checklist.dart';
import 'package:wanasmuslim/features/adhkar/adhkar_category_screen.dart';
import 'package:wanasmuslim/features/checklist/checklist_card.dart';
import 'package:wanasmuslim/features/home/daily_card.dart';
import 'package:wanasmuslim/features/journey/achievements.dart';
import 'package:wanasmuslim/features/share/share_image.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  test('each date has its ayah, and the list comes round', () {
    final day = DateTime(2026, 12, 28);
    expect(ayahOfDay(day), ayahOfDay(DateTime(2026, 12, 28, 23)));
    expect(ayahOfDay(day), isNot(ayahOfDay(DateTime(2026, 12, 29))));
    expect(
      ayahOfDay(day.add(Duration(days: kDailyAyat.length))),
      ayahOfDay(day),
    );
  });

  testWidgets('the day\'s ayah goes out as a picture', (tester) async {
    final temp = Directory.systemTemp.createTempSync('wanas-share');
    addTearDown(() => temp.deleteSync(recursive: true));
    final shared = <Object?>[];
    void mock(String name, Future<Object?> Function(MethodCall) handler) {
      final channel = MethodChannel(name);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        handler,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
    }

    mock('plugins.flutter.io/path_provider', (_) async => temp.path);
    mock('dev.fluttercommunity.plus/share', (call) async {
      shared.add(call.arguments);
      return 'ok';
    });

    final day = DateTime(2026, 12, 28, 9);
    final services = (await tester.runAsync(
      () => openTestServices(clock: () => day),
    ))!;
    await pumpScreen(
      tester,
      services,
      const Scaffold(body: SingleChildScrollView(child: DailyCard())),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(find.text('آية اليوم'), findsOneWidget);
    expect(find.text('ذكر اليوم'), findsOneWidget);

    await tester.tap(find.byTooltip('مشاركة آية اليوم'));
    await tester.pumpAndSettle();
    expect(find.byType(ShareImagePreview), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('مشاركة الصورة'));
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await tester.pumpAndSettle();
    final ref = ayahOfDay(day);
    expect(shared, hasLength(1));
    expect('${shared.single}', contains('ayah-${ref.surah}-${ref.ayah}.png'));
  });

  testWidgets('the ayah marked read becomes one line and a done task', (
    tester,
  ) async {
    final day = DateTime(2026, 12, 28, 9);
    final services = (await tester.runAsync(
      () => openTestServices(clock: () => day),
    ))!;
    Future<void> settle() async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
    }

    await pumpScreen(
      tester,
      services,
      const Scaffold(
        body: SingleChildScrollView(
          child: Column(children: [DailyCard(), ChecklistCard(preview: 40)]),
        ),
      ),
    );
    await settle();
    expect(find.text('قرأت آية اليوم'), findsNothing);

    await tester.runAsync(() => tester.tap(find.text('قرأتها')));
    await settle();
    expect(find.text('قرأت آية اليوم'), findsOneWidget);
    // The card no longer carries the title: the one left is the task's.
    expect(find.text('آية اليوم'), findsOneWidget);
    final checked = await tester.runAsync(
      () => services.user.checkedItems(day),
    );
    expect(checked, contains(kDailyAyahCheck));
  });

  testWidgets('daily dhikr marks read with undo and auto-counts on counter', (
    tester,
  ) async {
    // 01:30 AM before Fajr -> logicalDay is 2026-12-27.
    final beforeFajr = DateTime(2026, 12, 28, 1, 30);
    final logical = DateTime(2026, 12, 27);
    final services = (await tester.runAsync(
      () => openTestServices(clock: () => beforeFajr),
    ))!;
    addTearDown(() => tester.runAsync(services.user.close));

    Future<void> settle() async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
    }

    await pumpScreen(
      tester,
      services,
      const Scaffold(
        body: SingleChildScrollView(
          child: Column(children: [DailyCard(), ChecklistCard(preview: 40)]),
        ),
      ),
    );
    await settle();

    // Both daily ayah and daily dhikr are already on the checklist before done.
    expect(find.byKey(const ValueKey(kDailyAyahCheck)), findsOneWidget);
    expect(find.byKey(const ValueKey(kDailyDhikrCheck)), findsOneWidget);

    // Mark daily dhikr read from the card button, then undo.
    await tester.runAsync(() => tester.tap(find.text('قرأته')));
    await settle();
    expect(find.text('قرأت ذكر اليوم'), findsOneWidget);
    expect(
      (await tester.runAsync(() => services.user.checkedItems(logical)))!,
      contains(kDailyDhikrCheck),
    );

    // Achievement "أيام دوّنت فيها" counts the logged logical day.
    final list = (await tester.runAsync(
      () => achievements(services.user, logical, weeksWon: 0),
    ))!;
    expect(
      list.firstWhere((a) => a.title == 'أيام دوّنت فيها').value,
      greaterThanOrEqualTo(1),
    );

    await tester.runAsync(() => tester.tap(find.byTooltip('لم أقرأه')));
    await settle();
    expect(find.text('قرأته'), findsOneWidget);
    expect(
      (await tester.runAsync(() => services.user.checkedItems(logical)))!,
      isNot(contains(kDailyDhikrCheck)),
    );

    // Open adhkar screen from the daily card and complete the dhikr's counter.
    final daily = (await tester.runAsync(
      () => dhikrOfDay(services.adhkar, logical),
    ))!;
    await tester.tap(
      find
          .descendant(
            of: find.byType(DailyCard),
            matching: find.text('ذكر اليوم'),
          )
          .first,
    );
    await settle();
    expect(find.byType(AdhkarCategoryScreen), findsOneWidget);

    final int target = daily.dhikr.count <= 0 ? 1 : daily.dhikr.count;
    // Tap the counter ring to reach target (when target is large, seed count-1).
    if (target > 1) {
      await tester.runAsync(
        () => services.user.addDhikr(daily.dhikr.id, logical, target - 1),
      );
      await settle();
    }
    await tester.tap(
      find.byWidgetPredicate((w) => w is AdhkarProgressRing && w.size > 100),
    );
    await settle();

    expect(
      (await tester.runAsync(() => services.user.checkedItems(logical)))!,
      contains(kDailyDhikrCheck),
    );

    await tester.pageBack();
    await settle();
    expect(find.text('قرأت ذكر اليوم'), findsOneWidget);
  });
}
