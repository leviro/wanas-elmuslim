import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/core/dates.dart';
import 'package:wanasmuslim/data/tasbih.dart';
import 'package:wanasmuslim/data/user_store.dart';
import 'package:wanasmuslim/features/journey/journey_screen.dart';
import 'package:wanasmuslim/features/home/home_screen.dart';
import 'package:wanasmuslim/features/wird/wird_detail_screen.dart';
import 'package:wanasmuslim/features/wird/wird_form.dart';

import 'support.dart';

void main() {
  final DateTime fixedNow = DateTime(2026, 12, 25, 9, 30);

  testWidgets(
    'add weekly goal from Today, open it, add progress, edit, and delete',
    (WidgetTester tester) async {
      final TestServices services = (await tester.runAsync(
        () => openTestServices(clock: () => fixedNow),
      ))!;
      addTearDown(() => tester.runAsync(services.user.close));

      await pumpScreen(tester, services, const HomeScreen());

      // Scroll to the wird section and open showWirdForm.
      await tester.scrollUntilVisible(find.text('وِردك'), 250);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('إضافة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('إضافة'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'اسم الوِرد'),
        'قراءة القرآن',
      );
      await tester.ensureVisible(find.text('أسبوعي'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('أسبوعي'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'الهدف (اختياري)'),
        '١٠',
      );
      await tester.ensureVisible(find.text('صفحة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('صفحة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();

      // Appears on Today with period and progress.
      expect(find.text('قراءة القرآن'), findsOneWidget);
      expect(find.text('أسبوعي'), findsOneWidget);
      expect(find.text('٠ / ١٠ صفحة'), findsOneWidget);

      // Tap the wird card to open WirdDetailScreen.
      await tester.tap(find.text('قراءة القرآن'));
      await tester.pumpAndSettle();

      expect(find.byType(WirdDetailScreen), findsOneWidget);
      expect(find.text('هذا الأسبوع'), findsOneWidget);
      expect(find.text('٠ من ١٠ صفحة'), findsOneWidget);

      // Add +1.
      await tester.tap(find.byIcon(Icons.add_outlined));
      await tester.pumpAndSettle();
      expect(find.text('١ من ١٠ صفحة'), findsOneWidget);

      // Add a custom amount (Arabic-Indic digits).
      await tester.tap(find.text('إضافة عدد'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '٩');
      await tester.tap(find.widgetWithText(FilledButton, 'إضافة'));
      await tester.pumpAndSettle();

      expect(find.text('١٠ من ١٠ صفحة'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
      expect(find.byIcon(Icons.check_outlined), findsAtLeastNWidgets(1));

      // Edit the goal via showWirdForm.
      await tester.tap(find.byTooltip('تعديل الوِرد'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'اسم الوِرد'),
        'ورد التلاوة',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'الهدف (اختياري)'),
        '٢٠',
      );
      await tester.tap(find.text('شهري'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();

      expect(find.text('ورد التلاوة'), findsOneWidget);
      expect(find.text('هذا الشهر'), findsOneWidget);
      expect(find.text('١٠ من ٢٠ صفحة'), findsOneWidget);

      final List<Wird> storedAfterEdit = (await tester.runAsync(
        () => services.user.wirds(fixedNow),
      ))!;
      expect(storedAfterEdit, hasLength(1));
      expect(storedAfterEdit.first.label, 'ورد التلاوة');
      expect(storedAfterEdit.first.target, 20);
      expect(storedAfterEdit.first.period, WirdPeriod.month);
      expect(storedAfterEdit.first.unit, 'صفحة');

      // Delete confirms and returns to HomeScreen.
      await tester.tap(find.byTooltip('حذف الوِرد'));
      await tester.pumpAndSettle();
      expect(find.text('حذف الوِرد'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'حذف'));
      await tester.pumpAndSettle();

      expect(find.byType(WirdDetailScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('ورد التلاوة'), findsNothing);

      final List<Wird> storedAfterDelete = (await tester.runAsync(
        () => services.user.wirds(fixedNow),
      ))!;
      expect(storedAfterDelete, isEmpty);
    },
  );

  testWidgets('history shows 8 periods and take-back only undoes today', (
    WidgetTester tester,
  ) async {
    final TestServices services = (await tester.runAsync(
      () => openTestServices(clock: () => fixedNow),
    ))!;
    addTearDown(() => tester.runAsync(services.user.close));

    late int id;
    await tester.runAsync(() async {
      await services.user.addWird(
        'حفظ',
        10,
        period: WirdPeriod.week,
        unit: 'آية',
      );
      id = (await services.user.wirds(fixedNow)).single.id;
      // Prior week (2026-12-18 is Friday -> week of 12-18 Dec).
      await services.user.addWirdProgress(id, DateTime(2026, 12, 18), 10);
      // Earlier in the current week (Saturday 19 Dec).
      await services.user.addWirdProgress(id, DateTime(2026, 12, 19), 3);
      // Today (Friday 25 Dec).
      await services.user.addWirdProgress(id, fixedNow, 2);
    });

    await pumpScreen(tester, services, WirdDetailScreen(id: id));

    // Current period total is 3 + 2 = 5.
    expect(find.text('٥ من ١٠ آية'), findsOneWidget);
    expect(
      find.textContaining('التراجع ينقص من تسجيلات اليوم فقط'),
      findsOneWidget,
    );

    // Scroll down to view the 8 history bars inside the history card.
    await tester.scrollUntilVisible(
      find.text('آخر ٨ أسابيع'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    final Finder historyCard = find.byType(Card).last;
    expect(
      find.descendant(
        of: historyCard,
        matching: find.byType(LinearProgressIndicator),
      ),
      findsNWidgets(8),
    );
    // Prior week reached goal of 10 -> check icon shown calmly.
    expect(
      find.descendant(
        of: historyCard,
        matching: find.byIcon(Icons.check_outlined),
      ),
      findsOneWidget,
    );

    // Scroll back up and take back 9 -> only undoes today's 2, leaving 3.
    await tester.drag(find.byType(ListView), const Offset(0, 400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تراجع'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '9');
    await tester.tap(find.widgetWithText(FilledButton, 'تراجع'));
    await tester.pumpAndSettle();

    expect(find.text('٣ من ١٠ آية'), findsOneWidget);
    // Today is now 0, so the take-back button is disabled.
    final OutlinedButton undoBtn = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'تراجع'),
    );
    expect(undoBtn.onPressed, isNull);
  });

  testWidgets('JourneyScreen wird row opens WirdDetailScreen', (
    WidgetTester tester,
  ) async {
    final TestServices services = (await tester.runAsync(
      () => openTestServices(clock: () => fixedNow),
    ))!;
    addTearDown(() => tester.runAsync(services.user.close));

    await tester.runAsync(() async {
      await services.user.addWird(
        'ختمة الشهر',
        30,
        period: WirdPeriod.month,
        unit: 'جزء',
      );
      final int id = (await services.user.wirds(fixedNow)).single.id;
      await services.user.addWirdProgress(id, fixedNow, 4);
    });

    await pumpScreen(tester, services, const JourneyScreen());

    await tester.scrollUntilVisible(
      find.text('ختمة الشهر'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('هذا الشهر'), findsOneWidget);
    expect(find.text('٤ من ٣٠ جزء'), findsOneWidget);

    await tester.tap(find.text('ختمة الشهر'));
    await tester.pumpAndSettle();
    expect(find.byType(WirdDetailScreen), findsOneWidget);
    expect(find.text('ختمة الشهر'), findsOneWidget);
  });

  testWidgets('form validates required title and positive integer goal', (
    WidgetTester tester,
  ) async {
    final TestServices services = (await tester.runAsync(
      () => openTestServices(clock: () => fixedNow),
    ))!;
    addTearDown(() => tester.runAsync(services.user.close));

    await pumpScreen(
      tester,
      services,
      Builder(
        builder: (BuildContext context) => Scaffold(
          body: Center(
            child: FilledButton(
              onPressed: () => showWirdForm(context),
              child: const Text('فتح'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();

    // Missing title.
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(find.text('أدخل اسم الوِرد'), findsOneWidget);

    // Zero or invalid goal.
    await tester.enterText(
      find.widgetWithText(TextField, 'اسم الوِرد'),
      'أذكار',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'الهدف (اختياري)'),
      '٠',
    );
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(find.text('أدخل رقماً صحيحاً أكبر من صفر'), findsOneWidget);

    // Valid Arabic-Indic digits save properly.
    await tester.enterText(
      find.widgetWithText(TextField, 'الهدف (اختياري)'),
      '١٢',
    );
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();

    final List<Wird> stored = (await tester.runAsync(
      () => services.user.wirds(fixedNow),
    ))!;
    expect(stored, hasLength(1));
    expect(stored.first.label, 'أذكار');
    expect(stored.first.target, 12);
  });

  testWidgets('no overflow at 360x640 with TextScaler.linear(1.8)', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final TestServices services = (await tester.runAsync(
      () => openTestServices(clock: () => fixedNow),
    ))!;
    addTearDown(() => tester.runAsync(services.user.close));

    late int id;
    await tester.runAsync(() async {
      await services.user.addWird(
        'قراءة سورة البقرة والورد الأسبوعي',
        10,
        period: WirdPeriod.week,
        unit: 'صفحة',
      );
      id = (await services.user.wirds(fixedNow)).single.id;
      await services.user.addWirdProgress(id, fixedNow, 10);
    });

    await pumpScreen(tester, services, WirdDetailScreen(id: id));
    expect(tester.takeException(), isNull);

    // Scroll through history.
    for (int i = 0; i < 6; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -250));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    // Open edit dialog.
    await tester.tap(find.byTooltip('تعديل الوِرد'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();

    // Open custom amount dialog.
    await tester.drag(find.byType(ListView), const Offset(0, 800));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إضافة عدد'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();

    // Open undo dialog.
    await tester.tap(find.text('تراجع'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();

    // Open delete confirm dialog.
    await tester.tap(find.byTooltip('حذف الوِرد'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();

    // JourneyScreen with a wird at 1.8x.
    await pumpScreen(tester, services, const JourneyScreen());
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('قراءة سورة البقرة والورد الأسبوعي'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // New-wird dialog with suggestions fits 360x640 at 1.8x.
    await pumpScreen(
      tester,
      services,
      Builder(
        builder: (BuildContext context) => Scaffold(
          body: Center(
            child: FilledButton(
              onPressed: () => showWirdForm(context),
              child: const Text('فتح'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();
    expect(find.text('اقتراحات جاهزة'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
  });

  testWidgets('ready-made suggestions fill new-wird form and allow editing', (
    WidgetTester tester,
  ) async {
    final TestServices services = (await tester.runAsync(
      () => openTestServices(clock: () => fixedNow),
    ))!;
    addTearDown(() => tester.runAsync(services.user.close));

    // All dhikr suggestions reuse TasbihPhrase labels already in the app.
    final Set<String> appPhrases = {
      for (final p in TasbihPhrase.values) p.label,
    };
    expect(
      kWirdSuggestions
          .where((s) => s.unit == 'مرة')
          .every((s) => appPhrases.contains(s.label)),
      isTrue,
    );

    // From HomeScreen empty card: tapping a suggestion opens pre-filled form.
    await pumpScreen(tester, services, const HomeScreen());
    await tester.scrollUntilVisible(find.text('وِردك'), 250);
    await tester.pumpAndSettle();

    final WirdSuggestion istighfar = kWirdSuggestions.firstWhere(
      (s) => s.label == TasbihPhrase.istighfar.label,
    );
    await tester.ensureVisible(find.text(istighfar.chipLabel));
    await tester.pumpAndSettle();
    await tester.tap(find.text(istighfar.chipLabel));
    await tester.pumpAndSettle();

    expect(find.text('إضافة وِرد'), findsOneWidget);
    expect(find.text('اقتراحات جاهزة'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.widgetWithText(TextField, 'اسم الوِرد'))
          .controller!
          .text,
      TasbihPhrase.istighfar.label,
    );
    expect(
      tester
          .widget<TextField>(find.widgetWithText(TextField, 'الهدف (اختياري)'))
          .controller!
          .text,
      '١٠٠',
    );
    expect(
      tester
          .widget<TextField>(find.widgetWithText(TextField, 'الوحدة (اختياري)'))
          .controller!
          .text,
      'مرة',
    );

    // Tap another suggestion inside the dialog, then edit its target before saving.
    final WirdSuggestion quran = kWirdSuggestions.first;
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(quran.chipLabel),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.widgetWithText(TextField, 'اسم الوِرد'))
          .controller!
          .text,
      quran.label,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'الهدف (اختياري)'),
      '٦',
    );
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();

    final List<Wird> stored = (await tester.runAsync(
      () => services.user.wirds(fixedNow),
    ))!;
    expect(stored, hasLength(1));
    expect(stored.first.label, quran.label);
    expect(stored.first.target, 6);
    expect(stored.first.period, WirdPeriod.day);
    expect(stored.first.unit, 'صفحة');

    // Editing an existing wird hides suggestions.
    await tester.ensureVisible(find.text(quran.label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(quran.label));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('تعديل الوِرد'));
    await tester.pumpAndSettle();
    expect(find.text('اقتراحات جاهزة'), findsNothing);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
  });
}
