import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../data/user_store.dart';
import '../../theme/app_theme.dart';
import '../wird/wird_detail_screen.dart';
import '../wird/wird_format.dart';

class JourneyScreen extends StatelessWidget {
  const JourneyScreen({super.key});

  Future<({List<JourneyDay> days, List<Wird> wirds})> _load(
    AppScope scope,
  ) async {
    final now = scope.clock();
    final days = await scope.user.journey(
      now.subtract(const Duration(days: 13)),
    );
    final wirds = await scope.user.wirds(now);
    return (days: days, wirds: wirds);
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('طريقي')),
      body: ListenableBuilder(
        listenable: scope.user,
        builder: (context, _) =>
            FutureBuilder<({List<JourneyDay> days, List<Wird> wirds})>(
              future: _load(scope),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(child: Text('تعذّر تحميل الطريق.'));
                }
                final data = snapshot.data;
                if (data == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                final now = scope.clock();
                final byDay = {for (final d in data.days) d.day: d};
                final dates = [
                  for (var offset = 13; offset >= 0; offset--)
                    DateTime(now.year, now.month, now.day - offset),
                ];
                final totalPages = data.days.fold(0, (sum, d) => sum + d.pages);
                final totalAdhkar = data.days.fold(
                  0,
                  (sum, d) => sum + d.adhkar,
                );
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
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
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
                          stat(
                            'صفحات قُرئت',
                            totalPages,
                            Icons.menu_book_outlined,
                          ),
                          const SizedBox(width: 10),
                          stat(
                            'أذكار',
                            totalAdhkar,
                            Icons.auto_awesome_outlined,
                          ),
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
                                      builder: (_) =>
                                          WirdDetailScreen(id: wird.id),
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
                                                    color: scheme
                                                        .surfaceContainerHigh,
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
                                                  style: theme
                                                      .textTheme
                                                      .bodyMedium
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
                                                    semanticLabel:
                                                        'تم بلوغ الهدف',
                                                  ),
                                              ],
                                            ),
                                            if (wird.target != null &&
                                                wird.target! > 0) ...[
                                              const SizedBox(height: 10),
                                              ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(
                                                      AppRadii.pill,
                                                    ),
                                                child: LinearProgressIndicator(
                                                  value:
                                                      (wird.done / wird.target!)
                                                          .clamp(0.0, 1.0),
                                                  minHeight: 5,
                                                  backgroundColor: scheme
                                                      .surfaceContainerHigh,
                                                  color:
                                                      wird.done >= wird.target!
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
