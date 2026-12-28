import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/data/quran_models.dart';
import 'package:wanasmuslim/features/quran/tafsir_sheet.dart';

import 'support.dart';

void main() {
  testWidgets('the commentary opens with its credit and walks the surah', (
    tester,
  ) async {
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(
      tester,
      services,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showTafsir(context, const AyahRef(103, 1)),
            child: const Text('افتح'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();

    expect(find.text('سورة العصر · الآية ١'), findsOneWidget);
    expect(find.textContaining('أقسم الله بالدهر'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(kTafsirCredit),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    final next = find.text('التالية');
    await tester.scrollUntilVisible(
      next,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.text('سورة العصر · الآية ٢'), findsOneWidget);
  });
}
