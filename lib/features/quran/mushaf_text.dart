/// Drawing of Quran words, shared by the page view and the verse list.
///
/// Word strings are shown exactly as stored. Tajweed colour is applied as
/// child spans over the same string, so shaping and letter joining are kept.
library;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/quran_models.dart';
import '../../theme/app_theme.dart';

const Locale kQuranLocale = Locale('ar');

const Duration _motion = Duration(milliseconds: 240);

/// The app's standard transition time, or zero when animations are off.
Duration motionDuration(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : _motion;

/// Background of the selected or highlighted ayah: blue with strong contrast
/// against both light cream paper and dark black paper, while keeping ink readable.
Color ayahTint(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFF4A9BFF).withValues(alpha: 0.48)
    : const Color(0xFF1565C0).withValues(alpha: 0.46);

/// Topmost and bottommost highlighted line bounds of a selected ayah, in the
/// reader stage's coordinate space.
typedef AyahAnchor = ({Rect firstLine, Rect lastLine});

/// Bounds of [targetKey] in [ancestorKey]'s coordinates, or null if not laid out.
Rect? rectRelativeTo(GlobalKey targetKey, GlobalKey ancestorKey) {
  final target = targetKey.currentContext?.findRenderObject();
  final ancestor = ancestorKey.currentContext?.findRenderObject();
  if (target is! RenderBox || ancestor is! RenderBox) return null;
  if (!target.hasSize ||
      !ancestor.hasSize ||
      !target.attached ||
      !ancestor.attached) {
    return null;
  }
  final topLeft = target.localToGlobal(Offset.zero, ancestor: ancestor);
  return topLeft & target.size;
}

/// True when two anchors agree within half a logical pixel.
bool sameAnchor(AyahAnchor? a, AyahAnchor? b) {
  if (identical(a, b)) return true;
  if (a == null || b == null) return false;
  bool sameRect(Rect x, Rect y) =>
      (x.left - y.left).abs() < 0.5 &&
      (x.top - y.top).abs() < 0.5 &&
      (x.right - y.right).abs() < 0.5 &&
      (x.bottom - y.bottom).abs() < 0.5;
  return sameRect(a.firstLine, b.firstLine) && sameRect(a.lastLine, b.lastLine);
}

/// Complete style (`inherit: false`), so measuring and painting agree.
///
/// AmiriQuran ships only Regular, so [FontWeight.w600] invokes Flutter's
/// synthetic bold without changing glyph advance widths or line justification.
TextStyle quranStyle(double size, Color color, {double? height}) => TextStyle(
  inherit: false,
  fontFamily: kQuranFont,
  fontSize: size,
  fontWeight: FontWeight.w600,
  height: height,
  color: color,
  textBaseline: TextBaseline.alphabetic,
  letterSpacing: 0,
  wordSpacing: 0,
  decoration: TextDecoration.none,
);

/// [words] in order, a space between each.
List<InlineSpan> joinedWords(
  List<MushafWord> words,
  AppColors colors,
  bool tajweed,
) => [
  for (var i = 0; i < words.length; i++) ...[
    if (i > 0) const TextSpan(text: ' '),
    wordSpan(words[i], colors: colors, tajweed: tajweed),
  ],
];

/// One word, coloured by tajweed group when [tajweed] is on. Ayah medallions
/// always take the marker colour.
TextSpan wordSpan(
  MushafWord word, {
  required AppColors colors,
  required bool tajweed,
  TextStyle? style,
  GestureRecognizer? recognizer,
}) {
  if (word.isAyahEnd) {
    final marker = TextStyle(color: colors.ayahMarker);
    return TextSpan(
      text: word.text,
      style: style?.merge(marker) ?? marker,
      recognizer: recognizer,
    );
  }
  if (!tajweed || word.spans.isEmpty) {
    return TextSpan(text: word.text, style: style);
  }
  final children = <TextSpan>[];
  var at = 0;
  for (final span in word.spans) {
    if (span.start > at) {
      children.add(TextSpan(text: word.text.substring(at, span.start)));
    }
    children.add(
      TextSpan(
        text: word.text.substring(span.start, span.end),
        style: TextStyle(color: colors.tajweed[span.group]),
      ),
    );
    at = span.end;
  }
  if (at < word.text.length) {
    children.add(TextSpan(text: word.text.substring(at)));
  }
  return TextSpan(style: style, children: children);
}

/// Framed surah title, as printed between surahs.
class SurahFrame extends StatelessWidget {
  const SurahFrame({
    super.key,
    required this.name,
    required this.fontSize,
    required this.height,
  });

  /// Surah name without the word "سورة".
  final String name;
  final double fontSize;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      header: true,
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: CustomPaint(
          painter: _FramePainter(colors.ayahMarker),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: height, vertical: 3),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'سُورَةُ $name',
                style: quranStyle(fontSize, colors.mushafInk),
                locale: kQuranLocale,
                textScaler: TextScaler.noScaling,
                maxLines: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A double rule with a small eight-point star at each end.
class _FramePainter extends CustomPainter {
  const _FramePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final box = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(box.deflate(0.6), const Radius.circular(8)),
      line,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(box.deflate(4), const Radius.circular(5)),
      line..strokeWidth = 0.6,
    );

    line.strokeWidth = 1;
    final radius = size.height * 0.24;
    for (final x in [size.height * 0.55, size.width - size.height * 0.55]) {
      final centre = Offset(x, size.height / 2);
      final square = Rect.fromCircle(center: centre, radius: radius * 0.72);
      canvas.drawRect(square, line);
      canvas.drawPath(
        Path()
          ..moveTo(centre.dx, centre.dy - radius)
          ..lineTo(centre.dx + radius, centre.dy)
          ..lineTo(centre.dx, centre.dy + radius)
          ..lineTo(centre.dx - radius, centre.dy)
          ..close(),
        line,
      );
      canvas.drawCircle(centre, radius * 0.28, line);
    }
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.color != color;
}
