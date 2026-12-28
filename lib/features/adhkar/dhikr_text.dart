/// A dhikr's words. What it quotes from the Quran between ﴿ and ﴾ is drawn
/// from the mushaf's own text, the way the reader draws it.
library;

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../data/app_settings.dart';
import '../../data/quran_models.dart';
import '../../theme/app_theme.dart';
import '../quran/mushaf_text.dart';

final RegExp _quote = RegExp(r'﴿([^﴾]*)﴾');

class DhikrText extends StatefulWidget {
  const DhikrText(this.text, {super.key, this.style, this.maxLines});

  final String text;
  final TextStyle? style;

  /// Cut with an ellipsis past this many lines.
  final int? maxLines;

  @override
  State<DhikrText> createState() => _DhikrTextState();
}

class _DhikrTextState extends State<DhikrText> {
  /// Each quote's mushaf words, null where it was not found.
  Future<List<List<MushafWord>?>>? _found;
  String? _of;

  @override
  Widget build(BuildContext context) {
    final text = widget.text;
    final overflow = widget.maxLines == null ? null : TextOverflow.ellipsis;
    Widget plain() => Text(
      text,
      style: widget.style,
      maxLines: widget.maxLines,
      overflow: overflow,
    );
    if (!_quote.hasMatch(text)) return plain();
    final scope = AppScope.of(context);
    if (_of != text) {
      _of = text;
      _found = Future.wait([
        for (final m in _quote.allMatches(text)) scope.quran.quoted(m[1]!),
      ]);
    }
    return FutureBuilder<List<List<MushafWord>?>>(
      future: _found,
      builder: (context, snapshot) {
        final found = snapshot.data;
        if (found == null || snapshot.connectionState != ConnectionState.done) {
          return plain();
        }
        final colors = AppColors.of(context);
        final base = DefaultTextStyle.of(context).style.merge(widget.style);
        final ayah = quranStyle(
          (base.fontSize ?? 16) * 1.15,
          base.color ?? colors.mushafInk,
          height: base.height,
        );
        final spans = <InlineSpan>[];
        var at = 0;
        var i = 0;
        for (final match in _quote.allMatches(text)) {
          final words = found[i++];
          // Not found word for word: left as it is written.
          if (words == null) continue;
          spans.add(TextSpan(text: text.substring(at, match.start)));
          spans.add(
            TextSpan(
              style: ayah,
              children: [
                const TextSpan(text: '﴿ '),
                ...joinedWords(words, colors, scope.user.tajweedEnabled),
                const TextSpan(text: ' ﴾'),
              ],
            ),
          );
          at = match.end;
        }
        spans.add(TextSpan(text: text.substring(at)));
        return Text.rich(
          TextSpan(children: spans),
          style: widget.style,
          locale: kQuranLocale,
          maxLines: widget.maxLines,
          overflow: overflow,
        );
      },
    );
  }
}
