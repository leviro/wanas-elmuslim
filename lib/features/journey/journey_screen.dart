import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../data/app_settings.dart';
import '../../data/prayer/prayer_calculator.dart';
import '../../data/user_store.dart';
import '../../theme/app_theme.dart';
import '../wird/wird_detail_screen.dart';
import '../wird/wird_format.dart';
import 'achievements.dart';
import '../../widgets/async_states.dart';

typedef _Journey = ({
  List<JourneyDay> days,
  List<Wird> wirds,
  List<WonWeek> won,
  List<Achievement> achievements,
});

class JourneyScreen extends StatelessWidget {
  const JourneyScreen({super.key});

  Future<_Journey> _load(AppScope scope) async {
    final today = logicalDay(scope.user.prayerConfig, scope.clock());
    final days = await scope.user.journey(
      DateTime(today.year, today.month, today.day - 13),
    );
    final wirds = await scope.user.wirds(today);
    final won = await wonWeeks(scope.user, today);
    return (
      days: days,
      wirds: wirds,
      won: won,
      achievements: await achievements(scope.user, today, weeksWon: won.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('إنجازاتي')),
      body: ListenableBuilder(
        listenable: scope.user,
        builder: (context, _) => FutureBuilder<_Journey>(
          future: _load(scope),
          builder: (context, snapshot) {
            if (snapshot.hasError &&
                snapshot.connectionState == ConnectionState.done) {
              return const ErrorState(message: 'تعذّر تحميل الطريق.');
            }

            final data = snapshot.data;

            if (data == null) {
              return const LoadingState();
            }
            final today = logicalDay(scope.user.prayerConfig, scope.clock());
            final byDay = {for (final d in data.days) d.day: d};
            final dates = [
              for (var offset = 13; offset >= 0; offset--)
                DateTime(today.year, today.month, today.day - offset),
            ];
            final totalPages = data.days.fold(0, (sum, d) => sum + d.pages);
            final totalAdhkar = data.days.fold(0, (sum, d) => sum + d.adhkar);
            final totalWird = data.days.fold(0, (sum, d) => sum + d.wird);

            Widget stat(String label, int value, IconData icon) => Expanded(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 14,
                  ),
                  child: Column(
                    children: [
                      Icon(icon, size: 18, color: extra.accent),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          arabicDigits(value),
                          maxLines: 1,
                          style: theme.textTheme.displaySmall?.copyWith(
                            color: scheme.primary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          maxLines: 1,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: extra.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );

            // A day is tinted when anything was done in it. Quiet days
            // stay plain: nothing here counts what was missed.
            Widget dayCell(DateTime date) {
              final day = byDay[formatLocalDay(date)];
              final summary = day == null
                  ? 'يوم هادئ'
                  : 'صفحات ${arabicDigits(day.pages)}، '
                        'أذكار ${arabicDigits(day.adhkar)}، '
                        'ورد ${arabicDigits(day.wird)}';
              return Tooltip(
                message:
                    '${arabicDigits(date.day)}/'
                    '${arabicDigits(date.month)}: $summary',
                triggerMode: TooltipTriggerMode.tap,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: day == null ? null : scheme.primaryContainer,
                    border: Border.all(
                      color: day == null
                          ? scheme.outlineVariant
                          : scheme.primary.withValues(alpha: 0.35),
                    ),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        arabicDigits(date.day),
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: day == null
                              ? extra.muted
                              : scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                _Badges(achievements: data.achievements),
                if (data.won.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _WonWeeks(weeks: data.won),
                ],
                const SizedBox(height: 24),
                SectionHeader(
                  title: 'آخر ${arabicDigits(14)} يوماً',
                  icon: Icons.insights_rounded,
                ),
                const SizedBox(height: 12),
                RevealIn(
                  order: 0,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      stat('صفحات قُرئت', totalPages, Icons.menu_book_outlined),
                      const SizedBox(width: 10),
                      stat('أذكار', totalAdhkar, Icons.auto_awesome_outlined),
                      const SizedBox(width: 10),
                      stat('ورد', totalWird, Icons.track_changes_outlined),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                RevealIn(
                  order: 1,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: GridView.count(
                        crossAxisCount: 7,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: 6,
                        mainAxisSpacing: 6,
                        children: [for (final date in dates) dayCell(date)],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const SectionHeader(
                  title: 'الورد',
                  icon: Icons.track_changes_rounded,
                ),
                const SizedBox(height: 12),
                if (data.wirds.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Text(
                        'لا عناصر ورد.',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: extra.muted,
                        ),
                      ),
                    ),
                  )
                else
                  for (final wird in data.wirds)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: TactilePress(
                        child: Card(
                          child: InkWell(
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => WirdDetailScreen(id: wird.id),
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          wird.label,
                                          style: theme.textTheme.titleSmall,
                                        ),
                                        const SizedBox(height: 4),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 4,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color:
                                                    scheme.surfaceContainerHigh,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                      AppRadii.pill,
                                                    ),
                                              ),
                                              child: Text(
                                                wird.period.currentName,
                                                style: theme
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(
                                                      color: extra.muted,
                                                    ),
                                              ),
                                            ),
                                            Text(
                                              formatWirdProgress(wird),
                                              style: theme.textTheme.bodyMedium
                                                  ?.copyWith(
                                                    color: extra.muted,
                                                    fontFeatures: const [
                                                      FontFeature.tabularFigures(),
                                                    ],
                                                  ),
                                            ),
                                            if (wird.target != null &&
                                                wird.target! > 0 &&
                                                wird.done >= wird.target!)
                                              Icon(
                                                Icons.check_outlined,
                                                size: 16,
                                                color: extra.accent,
                                                semanticLabel: 'تم بلوغ الهدف',
                                              ),
                                          ],
                                        ),
                                        if (wird.target != null &&
                                            wird.target! > 0) ...[
                                          const SizedBox(height: 10),
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              AppRadii.pill,
                                            ),
                                            child: LinearProgressIndicator(
                                              value: (wird.done / wird.target!)
                                                  .clamp(0.0, 1.0),
                                              minHeight: 5,
                                              backgroundColor:
                                                  scheme.surfaceContainerHigh,
                                              color: wird.done >= wird.target!
                                                  ? extra.accent
                                                  : scheme.primary,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: extra.muted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Compact achievement tiles: icon, title, level and a thin progress line.
/// Tapping one opens its levels and what remains for each.
class _Badges extends StatelessWidget {
  const _Badges({required this.achievements});

  final List<Achievement> achievements;

  int _columns(BuildContext context, double width) {
    final double scaled = MediaQuery.textScalerOf(context).scale(14);
    if (scaled > 21) return 1;
    if (scaled > 15.5 || width < 300) return 2;
    return 3;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(
          title: 'الإنجازات',
          icon: Icons.emoji_events_outlined,
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            const double spacing = 8;
            final int columns = _columns(context, constraints.maxWidth);
            // A row is as tall as its tallest tile, so the grid lines up.
            return Column(
              spacing: spacing,
              children: [
                for (var i = 0; i < achievements.length; i += columns)
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: spacing,
                      children: [
                        for (var j = i; j < i + columns; j++)
                          Expanded(
                            child: j < achievements.length
                                ? _AchievementTile(achievement: achievements[j])
                                : const SizedBox.shrink(),
                          ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _AchievementTile extends StatelessWidget {
  const _AchievementTile({required this.achievement});

  final Achievement achievement;

  void _open(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _AchievementLevelsSheet(achievement: achievement),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppColors extra = AppColors.of(context);
    final Achievement a = achievement;
    final String level = 'المستوى ${arabicDigits(a.level)}';
    final int? next = a.next;
    final String summary = next == null
        ? '$level · أعلى مستوى'
        : '$level · بقي ${arabicDigits(next - a.value)} ${a.unit}';

    return Semantics(
      button: true,
      label: '${a.title}، $summary',
      excludeSemantics: true,
      child: TactilePress(
        child: Card(
          key: ValueKey('achievement-${a.title}'),
          margin: EdgeInsets.zero,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadii.card),
            onTap: () => _open(context),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(a.icon, size: 20, color: extra.accent),
                  const SizedBox(height: 4),
                  Text(
                    a.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    level,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    child: LinearProgressIndicator(
                      value: a.levelProgress,
                      minHeight: 3,
                      backgroundColor: scheme.surfaceContainerHigh,
                      color: extra.accent,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AchievementLevelsSheet extends StatelessWidget {
  const _AchievementLevelsSheet({required this.achievement});

  final Achievement achievement;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppColors extra = AppColors.of(context);
    final Achievement a = achievement;
    final String unit = a.unit.isEmpty ? '' : ' ${a.unit}';
    final int? next = a.next;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(a.icon, size: 26, color: extra.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a.title, style: theme.textTheme.titleMedium),
                          const SizedBox(height: 2),
                          Text(
                            'المستوى ${arabicDigits(a.level)}',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '${arabicDigits(a.value)}$unit',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  child: LinearProgressIndicator(
                    value: a.levelProgress,
                    minHeight: 5,
                    backgroundColor: scheme.surfaceContainerHigh,
                    color: extra.accent,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  next == null
                      ? 'بلغت أعلى مستوى، أحسنت.'
                      : 'بقي ${arabicDigits(next - a.value)}$unit للوصول إلى المستوى ${arabicDigits(a.level + 1)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: extra.muted,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: scheme.outlineVariant),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 4),
              itemCount: a.levels.length,
              separatorBuilder: (_, _) =>
                  Divider(height: 1, color: scheme.outlineVariant),
              itemBuilder: (BuildContext context, int index) {
                final int target = a.levels[index];
                final bool reached = a.value >= target;
                final int remaining = target - a.value;
                return ListTile(
                  dense: true,
                  minTileHeight: 44,
                  leading: Icon(
                    reached
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 20,
                    color: reached ? extra.accent : extra.muted,
                  ),
                  title: Text(
                    'المستوى ${arabicDigits(index + 2)} · ${arabicDigits(target)}$unit',
                  ),
                  subtitle: Text(
                    reached
                        ? 'وصلت إليه'
                        : 'بقي ${arabicDigits(remaining)}$unit',
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _WonWeeks extends StatelessWidget {
  const _WonWeeks({required this.weeks});

  final List<WonWeek> weeks;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = AppColors.of(context).accent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        const SectionHeader(
          title: 'تحديات أتممتها',
          icon: Icons.emoji_events_outlined,
        ),
        Card(
          child: Column(
            children: [
              for (final week in weeks.take(8))
                ListTile(
                  dense: true,
                  leading: Icon(Icons.check_circle_rounded, color: accent),
                  title: Text(week.challenge.title),
                  trailing: Text(
                    '${arabicDigits(week.done)} من ${arabicDigits(week.challenge.target)}',
                    style: theme.textTheme.labelMedium,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
