import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/features/adhkar/dhikr_text.dart';
import 'package:wanasmuslim/theme/app_theme.dart';

import 'support.dart';

final _quote = RegExp(r'﴿([^﴾]*)﴾');

void main() {
  testWidgets('every ayah the adhkar quote is found in the mushaf', (
    tester,
  ) async {
    final services = (await tester.runAsync(openTestServices))!;
    final refs = <String>[];
    final missing = <String>[];
    await tester.runAsync(() async {
      for (final category in await services.adhkar.categories()) {
        for (final item in await services.adhkar.items(category.id)) {
          for (final match in _quote.allMatches(item.text)) {
            final words = await services.quran.quoted(match[1]!);
            if (words == null) {
              missing.add('${item.id}: ${match[1]}');
            } else {
              refs.add(
                '${words.first.surah}:${words.first.ayah}-'
                '${words.last.surah}:${words.last.ayah}',
              );
            }
          }
        }
      }
    });
    expect(missing, isEmpty);
    expect(
      refs.toSet(),
      containsAll([
        '2:255-2:255',
        '112:1-112:4',
        '113:1-113:5',
        '114:1-114:6',
        '2:285-2:286',
        '2:201-2:201',
        '43:13-43:14',
        '3:190-3:200',
      ]),
    );
  });

  testWidgets('a quoted ayah is drawn in the mushaf letters', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;
    const text = 'بسم الله ﴿قُلْ هُوَ اللَّهُ أَحَدٌ﴾ ثلاثًا';
    await pumpScreen(tester, services, const Scaffold(body: DhikrText(text)));
    // The lookup reads the database, outside the test's clock.
    await tester.runAsync(
      () => services.quran.quoted('قُلْ هُوَ اللَّهُ أَحَدٌ'),
    );
    await tester.pumpAndSettle();
    final drawn = <String>[];
    void walk(InlineSpan span) {
      if (span is! TextSpan) return;
      if (span.style?.fontFamily == kMushafFont) {
        drawn.add(span.toPlainText());
        return;
      }
      span.children?.forEach(walk);
    }

    walk(tester.widget<RichText>(find.byType(RichText).first).text);
    // The mushaf's own words, not the dhikr's spelling.
    final words = await tester.runAsync(
      () => services.quran.quoted('قُلْ هُوَ اللَّهُ أَحَدٌ'),
    );
    expect(drawn, ['﴿ ${words!.map((w) => w.text).join(' ')} ﴾']);
  });
}
