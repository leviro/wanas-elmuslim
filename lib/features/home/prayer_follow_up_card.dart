import 'package:material_ui/material_ui.dart';
import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../data/companion.dart';
import '../../data/prayer/prayer_kind.dart';
import '../../theme/app_theme.dart';
import '../companion/follow_up_screen.dart';
import '../../widgets/async_states.dart';

class PrayerFollowUpCard extends StatelessWidget {
  const PrayerFollowUpCard({super.key});
  static const prayers = [
    PrayerKind.fajr,
    PrayerKind.dhuhr,
    PrayerKind.asr,
    PrayerKind.maghrib,
    PrayerKind.isha,
  ];
  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return ListenableBuilder(
      listenable: scope.user,
      builder: (context, _) {
        // Read here, so resuming after midnight moves on to the new day.
        final day = scope.clock();
        if (scope.user.excused(day)) return const _Excused();
        return FutureBuilder<Set<String>>(
          // Yesterday's answers must not show while today's load.
          key: ValueKey(formatLocalDay(day)),
          future: scope.user.checkedItems(day),
          builder: (context, snapshot) => _card(context, snapshot),
        );
      },
    );
  }

  Widget _card(BuildContext context, AsyncSnapshot<Set<String>> snapshot) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final accent = AppColors.of(context).accent;
    final answers = snapshot.data;
    final completed = answers == null
        ? null
        : prayers.where((p) => answers.contains('prayer:${p.name}')).length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'متابعة الصلاة',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                if (completed != null)
                  Text(
                    '${arabicDigits(completed)} / ٥',
                    style: theme.textTheme.labelLarge?.copyWith(color: accent),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            const Text('هل صليت اليوم؟'),
            const SizedBox(height: 12),

            if (snapshot.hasError &&
                snapshot.connectionState == ConnectionState.done)
              const ErrorState(message: 'تعذّر تحميل سجل الصلاة.')
            else if (answers == null)
              const LinearProgressIndicator()
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  for (final prayer in prayers)
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => FollowUpScreen(
                            prayer: prayer,
                            day: scope.clock(),
                          ),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 5,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              prayer.arabicName,
                              style: theme.textTheme.labelMedium,
                            ),
                            const SizedBox(height: 6),
                            Icon(
                              answers.contains('prayer:${prayer.name}')
                                  ? Icons.check_circle_outline
                                  : Icons.radio_button_unchecked,
                              color: answers.contains('prayer:${prayer.name}')
                                  ? accent
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// On excused days no prayer is asked about.
class _Excused extends StatelessWidget {
  const _Excused();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('متابعة الصلاة', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            const Text('العذر مفعّل: لا أسئلة عن الصلاة'),
          ],
        ),
      ),
    );
  }
}
