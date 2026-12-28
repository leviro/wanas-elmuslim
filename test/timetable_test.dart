import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';
import 'package:wanasmuslim/features/prayer/prayer_screen.dart';
import 'package:wanasmuslim/features/prayer/timetable_screen.dart';

import 'support.dart';

void main() {
  testWidgets('the coming days carry both dates and all the times', (
    tester,
  ) async {
    final services = (await tester.runAsync(
      () => openTestServices(clock: () => DateTime(2026, 12, 28, 9)),
    ))!;
    await pumpScreen(tester, services, const PrayerScreen());
    expect(find.text('المساجد القريبة'), findsNothing);
    await tester.scrollUntilVisible(find.text('المساجد القريبة'), 200);

    await pumpScreen(tester, services, const PrayerScreen());
    await tester.tap(find.byTooltip('الأيام القادمة'));
    await tester.pumpAndSettle();
    expect(find.byType(TimetableScreen), findsOneWidget);
    expect(find.text('الإثنين ٢٨'), findsOneWidget);
    expect(find.text('ديسمبر ٢٠٢٦'), findsOneWidget);
    expect(find.text('١٩ رجب'), findsOneWidget);
    expect(find.text(PrayerKind.fajr.arabicName), findsOneWidget);
    await tester.scrollUntilVisible(find.text('يناير ٢٠٢٧'), 200);
    await tester.scrollUntilVisible(find.text('الأربعاء ٦'), 200);
  });
}
