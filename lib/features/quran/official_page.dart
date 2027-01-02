/// The printed Madani page as the King Fahd Complex drew it.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/dates.dart';
import '../../data/official_pages.dart';
import '../../data/quran_models.dart';
import 'mushaf_text.dart';

/// Black ink to white and pale green ornaments to a dim gold.
const ColorFilter _night = ColorFilter.matrix([
  -165 / 197, 0, 0, 0, 255, //
  0, -183 / 232, 0, 0, 255, //
  0, 0, -215 / 197, 0, 255, //
  0, 0, 0, 1, 0, //
]);

/// Right edge of the text block on printed pages 3 to 604, as a width fraction.
const double kOfficialRightMargin = 0.98;

/// Left edge of the text block on printed pages 3 to 604, as a width fraction.
const double kOfficialLeftMargin = 0.02;

/// Half-width of an ayah medallion on the printed page, as a width fraction.
const double kOfficialMedallionHalf = 0.035;

/// Normalized (0..1) row rectangles covered by each ayah on a printed page
/// (pages 3 to 604).
///
/// The image has [MushafPage.lines].length equal rows (15 on pages 3 to 604),
/// and [PageImage.marks] holds the ayah-number medallion centres in reading
/// order (right to left, top to bottom). On each row an ayah covers from the
/// left edge of the previous medallion (`x - 0.035`), or [kOfficialRightMargin]
/// if none, to the left edge of its own medallion (`x - 0.035`), or
/// [kOfficialLeftMargin] if it continues to the next row.
Map<AyahRef, List<Rect>> officialPageAyahBoxes(
  MushafPage page,
  PageImage image,
) {
  final boxes = <AyahRef, List<Rect>>{};
  final rows = page.lines.length;
  if (rows == 0) return boxes;

  var markIndex = 0;
  for (var i = 0; i < rows; i++) {
    final line = page.lines[i];
    if (line.kind != MushafLineKind.ayah || line.words.isEmpty) continue;

    final top = i / rows;
    final bottom = (i + 1) / rows;
    var right = kOfficialRightMargin;
    AyahRef? current;

    var lastWordIndex = -1;
    for (var wi = line.words.length - 1; wi >= 0; wi--) {
      if (line.words[wi].ayah > 0) {
        lastWordIndex = wi;
        break;
      }
    }

    for (var wi = 0; wi < line.words.length; wi++) {
      final word = line.words[wi];
      if (word.ayah <= 0) continue;
      final ref = AyahRef(word.surah, word.ayah);
      current ??= ref;
      if (ref != current) {
        final left = math.min(kOfficialLeftMargin, right);
        boxes
            .putIfAbsent(current, () => [])
            .add(Rect.fromLTRB(left, top, right, bottom));
        current = ref;
      }
      if (word.isAyahEnd) {
        final double left;
        if (markIndex < image.marks.length) {
          final rawLeft = image.marks[markIndex].x - kOfficialMedallionHalf;
          markIndex++;
          final isLineEnd = wi == lastWordIndex;
          if (isLineEnd &&
              rawLeft <= kOfficialLeftMargin + kOfficialMedallionHalf) {
            left = kOfficialLeftMargin;
          } else {
            left = rawLeft.clamp(kOfficialLeftMargin, right);
          }
        } else {
          left = math.min(kOfficialLeftMargin, right);
        }
        boxes
            .putIfAbsent(current, () => [])
            .add(Rect.fromLTRB(left, top, right, bottom));
        right = left;
        current = null;
      }
    }
    if (current != null) {
      final left = math.min(kOfficialLeftMargin, right);
      boxes
          .putIfAbsent(current, () => [])
          .add(Rect.fromLTRB(left, top, right, bottom));
    }
  }
  return boxes;
}

/// Returns the ayah whose normalized box contains ([x], [y]), or null.
AyahRef? ayahAtNormalizedPoint(
  Map<AyahRef, List<Rect>> boxes,
  double x,
  double y,
) {
  final point = Offset(x, y);
  for (final MapEntry(key: ref, value: rects) in boxes.entries) {
    for (final rect in rects) {
      if (rect.contains(point)) return ref;
    }
  }
  return null;
}

class OfficialPage extends StatefulWidget {
  const OfficialPage({
    super.key,
    required this.pages,
    required this.page,
    required this.marked,
    required this.onAyahTap,
    required this.onAyahLongPress,
    required this.onBlankTap,
    this.stageKey,
    this.onAnchor,
  });

  final OfficialPages pages;
  final MushafPage page;
  final AyahRef? marked;
  final ValueChanged<AyahRef> onAyahTap;
  final ValueChanged<AyahRef> onAyahLongPress;
  final VoidCallback onBlankTap;
  final GlobalKey? stageKey;
  final ValueChanged<AyahAnchor?>? onAnchor;

  @override
  State<OfficialPage> createState() => _OfficialPageState();
}

class _OfficialPageState extends State<OfficialPage> {
  final _imageKey = GlobalKey();
  late PageImage _image;
  late List<AyahRef> _ayahEnds;
  late Map<AyahRef, List<Rect>> _boxes;
  Size _lastSize = Size.zero;
  bool _measureScheduled = false;

  bool get _isOpening => widget.page.number <= 2;

  @override
  void initState() {
    super.initState();
    _rebuildGeometry();
  }

  @override
  void didUpdateWidget(OfficialPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page.number != widget.page.number ||
        oldWidget.pages != widget.pages ||
        oldWidget.page != widget.page) {
      _rebuildGeometry();
    }
  }

  void _rebuildGeometry() {
    _image = widget.pages.page(widget.page.number);
    _ayahEnds = [
      for (final line in widget.page.lines)
        if (line.kind == MushafLineKind.ayah)
          for (final word in line.words)
            if (word.isAyahEnd) AyahRef(word.surah, word.ayah),
    ];
    _boxes = _isOpening ? const {} : officialPageAyahBoxes(widget.page, _image);
  }

  AyahRef? _hitTest(Offset local, Size size) {
    if (size.width <= 0 || size.height <= 0) return null;
    final nx = local.dx / size.width;
    final ny = local.dy / size.height;
    if (_isOpening) {
      if (_ayahEnds.isEmpty || _image.marks.isEmpty) return null;
      final i = medallionAt(_image, widget.page.number, nx, ny);
      return _ayahEnds[math.min(i, _ayahEnds.length - 1)];
    }
    return ayahAtNormalizedPoint(_boxes, nx, ny);
  }

  AyahAnchor? _localAnchor(Size size) {
    final marked = widget.marked;
    if (marked == null || size.isEmpty) return null;
    if (_isOpening) {
      final at = _ayahEnds.indexOf(marked);
      if (at < 0 || at >= _image.marks.length) return null;
      final mark = _image.marks[at];
      final d = 2 * kOfficialMedallionHalf * size.width;
      final rect = Rect.fromCenter(
        center: Offset(mark.x * size.width, mark.y * size.height),
        width: d,
        height: d,
      );
      return (firstLine: rect, lastLine: rect);
    }
    final rects = _boxes[marked];
    if (rects == null || rects.isEmpty) return null;
    Rect scale(Rect r) => Rect.fromLTRB(
      r.left * size.width,
      r.top * size.height,
      r.right * size.width,
      r.bottom * size.height,
    );
    return (firstLine: scale(rects.first), lastLine: scale(rects.last));
  }

  void _scheduleMeasure() {
    if (_measureScheduled ||
        widget.onAnchor == null ||
        widget.stageKey == null ||
        widget.marked == null) {
      return;
    }
    _measureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      if (!mounted || widget.onAnchor == null || widget.stageKey == null) {
        return;
      }
      final imageRect = rectRelativeTo(_imageKey, widget.stageKey!);
      final local = _localAnchor(_lastSize);
      if (imageRect == null || local == null) {
        widget.onAnchor!(null);
        return;
      }
      final shift = imageRect.topLeft;
      widget.onAnchor!((
        firstLine: local.firstLine.shift(shift),
        lastLine: local.lastLine.shift(shift),
      ));
    });
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tint = ayahTint(context);
    final marked = widget.marked;
    final number = widget.page.number;

    return LayoutBuilder(
      builder: (context, box) {
        final scale = math.min(
          math.max(0.0, box.maxWidth - 16) / _image.width,
          math.max(0.0, box.maxHeight - 16) / _image.height,
        );
        final size = Size(_image.width * scale, _image.height * scale);
        _lastSize = size;
        _scheduleMeasure();

        Widget page = Image.asset(
          OfficialPages.asset(number),
          width: size.width,
          height: size.height,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) =>
              const Center(child: Text('تعذّر فتح صورة الصفحة.')),
        );
        if (dark) page = ColorFiltered(colorFilter: _night, child: page);

        Widget? highlight;
        if (marked != null) {
          if (_isOpening) {
            final at = _ayahEnds.indexOf(marked);
            if (at >= 0 && at < _image.marks.length) {
              final mark = _image.marks[at];
              final r = kOfficialMedallionHalf * size.width;
              highlight = Positioned(
                left: mark.x * size.width - r,
                top: mark.y * size.height - r,
                width: 2 * r,
                height: 2 * r,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: tint,
                  ),
                ),
              );
            }
          } else {
            final rects = _boxes[marked];
            if (rects != null && rects.isNotEmpty) {
              highlight = Positioned.fill(
                child: CustomPaint(
                  painter: _AyahBoxesPainter(rects: rects, color: tint),
                ),
              );
            }
          }
        }

        return Center(
          child: Semantics(
            label: 'صفحة ${arabicDigits(number)} من مصحف المدينة',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (tap) {
                final ref = _hitTest(tap.localPosition, size);
                if (ref != null) {
                  widget.onAyahTap(ref);
                } else {
                  widget.onBlankTap();
                }
              },
              onLongPressStart: (press) {
                final ref = _hitTest(press.localPosition, size);
                if (ref != null) widget.onAyahLongPress(ref);
              },
              child: SizedBox.fromSize(
                key: _imageKey,
                size: size,
                child: Stack(children: [?highlight, page]),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AyahBoxesPainter extends CustomPainter {
  const _AyahBoxesPainter({required this.rects, required this.color});

  final List<Rect> rects;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (rects.isEmpty || size.isEmpty) return;
    var path = Path();
    for (final r in rects) {
      final px = Rect.fromLTRB(
        r.left * size.width,
        r.top * size.height,
        r.right * size.width,
        r.bottom * size.height,
      );
      path = Path.combine(PathOperation.union, path, Path()..addRect(px));
    }
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_AyahBoxesPainter old) =>
      old.color != color || old.rects != rects;
}

/// Shown when the build does not include the page images.
class MissingPages extends StatelessWidget {
  const MissingPages({super.key});

  @override
  Widget build(BuildContext context) => const Card(
    child: Padding(
      padding: EdgeInsets.all(16),
      child: Text(
        'صفحات مصحف المدينة غير مضمّنة في هذه النسخة. '
        'اختر مصحف التجويد من قائمة طريقة العرض.',
        textAlign: TextAlign.center,
      ),
    ),
  );
}
