/// The same page as a list: its ayat one under another.
library;

import 'package:material_ui/material_ui.dart';

import '../../data/quran_models.dart';
import '../../theme/app_theme.dart';
import 'mushaf_text.dart';

class MushafListPage extends StatefulWidget {
  const MushafListPage({
    super.key,
    required this.page,
    required this.surahs,
    required this.basmala,
    required this.tajweed,
    required this.fontSize,
    required this.marked,
    required this.reveal,
    required this.onAyahTap,
    required this.onAyahLongPress,
    this.stageKey,
    this.onAnchor,
  });

  final MushafPage page;
  final List<Surah> surahs;

  /// Words shown above a surah that opens with the basmala.
  final List<MushafWord> basmala;
  final bool tajweed;
  final double fontSize;

  /// Ayah drawn with a tinted background.
  final AyahRef? marked;

  /// Ayah scrolled into view when the list opens.
  final AyahRef? reveal;
  final ValueChanged<AyahRef> onAyahTap;
  final ValueChanged<AyahRef> onAyahLongPress;
  final GlobalKey? stageKey;
  final ValueChanged<AyahAnchor?>? onAnchor;

  @override
  State<MushafListPage> createState() => _MushafListPageState();
}

class _MushafListPageState extends State<MushafListPage> {
  final _revealKey = GlobalKey();
  final _markedKey = GlobalKey();
  bool _measureScheduled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bringIntoView());
  }

  void _bringIntoView() {
    final target = _revealKey.currentContext;
    if (!mounted || target == null) return;
    // Only this list's position: Scrollable.ensureVisible would also move the
    // surrounding PageView while it is being swiped.
    Scrollable.of(target).position.ensureVisible(
      target.findRenderObject()!,
      alignment: 0.1,
      duration: motionDuration(context),
      curve: Curves.easeOutCubic,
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
      final key = widget.marked == widget.reveal ? _revealKey : _markedKey;
      final rect = rectRelativeTo(key, widget.stageKey!);
      widget.onAnchor!(rect == null ? null : (firstLine: rect, lastLine: rect));
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final ayat = <AyahRef, List<MushafWord>>{};
    for (final line in widget.page.lines) {
      if (line.kind != MushafLineKind.ayah) continue;
      for (final word in line.words) {
        ayat.putIfAbsent(AyahRef(word.surah, word.ayah), () => []).add(word);
      }
    }

    _scheduleMeasure();

    final children = <Widget>[];
    for (final MapEntry(key: ref, value: words) in ayat.entries) {
      if (ref.ayah == 1) {
        children.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: SurahFrame(
              name: widget.surahs[ref.surah - 1].name,
              fontSize: widget.fontSize,
              height: widget.fontSize * 2.4,
            ),
          ),
        );
        // Al-Fatiha counts the basmala as its first ayah; At-Tawbah has none.
        if (ref.surah != 1 && ref.surah != 9) {
          children.add(
            Text.rich(
              TextSpan(
                children: _joined(widget.basmala, colors, widget.tajweed),
              ),
              style: quranStyle(widget.fontSize, colors.mushafInk, height: 1.9),
              locale: kQuranLocale,
              textAlign: TextAlign.center,
            ),
          );
        }
      } else if (children.isNotEmpty) {
        children.add(const Divider(height: 1));
      }
      final GlobalKey? measureKey = ref == widget.reveal
          ? _revealKey
          : ref == widget.marked
          ? _markedKey
          : null;
      children.add(
        _AyahTile(
          key: ValueKey('ayah-${ref.surah}-${ref.ayah}'),
          measureKey: measureKey,
          words: words,
          tajweed: widget.tajweed,
          fontSize: widget.fontSize,
          marked: ref == widget.marked,
          onTap: () => widget.onAyahTap(ref),
          onLongPress: () => widget.onAyahLongPress(ref),
        ),
      );
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (_) {
        _scheduleMeasure();
        return false;
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

List<InlineSpan> _joined(
  List<MushafWord> words,
  AppColors colors,
  bool tajweed,
) => [
  for (var i = 0; i < words.length; i++) ...[
    if (i > 0) const TextSpan(text: ' '),
    wordSpan(words[i], colors: colors, tajweed: tajweed),
  ],
];

class _AyahTile extends StatelessWidget {
  const _AyahTile({
    super.key,
    this.measureKey,
    required this.words,
    required this.tajweed,
    required this.fontSize,
    required this.marked,
    required this.onTap,
    required this.onLongPress,
  });

  final GlobalKey? measureKey;
  final List<MushafWord> words;
  final bool tajweed;
  final double fontSize;
  final bool marked;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPress: onLongPress,
      child: ColoredBox(
        key: measureKey,
        color: marked ? ayahTint(context) : Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Text.rich(
              TextSpan(children: _joined(words, colors, tajweed)),
              style: quranStyle(fontSize, colors.mushafInk, height: 1.9),
              locale: kQuranLocale,
            ),
          ),
        ),
      ),
    );
  }
}
