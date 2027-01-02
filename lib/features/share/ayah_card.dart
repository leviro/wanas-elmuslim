/// An ayah on the app's navy, ready to send.
library;

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../data/quran_models.dart';
import '../../theme/app_theme.dart';
import '../../theme/brand.dart';
import '../quran/tafsir_sheet.dart' show kTafsirCredit;
import 'ayah_pages.dart';
import 'share_image.dart';

class AyahCard extends StatelessWidget {
  const AyahCard({
    super.key,
    required this.text,
    required this.surahName,
    required this.ref,
  });

  final String text;
  final String surahName;
  final AyahRef ref;

  @override
  Widget build(BuildContext context) => DefaultTextStyle(
    // The picture's own text style: never an underline from around it.
    style: const TextStyle(decoration: TextDecoration.none),
    child: ColoredBox(
      color: BrandPalette.navy,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 36, 28, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: kMushafFont,
                // Long ayahs stay on one picture of a readable height.
                fontSize: text.length > 600
                    ? 18
                    : (text.length > 250 ? 22 : 28),
                height: 2.1,
                color: BrandPalette.cream,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'سورة $surahName · ${arabicDigits(ref.ayah)}',
              style: const TextStyle(
                fontFamily: kUiFont,
                fontSize: 15,
                color: BrandPalette.amber,
              ),
            ),
            const SizedBox(height: 28),
            const CardSignature(),
          ],
        ),
      ),
    ),
  );
}

/// The app's mark at the foot of a shared picture.
class CardSignature extends StatelessWidget {
  const CardSignature({super.key, this.color = BrandPalette.cream});

  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      BrandMark(size: 22, color: color, flame: BrandPalette.amber),
      const SizedBox(width: 8),
      Text(
        'ونس المسلم',
        style: TextStyle(
          fontFamily: kUiFont,
          fontSize: 13,
          color: color.withValues(alpha: 0.8),
        ),
      ),
    ],
  );
}

/// Opens the ayah to send as pictures or words, with its commentary if asked.
Future<void> shareAyahImage(
  BuildContext context, {
  required String text,
  required String surahName,
  required AyahRef ref,
  bool withTafsir = false,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => AyahShareScreen(
      text: text,
      surahName: surahName,
      ref: ref,
      withTafsir: withTafsir,
    ),
  ),
);

class AyahShareScreen extends StatefulWidget {
  const AyahShareScreen({
    super.key,
    required this.text,
    required this.surahName,
    required this.ref,
    this.withTafsir = false,
  });

  final String text;
  final String surahName;
  final AyahRef ref;
  final bool withTafsir;

  @override
  State<AyahShareScreen> createState() => _AyahShareScreenState();
}

class _AyahShareScreenState extends State<AyahShareScreen> {
  late bool _withTafsir = widget.withTafsir;
  String? _tafsir;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  Future<void> _load() async {
    final tafsir = await AppScope.of(context).quran.tafsir(widget.ref);
    if (mounted) setState(() => _tafsir = tafsir);
  }

  @override
  Widget build(BuildContext context) {
    final tafsir = _tafsir;
    final layout = _withTafsir && tafsir != null
        ? layOutAyah(widget.text, tafsir)
        : null;
    final reference = '[${widget.surahName}: ${arabicDigits(widget.ref.ayah)}]';
    final words = [
      '${widget.text} $reference',
      if (_withTafsir && tafsir != null) ...[
        'التفسير الميسر:\n$tafsir',
        kTafsirCredit,
      ],
    ].join('\n\n');
    return ShareImagePreview(
      title: 'مشاركة الآية',
      fileName: 'ayah-${widget.ref.surah}-${widget.ref.ayah}.png',
      words: words,
      cards: layout == null
          ? [
              AyahCard(
                text: widget.text,
                surahName: widget.surahName,
                ref: widget.ref,
              ),
            ]
          : [
              for (final (i, pieces) in layout.pages.indexed)
                AyahPage(
                  pieces: pieces,
                  surahName: widget.surahName,
                  ref: widget.ref,
                  page: i + 1,
                  pages: layout.pages.length,
                  height: layout.height,
                ),
            ],
      controls: SwitchListTile(
        title: const Text('مع التفسير الميسر'),
        value: _withTafsir,
        onChanged: (on) => setState(() => _withTafsir = on),
      ),
    );
  }
}
