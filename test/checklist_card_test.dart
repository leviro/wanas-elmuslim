import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/data/app_settings.dart';
import 'package:wanasmuslim/data/checklist.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';
import 'package:wanasmuslim/data/tasks.dart';
import 'package:wanasmuslim/features/adhkar/adhkar_category_screen.dart';
import 'package:wanasmuslim/features/checklist/checklist_card.dart';
import 'package:wanasmuslim/features/quran/mushaf_screen.dart';
import 'package:wanasmuslim/features/tasks/task_history_screen.dart';
import 'package:wanasmuslim/features/tasks/task_setup_screen.dart';
import 'package:wanasmuslim/features/tasbih/tasbih_screen.dart';

import 'support.dart';
import 'package:wanasmuslim/data/prayer/prayer_calculator.dart';
import 'package:wanasmuslim/data/prayer/prayer_config.dart';
import 'package:wanasmuslim/features/prayer/prayer_format.dart';

void main() {
  testWidgets('a ticked task stays in view, then the list moves on', (
    tester,
  ) async {
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(
      tester,
      services,
      const Scaffold(
        body: SingleChildScrollView(child: ChecklistCard(preview: 1)),
      ),
    );
    Future<void> settle() async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 400));
    }

    await settle();
    expect(find.text('صلاة الفجر'), findsOneWidget);
    // The round tick box of the row.
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('prayer:fajr')),
        matching: find.byType(InkResponse),
      ),
    );
    await settle();
    expect(find.text('صلاة الفجر'), findsOneWidget);
    expect(find.text('أذكار بعد الفجر'), findsNothing);

    // The save finishes, then the short pause runs out.
    for (var i = 0; i < 4; i++) {
      await settle();
    }
    expect(find.text('أذكار بعد الفجر'), findsOneWidget);
    expect(find.text('صلاة الفجر'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('header buttons and the choose line open the task screens', (
    tester,
  ) async {
    final services = (await tester.runAsync(openTestServices))!;
    addTearDown(() => tester.runAsync(services.user.close));
    await pumpScreen(
      tester,
      services,
      const Scaffold(body: SingleChildScrollView(child: ChecklistCard())),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('اختر مهام يومك'), findsOneWidget);

    await tester.tap(find.byTooltip('تخصيص'));
    await tester.pumpAndSettle();
    expect(find.byType(TaskSetupScreen), findsOneWidget);
    expect(find.text('مهامي'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('متابعة'));
    await tester.pumpAndSettle();
    expect(find.byType(TaskHistoryScreen), findsOneWidget);
    expect(find.text('متابعة المهام'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // The choose line itself opens the setup screen too.
    await tester.tap(find.text('اختر مهام يومك'));
    await tester.pumpAndSettle();
    expect(find.byType(TaskSetupScreen), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('rows open their category and their link target', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;
    addTearDown(() => tester.runAsync(services.user.close));
    final plain = (await tester.runAsync(() async {
      final categories = await services.adhkar.categories();
      return categories.firstWhere((c) => c.seed == null);
    }))!;
    await tester.runAsync(
      () => services.user.setTasks([
        TaskDef(TaskKind.adhkar, category: plain.id, title: plain.title),
        const TaskDef(TaskKind.tasbih, target: 33),
        const TaskDef(TaskKind.prayer, prayer: PrayerKind.fajr),
      ]),
    );

    await pumpScreen(
      tester,
      services,
      const Scaffold(
        body: SingleChildScrollView(child: ChecklistCard(preview: 10)),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    // A category task opens its adhkar category.
    await tester.tap(find.text(plain.title));
    await tester.pumpAndSettle();
    expect(find.byType(AdhkarCategoryScreen), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // A link task opens through the link router (tasbih here).
    await tester.tap(find.text('السبحة: ٣٣'));
    await tester.pumpAndSettle();
    expect(find.byType(TasbihScreen), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // Daily ayah and daily dhikr are always listed and tap through.
    await tester.ensureVisible(find.text('عرض الكل'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('عرض الكل'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey(kDailyAyahCheck)), findsOneWidget);
    expect(find.byKey(const ValueKey(kDailyDhikrCheck)), findsOneWidget);

    await tester.ensureVisible(find.text('آية اليوم'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('آية اليوم'));
    await tester.pumpAndSettle();
    expect(find.byType(MushafScreen), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('ذكر اليوم'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ذكر اليوم'));
    await tester.pumpAndSettle();
    expect(find.byType(AdhkarCategoryScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('no overflow at 320 dp and 1.5x text in light and dark', (
    tester,
  ) async {
    final services = (await tester.runAsync(openTestServices))!;
    addTearDown(() => tester.runAsync(services.user.close));

    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    Widget scaled(Widget screen) => MediaQuery(
      data: const MediaQueryData(
        size: Size(320, 568),
        textScaler: TextScaler.linear(1.5),
      ),
      child: screen,
    );

    for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
      await tester.runAsync(() => services.user.setThemeMode(mode));
      await pumpScreen(
        tester,
        services,
        scaled(
          const Scaffold(
            body: SingleChildScrollView(child: ChecklistCard(preview: 10)),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: '$mode');
    }
    // The card's reads finish in turn, some in the fake zone; let them all
    // through before the screen goes.
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'checklist locks prayer and after-prayer adhkar before prayer time and unlocks at prayer time',
    (tester) async {
      final day = DateTime(2026, 12, 25);
      final dhuhrTime = prayerDayFor(
        const PrayerConfig(),
        day,
      ).times[PrayerKind.dhuhr]!;

      var now = dhuhrTime.subtract(const Duration(seconds: 1));

      final services = (await tester.runAsync(
        () => openTestServices(clock: () => now),
      ))!;
      addTearDown(() => tester.runAsync(services.user.close));

      await tester.runAsync(
        () => services.user.setTasks(const [
          TaskDef(TaskKind.prayer, prayer: PrayerKind.dhuhr),
          TaskDef(TaskKind.afterPrayerAdhkar, prayer: PrayerKind.dhuhr),
        ]),
      );

      await pumpScreen(
        tester,
        services,
        const Scaffold(
          body: SingleChildScrollView(child: ChecklistCard(preview: 10)),
        ),
      );

      Future<void> settle() async {
        for (var i = 0; i < 3; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pump(const Duration(milliseconds: 400));
        }
      }

      await settle();

      final dhuhrRow = find.byKey(const ValueKey('prayer:dhuhr'));
      final afterDhuhrRow = find.byKey(const ValueKey('after:dhuhr'));
      expect(dhuhrRow, findsOneWidget);
      expect(afterDhuhrRow, findsOneWidget);

      // Both rows stay visible with the Arabic time hint and cannot be toggled.
      final hint = 'متاح عند ${formatPrayerTime(dhuhrTime)}';
      expect(
        find.descendant(of: dhuhrRow, matching: find.text(hint)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: afterDhuhrRow, matching: find.text(hint)),
        findsOneWidget,
      );

      await tester.tap(
        find.descendant(of: dhuhrRow, matching: find.byType(InkResponse)),
      );
      await tester.tap(
        find.descendant(of: afterDhuhrRow, matching: find.byType(InkResponse)),
      );
      await settle();

      final before = (await tester.runAsync(
        () => services.user.checkedItems(day),
      ))!;
      expect(before, isNot(contains('prayer:dhuhr')));
      expect(before, isNot(contains('after:dhuhr')));

      // Dhuhr arrives: timer ticks and unlocks both rows.
      now = dhuhrTime;
      await tester.pump(const Duration(seconds: 1));
      await settle();

      expect(
        find.descendant(of: dhuhrRow, matching: find.text(hint)),
        findsNothing,
      );

      await tester.tap(
        find.descendant(of: dhuhrRow, matching: find.byType(InkResponse)),
      );
      await tester.tap(
        find.descendant(of: afterDhuhrRow, matching: find.byType(InkResponse)),
      );
      await settle();

      final after = (await tester.runAsync(
        () => services.user.checkedItems(day),
      ))!;
      expect(after, contains('prayer:dhuhr'));
      expect(after, contains('after:dhuhr'));

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'between midnight and Fajr, checklist logs yesterday\'s Isha under yesterday',
    (tester) async {
      final yesterday = DateTime(2026, 12, 24);
      final calendarToday = DateTime(2026, 12, 25);
      // 01:30 AM on Dec 25, well before Fajr (~05:16).
      final beforeFajr = DateTime(2026, 12, 25, 1, 30);

      final services = (await tester.runAsync(
        () => openTestServices(clock: () => beforeFajr),
      ))!;
      addTearDown(() => tester.runAsync(services.user.close));

      await pumpScreen(
        tester,
        services,
        const Scaffold(
          body: SingleChildScrollView(child: ChecklistCard(preview: 15)),
        ),
      );
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump(const Duration(milliseconds: 400));
      }

      final ishaCheckbox = find.descendant(
        of: find.byKey(const ValueKey('prayer:isha')),
        matching: find.byType(InkResponse),
      );
      expect(ishaCheckbox, findsOneWidget);
      await tester.ensureVisible(ishaCheckbox);
      await tester.pump();
      await tester.tap(ishaCheckbox);
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump(const Duration(milliseconds: 400));
      }

      expect(
        (await tester.runAsync(() => services.user.checkedItems(yesterday)))!,
        contains('prayer:isha'),
      );
      expect(
        (await tester.runAsync(
          () => services.user.checkedItems(calendarToday),
        ))!,
        isNot(contains('prayer:isha')),
      );

      await tester.pumpWidget(const SizedBox());
    },
  );
}
