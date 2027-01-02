/// Al-Nawawi's Forty: the list with how far each is memorised, and the reviews
/// that are due.
library;

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../data/adhkar_repository.dart';
import '../../data/app_settings.dart';
import '../../data/prayer/prayer_calculator.dart';
import '../../theme/app_theme.dart';
import 'hadith_screen.dart';
import 'memorize.dart';
import 'memorize_screen.dart';
import '../../widgets/async_states.dart';

class NawawiScreen extends StatefulWidget {
  const NawawiScreen({super.key});

  @override
  State<NawawiScreen> createState() => _NawawiScreenState();
}

class _NawawiScreenState extends State<NawawiScreen> {
  Future<List<FortyHadith>>? _forty;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _forty ??= AppScope.of(context).adhkar.forty();
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('الأربعون النووية')),
      body: FutureBuilder<List<FortyHadith>>(
        future: _forty,
        builder: (context, snapshot) {
          if (snapshot.hasError &&
              snapshot.connectionState == ConnectionState.done) {
            return const ErrorState(
              message: 'تعذّر تحميل أحاديث الأربعين النووية.',
            );
          }

          final forty = snapshot.data;

          if (forty == null) {
            return const LoadingState();
          }

          if (forty.isEmpty) {
            return const EmptyState(message: 'لا توجد أحاديث متاحة.');
          }
          return ListenableBuilder(
            listenable: scope.user,
            builder: (context, _) {
              final progress = decodeProgress(
                scope.user.setting(kNawawiSettingKey),
              );
              final today = logicalDay(scope.user.prayerConfig, scope.clock());
              final memorised = progress.values
                  .where((p) => p.memorised)
                  .length;
              final due = [
                for (final h in forty)
                  if (progress[h.number]?.dueOn(today) ?? false) h,
              ];
              void open(Widget screen) => Navigator.of(
                context,
              ).push(MaterialPageRoute<void>(builder: (_) => screen));

              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                itemCount: forty.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'حفظت ${arabicDigits(memorised)} من '
                              '${arabicDigits(forty.length)}',
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            LinearProgressIndicator(
                              value: memorised / forty.length,
                              minHeight: 8,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            const SizedBox(height: 8),
                            if (due.isNotEmpty)
                              FilledButton.icon(
                                onPressed: () => open(
                                  MemorizeScreen(
                                    hadith: due.first,
                                    review: true,
                                  ),
                                ),
                                icon: const Icon(Icons.replay_rounded),
                                label: Text(
                                  'مراجعة اليوم: ${arabicDigits(due.length)}',
                                ),
                              )
                            else
                              Text(
                                memorised == 0
                                    ? 'ابدأ بالحديث الأول.'
                                    : 'لا مراجعة اليوم.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: extra.muted,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  }
                  final hadith = forty[index - 1];
                  final state =
                      progress[hadith.number] ?? const HadithProgress();
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: state.memorised
                          ? scheme.primary
                          : scheme.surfaceContainerHigh,
                      foregroundColor: state.memorised
                          ? scheme.onPrimary
                          : scheme.onSurface,
                      child: Text(arabicDigits(hadith.number)),
                    ),
                    title: Text(
                      hadith.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var star = 1; star <= 3; star++)
                          Icon(
                            state.level > star
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            size: 16,
                            color: extra.accent,
                          ),
                      ],
                    ),
                    onTap: () => open(HadithScreen(hadith: hadith)),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
