/// The times of the coming days as a table: one row a day, a column a prayer.
library;

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../core/hijri.dart';
import '../../data/app_settings.dart';
import '../../data/prayer/prayer_calculator.dart';
import '../../data/prayer/prayer_kind.dart';
import '../../theme/app_theme.dart';
import '../calendar/hijri_calendar_screen.dart';
import 'prayer_format.dart';

/// As far ahead as the table scrolls.
const int _days = 365;

/// The width of the date column against one prayer column.
const int _dateFlex = 3;
const int _timeFlex = 2;

class TimetableScreen extends StatelessWidget {
  const TimetableScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);
    final now = scope.clock();

    Widget cell(Widget child, {int flex = _timeFlex}) => Expanded(
      flex: flex,
      child: Center(
        child: FittedBox(fit: BoxFit.scaleDown, child: child),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('مواقيت الأيام'),
        actions: [
          IconButton(
            tooltip: 'التقويم الهجري',
            icon: const Icon(Icons.calendar_month_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const HijriCalendarScreen(),
              ),
            ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: scope.user,
        builder: (context, _) {
          final config = scope.user.prayerConfig;
          final offset = scope.user.hijriOffset;
          return Column(
            children: [
              ColoredBox(
                color: scheme.surfaceContainerHigh,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      cell(
                        Text('اليوم', style: theme.textTheme.labelMedium),
                        flex: _dateFlex,
                      ),
                      for (final kind in PrayerKind.values)
                        cell(
                          Text(
                            kind.arabicName,
                            style: theme.textTheme.labelMedium,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: _days,
                  itemBuilder: (context, index) {
                    final date = DateTime(now.year, now.month, now.day + index);
                    final day = prayerDayFor(config, date);
                    final hijri = HijriDate.of(date, offset: offset);
                    final friday = date.weekday == DateTime.friday;
                    final label = formatArabicDate(date);
                    final row = Semantics(
                      label:
                          '$label، ${[for (final kind in PrayerKind.values) '${kind.arabicName} ${formatPrayerTime(day.times[kind]!)}'].join('، ')}',
                      excludeSemantics: true,
                      child: ColoredBox(
                        color: index == 0
                            ? scheme.primaryContainer
                            : friday
                            ? scheme.secondaryContainer
                            : Colors.transparent,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 7,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                flex: _dateFlex,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${label.split('،').first} ${arabicDigits(date.day)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelLarge,
                                    ),
                                    Text(
                                      '${arabicDigits(hijri.day)} ${hijri.monthName}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(color: extra.muted),
                                    ),
                                  ],
                                ),
                              ),
                              for (final kind in PrayerKind.values)
                                cell(
                                  Text(
                                    formatCompactPrayerTime(day.times[kind]!),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                    if (index > 0 && date.day != 1) return row;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                          child: Text(
                            label.split(' ').skip(2).join(' '),
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: extra.accent,
                            ),
                          ),
                        ),
                        row,
                      ],
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
