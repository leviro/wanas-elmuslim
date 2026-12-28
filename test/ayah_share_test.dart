import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/data/quran_models.dart';
import 'package:wanasmuslim/features/share/ayah_card.dart';
import 'package:wanasmuslim/features/share/ayah_pages.dart';

import 'support.dart';

void main() {
  testWidgets('a long ayah and its commentary keep every word over pictures', (
    tester,
  ) async {
    final services = (await tester.runAsync(openTestServices))!;
    // The longest ayah, and another of the longest.
    for (final ref in const [AyahRef(2, 282), AyahRef(4, 12)]) {
      final ayah = (await tester.runAsync(() => services.quran.ayahText(ref)))!;
      final tafsir = (await tester.runAsync(() => services.quran.tafsir(ref)))!;
      final (:height, :pages) = layOutAyah(ayah, tafsir);
      expect(pages.length, greaterThan(1), reason: '$ref');
      expect(height, kTallAyahPageHeight, reason: '$ref');

      String joined(bool commentary) => [
        for (final page in pages)
          for (final piece in page)
            if (piece.tafsir == commentary) piece.text,
      ].join(' ');
      expect(joined(false), shareWords(ayah).join(' '), reason: '$ref');
      expect(joined(true), shareWords(tafsir).join(' '), reason: '$ref');
      expect(
        pages.expand((p) => p).where((p) => p.heading),
        hasLength(1),
        reason: '$ref',
      );
    }

    // Laid out, no page overflows.
    const ref = AyahRef(2, 282);
    final ayah = (await tester.runAsync(() => services.quran.ayahText(ref)))!;
    await pumpScreen(
      tester,
      services,
      AyahShareScreen(
        text: ayah,
        surahName: 'البقرة',
        ref: ref,
        withTafsir: true,
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(find.byType(AyahPage), findsAtLeast(2));
    expect(tester.takeException(), isNull);
    expect(find.text('كنص'), findsOneWidget);
  });

  test('a stop mark stays with its word', () {
    expect(shareWords('رَيْبَ ۛ فِيهِ'), ['رَيْبَ ۛ', 'فِيهِ']);
  });
}
