import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/data/app_settings.dart';
import 'package:wanasmuslim/data/checklist.dart';
import 'package:wanasmuslim/data/tasks.dart';
import 'package:wanasmuslim/features/tasks/task_history_screen.dart';

import 'support.dart';

void main() {
  testWidgets('history counts due days only, with today and 7-day shares', (
    tester,
  ) async {
    final services = (await tester.runAsync(openTestServices))!;
    addTearDown(() => tester.runAsync(services.user.close));
    // Tall enough to build every row.
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    // Clock in support is Friday 2026-12-25.
    final friday = DateTime(2026, 12, 25);
    final thursday = DateTime(2026, 12, 24);

    await tester.runAsync(() async {
      // In use for longer than the window, so every day in it counts.
      await services.user.setSetting(
        'first_launch',
        '${DateTime(2026, 10).millisecondsSinceEpoch}',
      );
      await services.user.setTasks(const [
        TaskDef(TaskKind.morningAdhkar),
        TaskDef(
          TaskKind.custom,
          number: 1,
          title: 'مهمتي',
          weekdays: {DateTime.friday},
        ),
      ]);
      await services.user.setChecked('task:1', friday, true);
      // Checked on a day it is not due: must not count.
      await services.user.setChecked('task:1', thursday, true);
      await services.user.setChecked('adhkar:morning', friday, true);
      await services.user.setChecked('adhkar:morning', thursday, true);
      await services.user.addWird('وردي', 1);
      final wirds = await services.user.wirds(friday);
      await services.user.addWirdProgress(wirds.single.id, friday, 1);
      await services.user.addWirdProgress(wirds.single.id, thursday, 1);
      await services.user.setChecked(kDailyAyahCheck, friday, true);
      await services.user.setChecked(kDailyDhikrCheck, friday, true);
    });

    await pumpScreen(tester, services, const TaskHistoryScreen());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    // Today: the 7 obligations + custom (Friday) + wird + daily ayah & dhikr;
    // morning, custom, wird, daily ayah and daily dhikr done.
    expect(find.text('اليوم: ٥ من ١١'), findsOneWidget);
    // Last 7 days: due 49 (obligations) + 1 (custom) + 7 (wird) + 14 (daily) = 71,
    // done 2 + 1 + 2 + 2 = 7.
    expect(find.text('آخر ٧ أيام: ٧ من ٧١'), findsOneWidget);
    // Per-row due counts: custom only on the 5 Fridays of the window.
    expect(find.text('١ من ٥'), findsOneWidget);
    // Morning (2 of 30) and the wird (2 of 30).
    expect(find.text('٢ من ٣٠'), findsNWidgets(2));
    // Daily ayah and daily dhikr rows (each 1 of 30).
    expect(find.text('آية اليوم'), findsOneWidget);
    expect(find.text('ذكر اليوم'), findsOneWidget);
    expect(find.text('١ من ٣٠'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('days before the app was used are not days missed', (
    tester,
  ) async {
    final services = (await tester.runAsync(openTestServices))!;
    addTearDown(() => tester.runAsync(services.user.close));
    await tester.runAsync(() async {
      await services.user.setTasks(const [TaskDef(TaskKind.morningAdhkar)]);
      await services.user.setChecked(
        'adhkar:morning',
        DateTime(2026, 12, 24),
        true,
      );
    });

    await pumpScreen(tester, services, const TaskHistoryScreen());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    // 2 active days * (7 obligations + 2 daily items) = 18 due.
    expect(find.text('آخر ٧ أيام: ١ من ١٨'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('no overflow at 320 dp and 1.5x text in light and dark', (
    tester,
  ) async {
    final services = (await tester.runAsync(openTestServices))!;
    addTearDown(() => tester.runAsync(services.user.close));
    await tester.runAsync(
      () => services.user.setTasks(const [TaskDef(TaskKind.morningAdhkar)]),
    );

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
      await pumpScreen(tester, services, scaled(const TaskHistoryScreen()));
      expect(tester.takeException(), isNull, reason: '$mode');
      for (var i = 0; i < 4; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -300));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$mode step $i');
      }
    }
    await tester.pumpWidget(const SizedBox());
  });
}
