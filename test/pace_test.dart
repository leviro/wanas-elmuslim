import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/data/tasbih.dart';
import 'package:wanasmuslim/features/tasbih/pace.dart';
import 'package:wanasmuslim/features/tasbih/tasbih_screen.dart';

import 'support.dart';

void main() {
  test('the pace follows the middle of the taps, with a little room', () {
    Duration ms(int v) => Duration(milliseconds: v);
    // Gaps of 1.0, 1.2, 1.1 and a long pause to swallow.
    expect(
      paceFromTaps([ms(0), ms(1000), ms(2200), ms(3300), ms(7000)]),
      closeTo(1.3, 0.001),
    );
    expect(paceFromTaps([ms(0), ms(900)]), isNull);
  });

  testWidgets('counting by time adds one each pace until stopped', (
    tester,
  ) async {
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(
      tester,
      services,
      const TasbihScreen(phrase: TasbihPhrase.subhanAllah),
    );
    await tester.tap(find.byTooltip('العدّ بالوقت'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ العدّ'));
    await tester.pumpAndSettle();
    // Each tick writes to the database before the next.
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 1300));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.tap(find.byTooltip('إيقاف العدّ بالوقت'));
    await tester.pump(const Duration(seconds: 3));
    final counts = await tester.runAsync(
      () => services.user.dhikrCounts(DateTime(2026, 12, 25)),
    );
    expect(counts?[TasbihPhrase.subhanAllah.id], 3);
    await tester.pumpWidget(const SizedBox());
  });
}
