/// The ayah and the dhikr of the day.
library;

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../core/tick.dart';
import '../../data/adhkar_repository.dart';
import '../../data/app_settings.dart';
import '../../data/checklist.dart';
import '../../data/daily.dart';
import '../../data/prayer/prayer_calculator.dart';
import '../../data/quran_models.dart';
import '../../theme/app_theme.dart';
import '../adhkar/adhkar_category_screen.dart';
import '../adhkar/dhikr_text.dart';
import '../quran/open_mushaf.dart';
import '../share/ayah_card.dart';
import '../../widgets/async_states.dart';

typedef _Daily = ({
  AyahRef ref,
  String ayah,
  String surah,
  int page,
  AdhkarCategory category,
  DhikrItem dhikr,
});

class DailyCard extends StatefulWidget {
  const DailyCard({super.key});

  @override
  State<DailyCard> createState() => _DailyCardState();
}

class _DailyCardState extends State<DailyCard> {
  Future<_Daily>? _daily;
  int? _day;

  /// The day's pair, read again when the day has changed.
  Future<_Daily> _today(AppScope scope) {
    final today = logicalDay(scope.user.prayerConfig, scope.clock());
    if (_day != dayNumber(today)) {
      _day = dayNumber(today);
      _daily = _load(scope, today);
    }
    return _daily!;
  }

  Future<_Daily> _load(AppScope scope, DateTime now) async {
    final ref = ayahOfDay(now);
    final surahs = await scope.quran.surahs();
    final (:category, :dhikr) = await dhikrOfDay(scope.adhkar, now);
    return (
      ref: ref,
      ayah: await scope.quran.ayahText(ref),
      surah: surahs[ref.surah - 1].name,
      page: await scope.quran.pageOf(ref),
      category: category,
      dhikr: dhikr,
    );
  }

  Future<void> _setChecked(String id, bool on) async {
    final scope = AppScope.of(context);
    if (on) await playTick();
    await scope.user.setChecked(
      id,
      logicalDay(scope.user.prayerConfig, scope.clock()),
      on,
    );
  }

  /// The ayah in full until it is read, then one line saying so.
  Widget _ayah(BuildContext context, _Daily daily, bool read) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: AppColors.of(context).muted,
    );
    final where = 'سورة ${daily.surah} · ${arabicDigits(daily.ref.ayah)}';
    void open() => openMushaf(context, page: daily.page, highlight: daily.ref);

    if (read) {
      return ListTile(
        dense: true,
        leading: Icon(
          Icons.check_circle_rounded,
          color: AppColors.of(context).accent,
        ),
        title: const Text('قرأت آية اليوم'),
        subtitle: Text(where),
        trailing: IconButton(
          tooltip: 'لم أقرأها',
          icon: const Icon(Icons.undo_rounded),
          onPressed: () => _setChecked(kDailyAyahCheck, false),
        ),
        onTap: open,
      );
    }
    return InkWell(
      onTap: open,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('آية اليوم', style: theme.textTheme.titleSmall),
            Text(
              daily.ayah,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: kMushafFont,
                fontSize: 21,
                height: 1.9,
              ),
            ),
            Row(
              children: [
                Expanded(child: Text(where, style: muted)),
                TextButton.icon(
                  onPressed: () => _setChecked(kDailyAyahCheck, true),
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('قرأتها'),
                ),
                IconButton(
                  tooltip: 'مشاركة آية اليوم',
                  icon: const Icon(Icons.share_outlined),
                  onPressed: () => shareAyahImage(
                    context,
                    text: daily.ayah,
                    surahName: daily.surah,
                    ref: daily.ref,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// The dhikr in full until it is read, then one line saying so.
  Widget _dhikr(BuildContext context, _Daily daily, bool read) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: AppColors.of(context).muted,
    );
    void open() => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdhkarCategoryScreen(
          category: daily.category,
          initialItemId: daily.dhikr.id,
          markDailyDhikr: true,
        ),
      ),
    );

    if (read) {
      return ListTile(
        dense: true,
        leading: Icon(
          Icons.check_circle_rounded,
          color: AppColors.of(context).accent,
        ),
        title: const Text('قرأت ذكر اليوم'),
        subtitle: Text(
          daily.category.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: IconButton(
          tooltip: 'لم أقرأه',
          icon: const Icon(Icons.undo_rounded),
          onPressed: () => _setChecked(kDailyDhikrCheck, false),
        ),
        onTap: open,
      );
    }
    return InkWell(
      onTap: open,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('ذكر اليوم', style: theme.textTheme.titleSmall),
            DhikrText(
              daily.dhikr.text,
              maxLines: 3,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.8),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    daily.category.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _setChecked(kDailyDhikrCheck, true),
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('قرأته'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    // Resuming the app refreshes the store, which is when a new day is seen.
    return ListenableBuilder(
      listenable: scope.user,
      builder: (context, _) {
        final today = logicalDay(scope.user.prayerConfig, scope.clock());
        return FutureBuilder<_Daily>(
          key: ValueKey(dayNumber(today)),
          future: _today(scope),
          builder: (context, snapshot) {
            if (snapshot.hasError &&
                snapshot.connectionState == ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: ErrorState(message: 'تعذّر تحميل آية وذكر اليوم.'),
              );
            }

            final daily = snapshot.data;
            if (daily == null) return const SizedBox.shrink();
            return Card(
              clipBehavior: Clip.antiAlias,
              child: FutureBuilder<Set<String>>(
                future: scope.user.checkedItems(today),
                builder: (context, checked) {
                  if (checked.hasError &&
                      checked.connectionState == ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: ErrorState(
                        message: 'تعذّر تحميل حالة قراءة آية وذكر اليوم.',
                      ),
                    );
                  }

                  final items = checked.data;
                  if (items == null) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: LoadingState(),
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ayah(context, daily, items.contains(kDailyAyahCheck)),
                      const Divider(height: 1),
                      _dhikr(context, daily, items.contains(kDailyDhikrCheck)),
                    ],
                  );
                },
              ),
            );
          },
        );
      },
    );
  }
}
