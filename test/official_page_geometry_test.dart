import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/data/official_pages.dart';
import 'package:wanasmuslim/data/quran_models.dart';
import 'package:wanasmuslim/features/quran/ayah_toolbar.dart';
import 'package:wanasmuslim/features/quran/official_page.dart';

MushafWord _w(int surah, int ayah, {bool end = false}) =>
    MushafWord(surah: surah, ayah: ayah, isAyahEnd: end, text: '');

void main() {
  group('officialPageAyahBoxes and ayahAtNormalizedPoint', () {
    // Made-up 15-row printed page (number 300):
    // Row 0: surah header
    // Row 1: basmala
    // Row 2: ayah 1:1 (ends at x=0.60), ayah 1:2 (ends at x=0.25), ayah 1:3 starts
    // Row 3: ayah 1:3 continues whole row
    // Row 4: ayah 1:3 ends at x=0.50 (short closing line of surah 1)
    // Row 5: surah header (surah 2)
    // Row 6: basmala (surah 2)
    // Rows 7..14: ayah 2:1 continues off the end of the page (no medallion on page)
    final page = MushafPage(
      number: 300,
      juz: 15,
      hizbQuarter: 113,
      lines: [
        const MushafLine(number: 1, kind: MushafLineKind.surahName, surah: 1),
        MushafLine(
          number: 2,
          kind: MushafLineKind.basmala,
          surah: 1,
          words: [_w(1, 0)],
        ),
        MushafLine(
          number: 3,
          kind: MushafLineKind.ayah,
          surah: 1,
          words: [
            _w(1, 1),
            _w(1, 1, end: true),
            _w(1, 2),
            _w(1, 2, end: true),
            _w(1, 3),
          ],
        ),
        MushafLine(
          number: 4,
          kind: MushafLineKind.ayah,
          surah: 1,
          words: [_w(1, 3), _w(1, 3)],
        ),
        MushafLine(
          number: 5,
          kind: MushafLineKind.ayah,
          surah: 1,
          words: [_w(1, 3), _w(1, 3, end: true)],
        ),
        const MushafLine(number: 6, kind: MushafLineKind.surahName, surah: 2),
        MushafLine(
          number: 7,
          kind: MushafLineKind.basmala,
          surah: 2,
          words: [_w(2, 0)],
        ),
        for (var i = 8; i <= 15; i++)
          MushafLine(
            number: i,
            kind: MushafLineKind.ayah,
            surah: 2,
            words: [_w(2, 1)],
          ),
      ],
    );

    const image = PageImage(
      width: 1080,
      height: 1737,
      marks: [
        (x: 0.60, y: 2.5 / 15), // 1:1
        (x: 0.25, y: 2.5 / 15), // 1:2
        (x: 0.50, y: 4.5 / 15), // 1:3
      ],
    );

    final boxes = officialPageAyahBoxes(page, image);

    test('computes exact row rectangles reading right to left', () {
      const a1 = AyahRef(1, 1);
      const a2 = AyahRef(1, 2);
      const a3 = AyahRef(1, 3);
      const a4 = AyahRef(2, 1);

      // 1:1 on row 2: right margin 0.98 to left edge of its medallion (0.60 - 0.035)
      expect(boxes[a1], hasLength(1));
      expect(boxes[a1]!.single.left, closeTo(0.565, 1e-9));
      expect(boxes[a1]!.single.right, closeTo(0.98, 1e-9));
      expect(boxes[a1]!.single.top, closeTo(2 / 15, 1e-9));
      expect(boxes[a1]!.single.bottom, closeTo(3 / 15, 1e-9));

      // 1:2 on row 2: prev medallion left edge (0.565) to its own (0.25 - 0.035)
      expect(boxes[a2], hasLength(1));
      expect(boxes[a2]!.single.left, closeTo(0.215, 1e-9));
      expect(boxes[a2]!.single.right, closeTo(0.565, 1e-9));
      expect(boxes[a2]!.single.top, closeTo(2 / 15, 1e-9));
      expect(boxes[a2]!.single.bottom, closeTo(3 / 15, 1e-9));

      // 1:3 spans rows 2, 3, 4
      expect(boxes[a3], hasLength(3));
      // Row 2: 0.215 to left margin 0.02
      expect(boxes[a3]![0].left, closeTo(0.02, 1e-9));
      expect(boxes[a3]![0].right, closeTo(0.215, 1e-9));
      expect(boxes[a3]![0].top, closeTo(2 / 15, 1e-9));
      expect(boxes[a3]![0].bottom, closeTo(3 / 15, 1e-9));
      // Row 3: full width 0.02..0.98
      expect(boxes[a3]![1].left, closeTo(0.02, 1e-9));
      expect(boxes[a3]![1].right, closeTo(0.98, 1e-9));
      expect(boxes[a3]![1].top, closeTo(3 / 15, 1e-9));
      expect(boxes[a3]![1].bottom, closeTo(4 / 15, 1e-9));
      // Row 4: right margin 0.98 to left edge of its medallion (0.50 - 0.035)
      expect(boxes[a3]![2].left, closeTo(0.465, 1e-9));
      expect(boxes[a3]![2].right, closeTo(0.98, 1e-9));
      expect(boxes[a3]![2].top, closeTo(4 / 15, 1e-9));
      expect(boxes[a3]![2].bottom, closeTo(5 / 15, 1e-9));

      // 2:1 continues through rows 7..14 with no medallion on this page
      expect(boxes[a4], hasLength(8));
      expect(boxes[a4]!.first.left, closeTo(0.02, 1e-9));
      expect(boxes[a4]!.first.right, closeTo(0.98, 1e-9));
      expect(boxes[a4]!.first.top, closeTo(7 / 15, 1e-9));
      expect(boxes[a4]!.last.bottom, closeTo(1.0, 1e-9));
    });

    test('hit tests ayat accurately and returns null on blank areas', () {
      // Surah header and basmala rows -> blank
      expect(ayahAtNormalizedPoint(boxes, 0.50, 0.5 / 15), isNull);
      expect(ayahAtNormalizedPoint(boxes, 0.50, 1.5 / 15), isNull);
      expect(ayahAtNormalizedPoint(boxes, 0.50, 5.5 / 15), isNull);
      expect(ayahAtNormalizedPoint(boxes, 0.50, 6.5 / 15), isNull);

      // Margins -> blank
      expect(ayahAtNormalizedPoint(boxes, 0.01, 3.5 / 15), isNull);
      expect(ayahAtNormalizedPoint(boxes, 0.99, 3.5 / 15), isNull);

      // Row 2 segments (RTL)
      expect(ayahAtNormalizedPoint(boxes, 0.80, 2.5 / 15), const AyahRef(1, 1));
      expect(
        ayahAtNormalizedPoint(boxes, 0.60, 2.5 / 15),
        const AyahRef(1, 1), // inside 1:1 medallion
      );
      expect(ayahAtNormalizedPoint(boxes, 0.40, 2.5 / 15), const AyahRef(1, 2));
      expect(ayahAtNormalizedPoint(boxes, 0.10, 2.5 / 15), const AyahRef(1, 3));

      // Row 3 (middle of 1:3)
      expect(ayahAtNormalizedPoint(boxes, 0.50, 3.5 / 15), const AyahRef(1, 3));

      // Row 4: right of 0.465 is 1:3, left of 0.465 is blank space
      expect(ayahAtNormalizedPoint(boxes, 0.60, 4.5 / 15), const AyahRef(1, 3));
      expect(ayahAtNormalizedPoint(boxes, 0.20, 4.5 / 15), isNull);

      // Row 10: continuing ayah 2:1
      expect(
        ayahAtNormalizedPoint(boxes, 0.50, 10.5 / 15),
        const AyahRef(2, 1),
      );
    });

    test(
      'snaps line-ending medallions to text block edge and touches adjacent rows',
      () {
        // Row 0: ayah 1:1 spans whole line and ends near left edge (x=0.07 -> rawLeft 0.035)
        // Row 1: ayah 1:2 starts at right edge, ends with medallion past left margin (x=0.04 -> rawLeft 0.005)
        // Row 2..3: ayah 1:3 spans two full adjacent rows
        final edgePage = MushafPage(
          number: 100,
          juz: 5,
          hizbQuarter: 35,
          lines: [
            MushafLine(
              number: 1,
              kind: MushafLineKind.ayah,
              surah: 1,
              words: [_w(1, 1), _w(1, 1, end: true)],
            ),
            MushafLine(
              number: 2,
              kind: MushafLineKind.ayah,
              surah: 1,
              words: [_w(1, 2), _w(1, 2, end: true)],
            ),
            MushafLine(
              number: 3,
              kind: MushafLineKind.ayah,
              surah: 1,
              words: [_w(1, 3), _w(1, 3)],
            ),
            MushafLine(
              number: 4,
              kind: MushafLineKind.ayah,
              surah: 1,
              words: [_w(1, 3), _w(1, 3, end: true)],
            ),
          ],
        );
        const edgeImage = PageImage(
          width: 1080,
          height: 1737,
          marks: [
            (x: 0.07, y: 0.5 / 4), // 1:1 at left edge (sliver case)
            (x: 0.04, y: 1.5 / 4), // 1:2 at left edge (overhang case)
            (x: 0.06, y: 3.5 / 4), // 1:3 ends at left edge of row 3
          ],
        );

        final edgeBoxes = officialPageAyahBoxes(edgePage, edgeImage);

        // Both 1:1 and 1:2 reach both edges of the text block cleanly with no sliver or overhang.
        for (final ref in [const AyahRef(1, 1), const AyahRef(1, 2)]) {
          expect(edgeBoxes[ref]!.single.right, kOfficialRightMargin);
          expect(edgeBoxes[ref]!.single.left, kOfficialLeftMargin);
        }

        // Multi-line ayah 1:3: adjacent rows touch exactly and reach both edges.
        final a3 = edgeBoxes[const AyahRef(1, 3)]!;
        expect(a3, hasLength(2));
        expect(a3[0].left, kOfficialLeftMargin);
        expect(a3[0].right, kOfficialRightMargin);
        expect(a3[1].left, kOfficialLeftMargin);
        expect(a3[1].right, kOfficialRightMargin);
        expect(a3[0].bottom, a3[1].top);
      },
    );
  });

  group('computeToolbarPlacement', () {
    const bounds = Size(320, 600);

    test('places toolbar above first line when room exists', () {
      final p = computeToolbarPlacement(
        anchor: (
          firstLine: const Rect.fromLTRB(40, 200, 280, 230),
          lastLine: const Rect.fromLTRB(40, 260, 280, 290),
        ),
        bounds: bounds,
        actionCount: 5,
      );
      expect(p.pointingDown, isTrue);
      expect(p.top + p.height, lessThanOrEqualTo(200));
      expect(p.left, greaterThanOrEqualTo(8));
      expect(p.left + p.width, lessThanOrEqualTo(bounds.width - 8));
    });

    test('flips toolbar below last line when no room above', () {
      final p = computeToolbarPlacement(
        anchor: (
          firstLine: const Rect.fromLTRB(20, 10, 300, 40),
          lastLine: const Rect.fromLTRB(20, 50, 300, 80),
        ),
        bounds: bounds,
        actionCount: 5,
      );
      expect(p.pointingDown, isFalse);
      expect(p.top, greaterThanOrEqualTo(80));
      expect(p.top + p.height, lessThanOrEqualTo(bounds.height - 8));
    });

    test('keeps toolbar fully on screen even for a full-height ayah', () {
      final p = computeToolbarPlacement(
        anchor: (
          firstLine: const Rect.fromLTRB(0, 4, 320, 34),
          lastLine: const Rect.fromLTRB(0, 560, 320, 596),
        ),
        bounds: bounds,
        actionCount: 5,
      );
      expect(p.left, greaterThanOrEqualTo(0));
      expect(p.left + p.width, lessThanOrEqualTo(bounds.width));
      expect(p.top, greaterThanOrEqualTo(0));
      expect(p.top + p.height, lessThanOrEqualTo(bounds.height));
    });
  });
}
