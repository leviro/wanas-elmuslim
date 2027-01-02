/// The short commentary on an ayah, with the next and the one before.
library;

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../data/quran_models.dart';
import '../../theme/app_theme.dart';
import '../share/ayah_card.dart';
import '../../widgets/async_states.dart';

/// Shown under every commentary, as the publisher's terms ask.
const String kTafsirCredit =
    'التفسير الميسر، مجمع الملك فهد لطباعة المصحف الشريف، '
    'من موسوعة القرآن الكريم QuranEnc.com، الإصدار V1.0.1';

Future<void> showTafsir(BuildContext context, AyahRef ref) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder: (context, controller) =>
            _Tafsir(start: ref, controller: controller),
      ),
    );

class _Tafsir extends StatefulWidget {
  const _Tafsir({required this.start, required this.controller});

  final AyahRef start;
  final ScrollController controller;

  @override
  State<_Tafsir> createState() => _TafsirState();
}

typedef _Explained = ({
  AyahRef ref,
  String surah,
  int count,
  String ayah,
  String text,
});

class _TafsirState extends State<_Tafsir> {
  late AyahRef _ref = widget.start;
  Future<_Explained>? _explained;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _explained ??= _load(_ref);
  }

  Future<_Explained> _load(AyahRef ref) async {
    final quran = AppScope.of(context).quran;
    final surah = (await quran.surahs())[ref.surah - 1];
    return (
      ref: ref,
      surah: surah.name,
      count: surah.ayahCount,
      ayah: await quran.ayahText(ref),
      text: await quran.tafsir(ref),
    );
  }

  void _show(AyahRef ref) {
    setState(() {
      _ref = ref;
      _explained = _load(ref);
    });
    if (widget.controller.hasClients) widget.controller.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: AppColors.of(context).muted,
    );

    return FutureBuilder<_Explained>(
      future: _explained,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingState();
        }
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: ErrorState(
              message: 'تعذّر تحميل التفسير.',
              onRetry: () {
                final future = _load(_ref);

                setState(() {
                  _explained = future;
                });
              },
            ),
          );
        }
        final explained = snapshot.data;
        if (explained == null) {
          return const EmptyState(message: 'التفسير غير متاح.');
        }
        final ref = explained.ref;
        return ListView(
          controller: widget.controller,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Text(
              'سورة ${explained.surah} · الآية ${arabicDigits(ref.ayah)}',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            Text(
              explained.ayah,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: kMushafFont,
                fontSize: 24,
                height: 2,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              explained.text,
              style: theme.textTheme.bodyLarge?.copyWith(height: 2),
            ),
            const SizedBox(height: 12),
            Text(kTafsirCredit, style: muted),
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton.icon(
                  onPressed: ref.ayah > 1
                      ? () => _show(AyahRef(ref.surah, ref.ayah - 1))
                      : null,
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: const Text('السابقة'),
                ),
                TextButton.icon(
                  onPressed: ref.ayah < explained.count
                      ? () => _show(AyahRef(ref.surah, ref.ayah + 1))
                      : null,
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: const Text('التالية'),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'مشاركة مع التفسير',
                  icon: const Icon(Icons.share_outlined),
                  onPressed: () => shareAyahImage(
                    context,
                    text: explained.ayah,
                    surahName: explained.surah,
                    ref: ref,
                    withTafsir: true,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
