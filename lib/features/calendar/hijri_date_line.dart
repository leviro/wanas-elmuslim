import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../core/hijri.dart';
import '../../data/app_settings.dart';
import '../../theme/app_theme.dart';
import 'hijri_calendar_screen.dart';

/// The Hijri date of [date] as one line, following the user's offset.
String formatHijriDate(BuildContext context, DateTime date) {
  final hijri = HijriDate.of(
    date,
    offset: AppScope.of(context).user.hijriOffset,
  );
  return '${arabicDigits(hijri.day)} ${hijri.monthName} '
      '${arabicDigits(hijri.year)} هـ';
}

/// Today's Hijri date with its occasion, opening the calendar.
class HijriTodayTile extends StatelessWidget {
  const HijriTodayTile({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: scope.user,
      builder: (context, _) {
        final now = scope.clock();
        final occasions = HijriDate.of(
          now,
          offset: scope.user.hijriOffset,
        ).occasions;
        return TactilePress(
          child: Card(
            child: ListTile(
              leading: IconBadge(
                icon: Icons.calendar_month_outlined,
                backgroundColor: scheme.secondaryContainer,
                foregroundColor: scheme.onSecondaryContainer,
                size: 40,
                iconSize: 20,
                radius: 12,
              ),
              title: Text(formatHijriDate(context, now)),
              subtitle: Text(
                occasions.isEmpty ? 'التقويم الهجري' : occasions.join('، '),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const HijriCalendarScreen(),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
