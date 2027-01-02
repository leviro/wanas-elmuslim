/// The printed page: the Madani line breaks, justified, one font size per page.
library;

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dates.dart';
import '../../data/quran_models.dart';
import '../../theme/app_theme.dart';
import 'mushaf_text.dart';

/// Smallest gap between two words of a justified line, in font sizes.
const double _minGapEm = 0.12;

/// Gap between two words of a centred line, in font sizes.
const double _spaceEm = 0.22;

/// Height of a line of the Quran font, in font sizes.
const double _lineEm = 1.78;

/// How far below the middle of its natural line box the ink of the mushaf font is
/// centred, in font sizes.
const double kQuranInkDropEm = 0.12;

/// Line spacing never exceeds this, so a tall screen keeps the printed block
/// centred instead of pulling the lines apart.
const double _maxPitchEm = 2.2;

/// Below this size the page scrolls instead of shrinking further.
const double _minReadable = 16;

const double _margin = 8;
const double _maxWidth = 600;

/// A surah's closing line shorter than this share of the widest is centred.
const double _shortEnding = 0.72;

/// The line above a centred ending is centred too when shorter than this.
const double _shortBeforeEnding = 0.65;

/// Widths of one page's lines, independent of the screen.
class PageMeasure {
  const PageMeasure._(this.widestEm, this.centred);

  factory PageMeasure.of(MushafPage page, List<Surah> surahs) {
    // Pages 1 and 2 are set centred in print.
    final opening = page.number <= 2;
    final gap = opening ? _spaceEm : _minGapEm;
    final widths = [
      for (final line in page.lines)
        line.words.isEmpty
            ? 0.0
            : line.words.fold(0.0, (sum, w) => sum + _widthEm(w.text)) +
                  (line.words.length - 1) * gap,
    ];
    final widest = widths.reduce(math.max);

    bool endsSurah(MushafLine line) {
      if (line.words.isEmpty) return false;
      final last = line.words.last;
      return last.isAyahEnd && last.ayah == surahs[last.surah - 1].ayahCount;
    }

    final centred = <int>{};
    var nextIsCentredEnding = false;
    for (var i = page.lines.length - 1; i >= 0; i--) {
      final line = page.lines[i];
      final ratio = widths[i] / widest;
      final ends = endsSurah(line);
      final isCentred =
          opening ||
          line.kind == MushafLineKind.basmala ||
          (ends && ratio < _shortEnding) ||
          (nextIsCentredEnding && ratio < _shortBeforeEnding);
      if (isCentred) centred.add(line.number);
      nextIsCentredEnding = isCentred && ends;
    }
    return PageMeasure._(widest, centred);
  }

  /// Natural width of the widest line, in font sizes.
  final double widestEm;

  /// Numbers of the lines that are centred rather than justified.
  final Set<int> centred;

  static double _widthEm(String text) {
    const size = 100.0;
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: quranStyle(size, const Color(0xFF000000)),
      ),
      textDirection: TextDirection.rtl,
      locale: kQuranLocale,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width / size;
  }
}

class MushafLinesPage extends StatefulWidget {
  const MushafLinesPage({
    super.key,
    required this.page,
    required this.measure,
    required this.surahs,
    required this.tajweed,
    required this.marked,
    required this.onAyahTap,
    required this.onAyahLongPress,
    this.stageKey,
    this.onAnchor,
  });

  final MushafPage page;
  final PageMeasure measure;
  final List<Surah> surahs;
  final bool tajweed;

  /// Ayah drawn with a tinted background.
  final AyahRef? marked;
  final ValueChanged<AyahRef> onAyahTap;
  final ValueChanged<AyahRef> onAyahLongPress;
  final GlobalKey? stageKey;
  final ValueChanged<AyahAnchor?>? onAnchor;

  @override
  State<MushafLinesPage> createState() => _MushafLinesPageState();
}

class _MushafLinesPageState extends State<MushafLinesPage> {
  final _firstStart = GlobalKey();
  final _firstEnd = GlobalKey();
  final _lastStart = GlobalKey();
  final _lastEnd = GlobalKey();
  bool _hasFirstEnd = false;
  bool _hasLastLine = false;
  bool _hasLastEnd = false;
  bool _measureScheduled = false;

  bool _isMarked(MushafWord w) =>
      widget.marked?.surah == w.surah && widget.marked?.ayah == w.ayah;

  ({
    int firstLine,
    int firstStart,
    int firstEnd,
    int lastLine,
    int lastStart,
    int lastEnd,
  })?
  _markedRange() {
    if (widget.marked == null) return null;
    int? firstLine, firstStart, firstEnd;
    int? lastLine, lastStart, lastEnd;
    for (var li = 0; li < widget.page.lines.length; li++) {
      final words = widget.page.lines[li].words;
      int? lineFirst, lineLast;
      for (var wi = 0; wi < words.length; wi++) {
        if (_isMarked(words[wi])) {
          lineFirst ??= wi;
          lineLast = wi;
        }
      }
      if (lineFirst != null) {
        if (firstLine == null) {
          firstLine = li;
          firstStart = lineFirst;
          firstEnd = lineLast;
        }
        lastLine = li;
        lastStart = lineFirst;
        lastEnd = lineLast;
      }
    }
    if (firstLine == null) return null;
    return (
      firstLine: firstLine,
      firstStart: firstStart!,
      firstEnd: firstEnd!,
      lastLine: lastLine!,
      lastStart: lastStart!,
      lastEnd: lastEnd!,
    );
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
      final stage = widget.stageKey!;
      final firstA = rectRelativeTo(_firstStart, stage);
      if (firstA == null) {
        widget.onAnchor!(null);
        return;
      }
      final firstB = _hasFirstEnd ? rectRelativeTo(_firstEnd, stage) : null;
      final firstLine = firstB == null
          ? firstA
          : firstA.expandToInclude(firstB);

      Rect lastLine = firstLine;
      if (_hasLastLine) {
        final lastA = rectRelativeTo(_lastStart, stage);
        if (lastA != null) {
          final lastB = _hasLastEnd ? rectRelativeTo(_lastEnd, stage) : null;
          lastLine = lastB == null ? lastA : lastA.expandToInclude(lastB);
        }
      }
      widget.onAnchor!((firstLine: firstLine, lastLine: lastLine));
    });
  }

  @override
  Widget build(BuildContext context) {
    // The page is fitted to the screen, so system text settings, which would
    // change word widths, do not apply to it.
    return MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.noScaling, boldText: false),
      child: LayoutBuilder(builder: _layout),
    );
  }

  Widget _layout(BuildContext context, BoxConstraints box) {
    final width = math.min(box.maxWidth - 2 * _margin, _maxWidth);
    final height = math.max(0.0, box.maxHeight - 2 * _margin);
    // 0.998 absorbs floating point error in the sum of word widths.
    final byWidth = width * 0.998 / widget.measure.widestEm;
    final spread = height / widget.page.lines.length;
    final byHeight = spread / _lineEm;
    final scrolls = byHeight < math.min(byWidth, _minReadable);
    final size = scrolls ? byWidth : math.min(byWidth, byHeight);
    final pitch = scrolls
        ? size * _lineEm
        : math.min(spread, size * (widget.page.number <= 2 ? 3 : _maxPitchEm));

    final range = _markedRange();
    _hasFirstEnd = range != null && range.firstEnd != range.firstStart;
    _hasLastLine = range != null && range.lastLine != range.firstLine;
    _hasLastEnd =
        range != null && _hasLastLine && range.lastEnd != range.lastStart;
    _scheduleMeasure();

    GlobalKey? keyFor(int lineIndex, int wordIndex) {
      if (range == null) return null;
      if (lineIndex == range.firstLine) {
        if (wordIndex == range.firstStart) return _firstStart;
        if (wordIndex == range.firstEnd && _hasFirstEnd) return _firstEnd;
      } else if (lineIndex == range.lastLine && _hasLastLine) {
        if (wordIndex == range.lastStart) return _lastStart;
        if (wordIndex == range.lastEnd && _hasLastEnd) return _lastEnd;
      }
      return null;
    }

    final lines = SizedBox(
      width: width,
      child: _HighlightLinesBox(
        marked: widget.marked,
        color: ayahTint(context),
        pitch: pitch,
        drop: _inkDrop(size, pitch),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var li = 0; li < widget.page.lines.length; li++)
              SizedBox(
                key: ValueKey(
                  'mushaf-line-${widget.page.number}-${widget.page.lines[li].number}',
                ),
                height: pitch,
                child: widget.page.lines[li].kind == MushafLineKind.surahName
                    ? Center(
                        child: SurahFrame(
                          name: widget
                              .surahs[widget.page.lines[li].surah - 1]
                              .name,
                          fontSize: size,
                          height: math.min(pitch * 0.86, size * 2.2),
                        ),
                      )
                    : _words(
                        context,
                        widget.page.lines[li],
                        li,
                        size,
                        pitch,
                        keyFor,
                      ),
              ),
          ],
        ),
      ),
    );
    if (!scrolls) return Center(child: lines);
    return NotificationListener<ScrollNotification>(
      onNotification: (_) {
        _scheduleMeasure();
        return false;
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: _margin),
        child: Center(child: lines),
      ),
    );
  }

  /// How far the highlight moves down from a line's slot to sit on its ink. A
  /// font box taller than the slot is laid from the top of it, which puts the
  /// ink lower still.
  double _inkDrop(double size, double pitch) {
    final painter = TextPainter(
      text: TextSpan(
        text: ' ',
        style: quranStyle(size, const Color(0xFF000000)),
      ),
      textDirection: TextDirection.rtl,
      locale: kQuranLocale,
    )..layout();
    final overflow = math.max(0.0, painter.height - pitch);
    painter.dispose();
    return overflow / 2 + size * kQuranInkDropEm;
  }

  Widget _words(
    BuildContext context,
    MushafLine line,
    int lineIndex,
    double size,
    double pitch,
    GlobalKey? Function(int lineIndex, int wordIndex) keyFor,
  ) {
    final colors = AppColors.of(context);
    final style = quranStyle(size, colors.mushafInk);
    final centred = widget.measure.centred.contains(line.number);

    final children = <Widget>[];
    for (var i = 0; i < line.words.length; i++) {
      final word = line.words[i];
      if (i > 0) {
        final prev = line.words[i - 1];
        final sameAyah =
            word.ayah > 0 && prev.surah == word.surah && prev.ayah == word.ayah;
        Widget gap = SizedBox(height: pitch, width: double.infinity);
        if (sameAyah) {
          final ref = AyahRef(word.surah, word.ayah);
          gap = GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => widget.onAyahTap(ref),
            onLongPress: () => widget.onAyahLongPress(ref),
            child: gap,
          );
        }
        children.add(
          centred
              ? SizedBox(width: size * _spaceEm, child: gap)
              : Expanded(child: gap),
        );
      }

      final text = Text.rich(
        wordSpan(word, colors: colors, tajweed: widget.tajweed),
        style: style,
        locale: kQuranLocale,
        softWrap: false,
        maxLines: 1,
        overflow: TextOverflow.visible,
      );
      final marked = _isMarked(word);
      Widget cell = SizedBox(
        key: marked ? keyFor(lineIndex, i) : null,
        height: pitch,
        child: Center(widthFactor: 1, child: text),
      );
      if (marked) {
        cell = _MarkedWord(
          lineIndex: lineIndex,
          touchesRightEdge: !centred && i == 0,
          touchesLeftEdge:
              !centred && i == line.words.length - 1 && line.words.length > 1,
          child: cell,
        );
      }
      // Ayah 0 is the basmala above a surah, which is not an ayah of it.
      if (word.ayah > 0) {
        final ref = AyahRef(word.surah, word.ayah);
        cell = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onAyahTap(ref),
          onLongPress: () => widget.onAyahLongPress(ref),
          child: cell,
        );
        if (word.isAyahEnd) {
          cell = Semantics(
            label: 'آية ${arabicDigits(word.ayah)}',
            child: cell,
          );
        }
      }
      children.add(cell);
    }
    return Row(
      textDirection: TextDirection.rtl,
      mainAxisAlignment: centred
          ? MainAxisAlignment.center
          : MainAxisAlignment.spaceBetween,
      children: children,
    );
  }
}

/// Paints one continuous highlight block behind all marked words and lines at
/// full line pitch, with no gaps between words or adjacent lines.
class _HighlightLinesBox extends SingleChildRenderObjectWidget {
  const _HighlightLinesBox({
    required this.marked,
    required this.color,
    required this.pitch,
    required this.drop,
    required super.child,
  });

  final AyahRef? marked;
  final Color color;
  final double pitch;
  final double drop;

  @override
  _RenderHighlightLinesBox createRenderObject(BuildContext context) =>
      _RenderHighlightLinesBox(
        marked: marked,
        color: color,
        pitch: pitch,
        drop: drop,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderHighlightLinesBox renderObject,
  ) {
    renderObject
      ..marked = marked
      ..color = color
      ..pitch = pitch
      ..drop = drop;
  }
}

class _RenderHighlightLinesBox extends RenderProxyBox {
  _RenderHighlightLinesBox({
    required AyahRef? marked,
    required Color color,
    required double pitch,
    required double drop,
  }) : _marked = marked,
       _color = color,
       _pitch = pitch,
       _drop = drop;

  AyahRef? _marked;
  Color _color;
  double _pitch;
  double _drop;

  set marked(AyahRef? value) {
    if (_marked == value) return;
    _marked = value;
    markNeedsPaint();
  }

  set color(Color value) {
    if (_color == value) return;
    _color = value;
    markNeedsPaint();
  }

  set pitch(double value) {
    if (_pitch == value) return;
    _pitch = value;
    markNeedsPaint();
  }

  set drop(double value) {
    if (_drop == value) return;
    _drop = value;
    markNeedsPaint();
  }

  List<Rect> _highlightRects() {
    if (_marked == null || size.isEmpty) return const [];
    final spans = <int, ({double left, double right})>{};
    void visit(RenderObject node) {
      if (node is _RenderMarkedWord) {
        final topLeft = node.localToGlobal(Offset.zero, ancestor: this);
        final left = node.touchesLeftEdge ? 0.0 : topLeft.dx;
        final right = node.touchesRightEdge
            ? size.width
            : topLeft.dx + node.size.width;
        final prev = spans[node.lineIndex];
        spans[node.lineIndex] = prev == null
            ? (left: left, right: right)
            : (
                left: math.min(prev.left, left),
                right: math.max(prev.right, right),
              );
        return;
      }
      node.visitChildren(visit);
    }

    visit(this);
    if (spans.isEmpty) return const [];
    final indices = spans.keys.toList()..sort();
    return [
      for (final li in indices)
        Rect.fromLTRB(
          spans[li]!.left,
          li * _pitch + _drop,
          spans[li]!.right,
          (li + 1) * _pitch + _drop,
        ),
    ];
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final rects = _highlightRects();
    if (rects.isNotEmpty) {
      var path = Path();
      for (final rect in rects) {
        path = Path.combine(
          PathOperation.union,
          path,
          Path()..addRect(rect.shift(offset)),
        );
      }
      context.canvas.drawPath(path, Paint()..color = _color);
    }
    super.paint(context, offset);
  }
}

/// Marks a highlighted word so [_RenderHighlightLinesBox] can merge all marked
/// words on a line into one continuous band.
class _MarkedWord extends SingleChildRenderObjectWidget {
  const _MarkedWord({
    required this.lineIndex,
    required this.touchesRightEdge,
    required this.touchesLeftEdge,
    required super.child,
  });

  final int lineIndex;
  final bool touchesRightEdge;
  final bool touchesLeftEdge;

  @override
  _RenderMarkedWord createRenderObject(BuildContext context) =>
      _RenderMarkedWord(
        lineIndex: lineIndex,
        touchesRightEdge: touchesRightEdge,
        touchesLeftEdge: touchesLeftEdge,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMarkedWord renderObject,
  ) {
    renderObject
      ..lineIndex = lineIndex
      ..touchesRightEdge = touchesRightEdge
      ..touchesLeftEdge = touchesLeftEdge;
  }
}

class _RenderMarkedWord extends RenderProxyBox {
  _RenderMarkedWord({
    required this.lineIndex,
    required this.touchesRightEdge,
    required this.touchesLeftEdge,
  });

  int lineIndex;
  bool touchesRightEdge;
  bool touchesLeftEdge;
}
