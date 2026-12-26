import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/data/app_settings.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';
import 'package:wanasmuslim/data/tasks.dart';
import 'package:wanasmuslim/features/tasks/task_setup_screen.dart';

import 'support.dart';

void main() {
  testWidgets('choosing and removing tasks persists, quran stepper works', (
    tester,
  ) async {
    final services = (await tester.runAsync(openTestServices))!;
    addTearDown(() => tester.runAsync(services.user.close));

    await pumpScreen(tester, services, const TaskSetupScreen());
    expect(find.text('مهامي'), findsOneWidget);

    // The obligations are fixed; the recommended adhkar can be turned off.
    expect(find.text('ثابتة في قائمتك كل يوم'), findsOneWidget);
    expect(find.text('أذكار الصباح'), findsNothing);
    await tester.tap(find.text('أذكار النوم'));
    await tester.pumpAndSettle();
    var tasks = (await tester.runAsync(() async => services.user.tasks))!;
    expect(tasks.any((t) => t.kind == TaskKind.sleepAdhkar), isFalse);
    final chosen = await tester.runAsync(() async => services.user.tasksChosen);
    expect(chosen, isTrue);

    await tester.tap(find.text('أذكار النوم'));
    await tester.pumpAndSettle();
    tasks = (await tester.runAsync(() async => services.user.tasks))!;
    expect(tasks.first.id, 'prayer:fajr');
    expect(tasks.last.kind, TaskKind.sleepAdhkar);

    // After-prayer fajr chip is on by default; tapping it removes the task.
    await tester.ensureVisible(find.text('الفجر').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('الفجر').first);
    await tester.pumpAndSettle();
    tasks = (await tester.runAsync(() async => services.user.tasks))!;
    expect(
      tasks.any(
        (t) =>
            t.kind == TaskKind.afterPrayerAdhkar && t.prayer == PrayerKind.fajr,
      ),
      isFalse,
    );

    // Quran: switch on defaults to 2 pages, stepper changes the target.
    await tester.scrollUntilVisible(find.text('ورد القرآن'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('ورد القرآن'));
    await tester.pumpAndSettle();
    tasks = (await tester.runAsync(() async => services.user.tasks))!;
    expect(tasks.singleWhere((t) => t.kind == TaskKind.quran).target, 2);

    await tester.tap(find.byTooltip('زيادة'));
    await tester.pumpAndSettle();
    tasks = (await tester.runAsync(() async => services.user.tasks))!;
    expect(tasks.singleWhere((t) => t.kind == TaskKind.quran).target, 3);

    await tester.tap(find.byTooltip('إنقاص'));
    await tester.pumpAndSettle();
    tasks = (await tester.runAsync(() async => services.user.tasks))!;
    expect(tasks.singleWhere((t) => t.kind == TaskKind.quran).target, 2);

    // Tasbih: switch on, then pick a count.
    await tester.scrollUntilVisible(find.text('تتبع السبحة'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('تتبع السبحة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('١٠٠'));
    await tester.pumpAndSettle();
    tasks = (await tester.runAsync(() async => services.user.tasks))!;
    expect(tasks.singleWhere((t) => t.kind == TaskKind.tasbih).target, 100);

    // Nothing done here took an obligation away.
    expect(tasks.where((t) => t.mandatory), hasLength(kMandatoryTasks.length));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('custom task: add with weekdays, edit, delete', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;
    addTearDown(() => tester.runAsync(services.user.close));

    await pumpScreen(tester, services, const TaskSetupScreen());

    await tester.scrollUntilVisible(find.text('إضافة'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('إضافة'));
    await tester.pumpAndSettle();
    expect(find.text('إضافة مهمة'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'اسم المهمة'),
      'مهمتي الخاصة',
    );
    // Drop Friday (5) from the weekdays.
    await tester.tap(find.text('الجمعة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();

    var tasks = (await tester.runAsync(() async => services.user.tasks))!;
    final custom = tasks.singleWhere((t) => t.kind == TaskKind.custom);
    expect(custom.title, 'مهمتي الخاصة');
    expect(custom.number, 1);
    expect(custom.weekdays, isNot(contains(DateTime.friday)));
    expect(custom.weekdays, contains(DateTime.saturday));

    // Edit the name.
    await tester.tap(find.byTooltip('تعديل'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'اسم المهمة'),
      'مهمتي المعدلة',
    );
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    tasks = (await tester.runAsync(() async => services.user.tasks))!;
    expect(
      tasks.singleWhere((t) => t.kind == TaskKind.custom).title,
      'مهمتي المعدلة',
    );

    // Delete it.
    await tester.tap(find.byTooltip('حذف'));
    await tester.pumpAndSettle();
    tasks = (await tester.runAsync(() async => services.user.tasks))!;
    expect(tasks.any((t) => t.kind == TaskKind.custom), isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('adding an adhkar section skips seed-covered categories', (
    tester,
  ) async {
    final services = (await tester.runAsync(openTestServices))!;
    addTearDown(() => tester.runAsync(services.user.close));
    final categories = (await tester.runAsync(
      () => services.adhkar.categories(),
    ))!;
    final plain = categories.firstWhere((c) => c.seed == null);
    final seeded = categories.firstWhere((c) => c.seed == 'morning_evening');

    await pumpScreen(tester, services, const TaskSetupScreen());

    await tester.scrollUntilVisible(find.text('أضف باباً من الأذكار'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('أضف باباً من الأذكار'));
    await tester.pumpAndSettle();

    // The seeded category is covered by the default morning/evening tasks.
    await tester.enterText(find.byType(TextField), seeded.title);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, seeded.title), findsNothing);

    // Search narrows to the plain category; picking it adds a task.
    await tester.enterText(find.byType(TextField), plain.title);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, plain.title));
    await tester.pumpAndSettle();

    final tasks = (await tester.runAsync(() async => services.user.tasks))!;
    final added = tasks.singleWhere((t) => t.kind == TaskKind.adhkar);
    expect(added.category, plain.id);
    expect(added.title, plain.title);

    // The picked row can be removed again.
    await tester.tap(find.byTooltip('حذف').first);
    await tester.pumpAndSettle();
    final after = (await tester.runAsync(() async => services.user.tasks))!;
    expect(after.any((t) => t.kind == TaskKind.adhkar), isFalse);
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
      await pumpScreen(tester, services, scaled(const TaskSetupScreen()));
      expect(tester.takeException(), isNull, reason: '$mode');
      for (var i = 0; i < 6; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -300));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$mode step $i');
      }
    }
    await tester.pumpWidget(const SizedBox());
  });
}
