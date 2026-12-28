import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/features/tasbih/tasbih_screen.dart';

import 'package:wanasmuslim/data/reports.dart';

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
    final sent = <ContentReport>[];
    var failing = false;
    final services = (await tester.runAsync(
      () => openTestServices(
        report: (report) async {
          sent.add(report);
          return !failing;
        },
      ),
    ))!;
    await pumpScreen(tester, services, const TasbihScreen());

    await tester.ensureVisible(find.text('فضل الذكر'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('فضل الذكر'));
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

    // A report names the hadith it is about.
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('wanas/device'),
      (call) async => call.method == 'appVersion' ? '0.2.0' : null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('wanas/device'),
        null,
      ),
    );
    await tester.ensureVisible(find.byTooltip('إبلاغ عن خطأ').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('إبلاغ عن خطأ').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'تشكيل');
    failing = true;
    await tester.tap(find.text('إرسال'));
    await tester.pumpAndSettle();
    // Kept on screen to try again.
    expect(find.textContaining('تعذّر الإرسال'), findsOneWidget);
    failing = false;
    await tester.tap(find.text('إرسال'));
    await tester.pumpAndSettle();
    expect(sent.last.ref, 'hadith صحيح البخاري 5947');
    expect(sent.last.version, '0.2.0');
    expect(sent.last.message, 'تشكيل');
    expect(find.textContaining('وصلنا بلاغك'), findsOneWidget);
  });
}
