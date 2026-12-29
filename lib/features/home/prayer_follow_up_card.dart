import 'package:material_ui/material_ui.dart';
import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../data/prayer/prayer_kind.dart';
import '../../theme/app_theme.dart';
import '../companion/follow_up_screen.dart';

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
    final day = scope.clock();
    final theme = Theme.of(context);
    final accent = AppColors.of(context).accent;
    return ListenableBuilder(
      listenable: scope.user,
      builder: (context, _) => FutureBuilder<Set<String>>(
        future: scope.user.checkedItems(day),
        builder: (context, snapshot) {
          final answers = snapshot.data;
          final completed = answers == null
              ? null
              : prayers
                    .where((p) => answers.contains('prayer:${p.name}'))
                    .length;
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
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: accent,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text('هل صليت اليوم؟'),
                  const SizedBox(height: 12),
                  if (snapshot.hasError)
                    const Text('تعذر تحميل سجل الصلاة')
                  else if (answers == null)
                    const LinearProgressIndicator()
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        for (var i = 0; i < prayers.length; i++)
                          InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => Navigator.of(context).push<void>(
                              MaterialPageRoute(
                                builder: (_) => FollowUpScreen(
                                  prayer: prayers[i],
                                  day: day,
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
                                    prayers[i].arabicName,
                                    style: theme.textTheme.labelMedium,
                                  ),
                                  const SizedBox(height: 6),
                                  Icon(
                                    answers.contains(
                                          'prayer:${prayers[i].name}',
                                        )
                                        ? Icons.check_circle_outline
                                        : Icons.radio_button_unchecked,
                                    color:
                                        answers.contains(
                                          'prayer:${prayers[i].name}',
                                        )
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
        },
      ),
    );
  }
}
