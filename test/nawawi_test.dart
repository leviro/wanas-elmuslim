import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/features/nawawi/memorize.dart';
import 'package:wanasmuslim/features/nawawi/nawawi_screen.dart';

import 'support.dart';

void main() {
  test('gaps spread over the text and pieces keep the words', () {
    const text = 'قال: «إنما الأعمال بالنيات، وإنما لكل امرئ ما نوى.» رواه';
    expect(matnOf(text), 'إنما الأعمال بالنيات، وإنما لكل امرئ ما نوى.');
    expect(blanksFor(8), [2, 6]);
    expect(blanksFor(200), hasLength(12));
    final long = List.filled(40, 'كلمة').join(' ');
    expect(piecesOf(long).join(' '), long);
    expect(piecesOf(long).length, lessThanOrEqualTo(8));
    expect(scrambled(5, 1), isNot([0, 1, 2, 3, 4]));
  });

  test('a recall pushes the next review further, a miss brings it back', () {
    final day = DateTime(2026, 12, 28);
    var progress = const HadithProgress(level: 3);
    progress = progress.recalled(true, day);
    expect(progress.memorised, isTrue);
    expect(progress.due, '2026-12-29');
    progress = progress.recalled(true, DateTime(2026, 12, 29));
    expect(progress.due, '2027-01-01');
    progress = progress.recalled(false, DateTime(2027, 1, 1));
    expect(progress.memorised, isFalse);
    expect(progress.dueOn(DateTime(2027, 2, 1)), isFalse);
    expect(decodeProgress(encodeProgress({5: progress}))[5]!.level, 3);
    expect(decodeProgress('broken'), isEmpty);
  });

  testWidgets('the four steps memorise the first hadith', (tester) async {
    final day = DateTime(2026, 12, 28, 9);
    final services = (await tester.runAsync(
      () => openTestServices(clock: () => day),
    ))!;
    await pumpScreen(tester, services, const NawawiScreen());
    expect(find.text('حفظت ٠ من ٤٢'), findsOneWidget);
    final forty = (await tester.runAsync(services.adhkar.forty))!;
    expect(forty, hasLength(42));

    await tester.tap(find.text(forty.first.title));
    await tester.pumpAndSettle();
    expect(find.textContaining('HadeethEnc.com'), findsNothing);
    await tester.tap(find.text('ابدأ الحفظ'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('قرأته'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('قرأته'));
    await tester.pumpAndSettle();

    // Gaps, in order.
    final matn = matnOf(forty.first.text);
    final words = wordsOf(matn);
    for (final blank in blanksFor(words.length)) {
      final chip = find.widgetWithText(ActionChip, words[blank]).first;
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pumpAndSettle();
    }
    await tester.scrollUntilVisible(
      find.text('التالي'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();

    for (final piece in piecesOf(matn)) {
      final tile = find.widgetWithText(ListTile, piece).first;
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
    }
    await tester.scrollUntilVisible(
      find.text('التالي'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();

    for (final _ in piecesOf(matn)) {
      final show = find.text('أظهر العبارة');
      await tester.ensureVisible(show);
      await tester.tap(show);
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.text('أتقنته'));
    await tester.tap(find.text('أتقنته'));
    await tester.pumpAndSettle();

    final saved = decodeProgress(services.user.setting(kNawawiSettingKey));
    expect(saved[1]!.memorised, isTrue);
    expect(saved[1]!.due, '2026-12-29');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('حفظت ١ من ٤٢'), findsOneWidget);
  });
}
