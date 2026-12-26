import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/core/dates.dart';
import 'package:wanasmuslim/data/app_settings.dart';
import 'package:wanasmuslim/features/calendar/hijri_calendar_screen.dart';

import 'support.dart';

final _fixedNow = DateTime(2026, 12, 26, 9, 30);

Future<TestServices> _open(WidgetTester tester) async {
  final services = (await tester.runAsync(
    () => openTestServices(clock: () => _fixedNow),
  ))!;
  addTearDown(() => tester.runAsync(services.user.close));
  return services;
}

Color? _cellColor(WidgetTester tester, int hijriDay) {
  final finder = find.byKey(ValueKey('hijri-day-$hijriDay'));
  final widget = tester.widget<AnimatedContainer>(finder);
  return (widget.decoration! as BoxDecoration).color;
}

void main() {
  testWidgets('shows Rajab 1448 with today highlighted', (tester) async {
    final services = await _open(tester);
    await pumpScreen(tester, services, const HijriCalendarScreen());

    // 2026-12-26 is 17 Rajab 1448; Rajab runs 10 Dec 2026 to 8 Jan 2027.
    expect(find.text('رجب ${arabicDigits(1448)}'), findsOneWidget);
    expect(
      find.text(
        '${arabicDigits(10)} ديسمبر ${arabicDigits(2026)} – '
        '${arabicDigits(8)} يناير ${arabicDigits(2027)}',
      ),
      findsOneWidget,
    );
    for (final weekday in [
      'السبت',
      'الأحد',
      'الاثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
    ]) {
      expect(find.text(weekday), findsOneWidget);
    }

    final todayCell = find.byKey(const ValueKey('hijri-day-17'));
    expect(todayCell, findsOneWidget);
    expect(
      _cellColor(tester, 17),
      Theme.of(tester.element(todayCell)).colorScheme.primary,
    );
    expect(
      find.descendant(of: todayCell, matching: find.text(arabicDigits(17))),
      findsOneWidget,
    );
    expect(
      find.descendant(of: todayCell, matching: find.text(arabicDigits(26))),
      findsOneWidget,
    );
    expect(_cellColor(tester, 16), isNull);

    // Week starts Saturday at the right in RTL: 1 Rajab 1448 is a Thursday
    // (sixth column), 2 is Friday (last column), 3 wraps to Saturday.
    final day1 = tester.getCenter(find.byKey(const ValueKey('hijri-day-1')));
    final day2 = tester.getCenter(find.byKey(const ValueKey('hijri-day-2')));
    final day3 = tester.getCenter(find.byKey(const ValueKey('hijri-day-3')));
    expect(day1.dx, greaterThan(day2.dx));
    expect(day3.dx, greaterThan(day2.dx));
    expect(day3.dy, greaterThan(day1.dy));

    // Days 13-15 of Rajab are occasion days and carry a dot.
    for (final day in [13, 14, 15]) {
      expect(find.byKey(ValueKey('occasion-dot-$day')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('occasion-dot-17')), findsNothing);

    await tester.scrollUntilVisible(find.text('مناسبات الشهر'), 200);
    await tester.pumpAndSettle();
    expect(find.text('الأيام البيض'), findsOneWidget);
    expect(
      find.text(
        '${arabicDigits(13)}–${arabicDigits(15)} رجب ${arabicDigits(1448)} • '
        '${arabicDigits(22)} ديسمبر ${arabicDigits(2026)} – '
        '${arabicDigits(24)} ديسمبر ${arabicDigits(2026)}',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('أم القرى'), findsOneWidget);
  });

  testWidgets('next and previous month change the title, today returns', (
    tester,
  ) async {
    final services = await _open(tester);
    await pumpScreen(tester, services, const HijriCalendarScreen());

    await tester.tap(find.byTooltip('الشهر التالي'));
    await tester.pumpAndSettle();
    expect(find.text('شعبان ${arabicDigits(1448)}'), findsOneWidget);
    expect(
      find.text(
        '${arabicDigits(9)} يناير ${arabicDigits(2027)} – '
        '${arabicDigits(7)} فبراير ${arabicDigits(2027)}',
      ),
      findsOneWidget,
    );
    expect(find.text('رجب ${arabicDigits(1448)}'), findsNothing);

    await tester.tap(find.text('اليوم'));
    await tester.pumpAndSettle();
    expect(find.text('رجب ${arabicDigits(1448)}'), findsOneWidget);

    await tester.tap(find.byTooltip('الشهر السابق'));
    await tester.pumpAndSettle();
    expect(find.text('جمادى الآخرة ${arabicDigits(1448)}'), findsOneWidget);
    expect(
      find.text(
        '${arabicDigits(11)} نوفمبر ${arabicDigits(2026)} – '
        '${arabicDigits(9)} ديسمبر ${arabicDigits(2026)}',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('اليوم'));
    await tester.pumpAndSettle();
    expect(find.text('رجب ${arabicDigits(1448)}'), findsOneWidget);
  });

  testWidgets('hijri offset persists and shifts today', (tester) async {
    final services = await _open(tester);
    await pumpScreen(tester, services, const HijriCalendarScreen());

    await tester.scrollUntilVisible(find.byTooltip('زيادة يوم'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('زيادة يوم'));
    await tester.pumpAndSettle();

    expect(services.user.hijriOffset, 1);
    expect(find.text('+${arabicDigits(1)}'), findsOneWidget);
    // Today is now the 18th in the shown month.
    final scheme = Theme.of(
      tester.element(find.byKey(const ValueKey('hijri-day-18'))),
    ).colorScheme;
    expect(_cellColor(tester, 18), scheme.primary);
    expect(_cellColor(tester, 17), isNull);

    // The control stops at +2.
    await tester.tap(find.byTooltip('زيادة يوم'));
    await tester.pumpAndSettle();
    expect(services.user.hijriOffset, 2);
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byTooltip('زيادة يوم'),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNull,
    );

    // Repumping the screen reads the stored offset back.
    await pumpScreen(tester, services, const HijriCalendarScreen());
    await tester.scrollUntilVisible(find.byTooltip('نقصان يوم'), 200);
    await tester.pumpAndSettle();
    expect(find.text('+${arabicDigits(2)}'), findsOneWidget);
    expect(
      _cellColor(tester, 19),
      Theme.of(
        tester.element(find.byKey(const ValueKey('hijri-day-19'))),
      ).colorScheme.primary,
    );
  });

  testWidgets('no overflow at 360x640 with text scale 1.8', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final services = await _open(tester);
    await pumpScreen(tester, services, const HijriCalendarScreen());

    final context = tester.element(find.byType(HijriCalendarScreen));
    expect(MediaQuery.textScalerOf(context).scale(10), closeTo(18, 0.01));
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(find.text('مناسبات الشهر'), 200);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(find.textContaining('أم القرى'), 200);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.byTooltip('زيادة يوم'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
