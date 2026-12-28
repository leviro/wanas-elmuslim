import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/features/tasbih/tasbih_screen.dart';

import 'support.dart';

void main() {
  testWidgets('the sebha opens what the Sahihs say about dhikr', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(tester, services, const TasbihScreen());

    await tester.tap(find.byTooltip('فضل الذكر'));
    await tester.pumpAndSettle();
    expect(find.textContaining('سيد الاستغفار'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final all = (await tester.runAsync(
      () => services.adhkar.hadiths('dhikr'),
    ))!;
    expect(all, hasLength(22));
    expect({for (final h in all) h.book}, {'صحيح البخاري', 'صحيح مسلم'});
    final prayer = (await tester.runAsync(
      () => services.adhkar.hadiths('prayer'),
    ))!;
    expect(prayer, hasLength(5));

    // A remark names the report it is about.
    await tester.ensureVisible(find.byTooltip('ملاحظة مراجعة').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('ملاحظة مراجعة').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'تشكيل');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    final notes = (await tester.runAsync(services.user.notes))!;
    expect(notes.single.ref, 'hadith صحيح البخاري 5947');
  });
}
