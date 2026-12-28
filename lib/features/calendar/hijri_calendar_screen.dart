import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../core/hijri.dart';
import '../../data/app_settings.dart';
import '../../data/prayer/prayer_calculator.dart';
import '../../data/prayer/prayer_kind.dart';
import '../../theme/app_theme.dart';
import '../prayer/prayer_format.dart';
import '../prayer/timetable_screen.dart';

const _kGregorianMonthNames = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

const _kWeekdayNames = [
  'السبت',
  'الأحد',
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
];

const _kMinYear = 1356;
const _kMaxYear = 1499;

String _gregorianLongDate(DateTime date) =>
    '${arabicDigits(date.day)} ${_kGregorianMonthNames[date.month - 1]} '
    '${arabicDigits(date.year)}';

String _occasionDates(
  ({HijriDate from, HijriDate to, String name}) occasion,
  int offset,
) {
  final (:from, :to, name: _) = occasion;
  final start = _gregorianLongDate(from.toGregorian(offset: offset));
  if (from == to) return '${_hijriLongDate(from)} • $start';
  final end = _gregorianLongDate(to.toGregorian(offset: offset));
  return '${arabicDigits(from.day)}–${_hijriLongDate(to)} • $start – $end';
}

String _hijriLongDate(HijriDate date) =>
    '${arabicDigits(date.day)} ${date.monthName} ${arabicDigits(date.year)}';

({int year, int month}) _shiftedMonth(int year, int month, int delta) {
  final total = year * 12 + (month - 1) + delta;
  final minTotal = _kMinYear * 12;
  final maxTotal = _kMaxYear * 12 + 11;
  final clamped = total.clamp(minTotal, maxTotal);
  return (year: clamped ~/ 12, month: clamped % 12 + 1);
}

String _offsetLabel(int offset) {
  if (offset == 0) return arabicDigits(0);
  if (offset > 0) return '+${arabicDigits(offset)}';
  return arabicDigits(offset);
}

class HijriCalendarScreen extends StatelessWidget {
  const HijriCalendarScreen({super.key});

  @override
  Widget build(BuildContext context) => const _CalendarBody();
}

class _CalendarBody extends StatefulWidget {
  const _CalendarBody();

  @override
  State<_CalendarBody> createState() => _CalendarBodyState();
}

class _CalendarBodyState extends State<_CalendarBody> {
  int _monthDelta = 0;

  /// The day whose prayer times show under the month, today until one is
  /// tapped.
  DateTime? _picked;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final extra = AppColors.of(context);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 240);

    return Scaffold(
      appBar: AppBar(title: const Text('التقويم الهجري')),
      body: ListenableBuilder(
        listenable: scope.user,
        builder: (context, _) {
          final offset = scope.user.hijriOffset;
          final today = HijriDate.of(scope.clock(), offset: offset);
          final displayed = _shiftedMonth(today.year, today.month, _monthDelta);
          final year = displayed.year;
          final month = displayed.month;
          final length = HijriDate.monthLength(year, month);
          final firstGregorian = HijriDate(
            year,
            month,
            1,
          ).toGregorian(offset: offset);
          final lastGregorian = HijriDate(
            year,
            month,
            length,
          ).toGregorian(offset: offset);
          final isCurrentMonth = year == today.year && month == today.month;
          final canPrevious = !(year == _kMinYear && month == 1);
          final canNext = !(year == _kMaxYear && month == 12);

          // Consecutive days of one occasion are listed once, as a range.
          final occasions = <({HijriDate from, HijriDate to, String name})>[];
          for (var day = 1; day <= length; day++) {
            final date = HijriDate(year, month, day);
            for (final name in date.occasions) {
              final i = occasions.indexWhere(
                (o) => o.name == name && o.to.day == day - 1,
              );
              if (i < 0) {
                occasions.add((from: date, to: date, name: name));
              } else {
                occasions[i] = (from: occasions[i].from, to: date, name: name);
              }
            }
          }

          final leadingBlanks =
              (firstGregorian.weekday - DateTime.saturday) % 7;
          final rowCount = (leadingBlanks + length + 6) ~/ 7;

          final now = scope.clock();
          final picked = _picked;
          // The tapped day while its month is shown, else today or the first.
          final shown =
              picked != null &&
                  !picked.isBefore(firstGregorian) &&
                  !picked.isAfter(lastGregorian)
              ? picked
              : isCurrentMonth
              ? DateTime(now.year, now.month, now.day)
              : firstGregorian;

          Widget dayCell(int? day) {
            if (day == null) return const SizedBox.shrink();
            final date = HijriDate(year, month, day);
            final gregorian = date.toGregorian(offset: offset);
            return Padding(
              padding: const EdgeInsets.all(2),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _picked = gregorian),
                child: _DayCell(
                  date: date,
                  gregorian: gregorian,
                  occasions: date.occasions,
                  isToday: date == today,
                  picked: gregorian == shown,
                  duration: duration,
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              RevealIn(
                order: 0,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 14, 12, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 48,
                              height: 48,
                              child: IconButton(
                                tooltip: 'الشهر السابق',
                                icon: const Icon(Icons.chevron_left_rounded),
                                onPressed: canPrevious
                                    ? () => setState(() => _monthDelta--)
                                    : null,
                              ),
                            ),
                            Expanded(
                              child: Column(
                                children: [
                                  Text(
                                    '${kHijriMonthNames[month - 1]} '
                                    '${arabicDigits(year)}',
                                    textAlign: TextAlign.center,
                                    style: text.titleLarge,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${_gregorianLongDate(firstGregorian)} – '
                                    '${_gregorianLongDate(lastGregorian)}',
                                    textAlign: TextAlign.center,
                                    style: text.bodyMedium?.copyWith(
                                      color: extra.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: 48,
                              height: 48,
                              child: IconButton(
                                tooltip: 'الشهر التالي',
                                icon: const Icon(Icons.chevron_right_rounded),
                                onPressed: canNext
                                    ? () => setState(() => _monthDelta++)
                                    : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.center,
                          child: OutlinedButton(
                            onPressed: isCurrentMonth
                                ? null
                                : () => setState(() => _monthDelta = 0),
                            child: const Text('اليوم'),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            for (final name in _kWeekdayNames)
                              Expanded(
                                child: Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      name,
                                      maxLines: 1,
                                      style: text.labelMedium?.copyWith(
                                        color: extra.muted,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        for (var row = 0; row < rowCount; row++)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (var col = 0; col < 7; col++)
                                Expanded(
                                  child: dayCell(() {
                                    final index = row * 7 + col - leadingBlanks;
                                    return index >= 0 && index < length
                                        ? index + 1
                                        : null;
                                  }()),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const SectionHeader(
                title: 'مناسبات الشهر',
                icon: Icons.event_outlined,
              ),
              const SizedBox(height: 12),
              if (occasions.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Text(
                      'لا توجد مناسبات في هذا الشهر.',
                      style: text.bodyMedium?.copyWith(color: extra.muted),
                    ),
                  ),
                )
              else
                Card(
                  child: Column(
                    children: [
                      for (var i = 0; i < occasions.length; i++) ...[
                        if (i > 0)
                          Divider(height: 1, color: scheme.outlineVariant),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              IconBadge(
                                icon: Icons.event_outlined,
                                backgroundColor: scheme.secondaryContainer,
                                foregroundColor: scheme.onSecondaryContainer,
                                size: 40,
                                iconSize: 20,
                                radius: 12,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      occasions[i].name,
                                      style: text.titleSmall,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _occasionDates(occasions[i], offset),
                                      style: text.bodyMedium?.copyWith(
                                        color: extra.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 24),
              _DayTimes(date: shown),
              const SizedBox(height: 16),
              const SectionHeader(
                title: 'تعديل التاريخ الهجري',
                icon: Icons.tune_rounded,
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          SizedBox(
                            width: 48,
                            height: 48,
                            child: IconButton(
                              tooltip: 'نقصان يوم',
                              icon: const Icon(Icons.remove),
                              onPressed: offset > -2
                                  ? () => scope.user.setHijriOffset(offset - 1)
                                  : null,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              _offsetLabel(offset),
                              textAlign: TextAlign.center,
                              style: text.titleLarge,
                            ),
                          ),
                          SizedBox(
                            width: 48,
                            height: 48,
                            child: IconButton(
                              tooltip: 'زيادة يوم',
                              icon: const Icon(Icons.add),
                              onPressed: offset < 2
                                  ? () => scope.user.setHijriOffset(offset + 1)
                                  : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'يعتمد هذا التقويم على تقويم أم القرى، وقد يختلف عن '
                        'رؤية الهلال المحلية في بلدك بيوم أو يومين.',
                        style: text.bodyMedium?.copyWith(color: extra.muted),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The prayer times of the picked day, and the way to every day's.
class _DayTimes extends StatelessWidget {
  const _DayTimes({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.labelSmall?.copyWith(
      color: AppColors.of(context).muted,
    );
    final times = prayerDayFor(
      AppScope.of(context).user.prayerConfig,
      date,
    ).times;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Text(
              'مواقيت ${formatArabicDate(date)}',
              style: theme.textTheme.titleSmall,
            ),
            Row(
              children: [
                for (final kind in PrayerKind.values)
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        children: [
                          Text(kind.arabicName, style: muted),
                          Text(
                            formatCompactPrayerTime(times[kind]!),
                            style: theme.textTheme.titleSmall,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const TimetableScreen(),
                  ),
                ),
                icon: const Icon(Icons.table_rows_outlined),
                label: const Text('مواقيت كل الأيام'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.gregorian,
    required this.occasions,
    required this.isToday,
    required this.picked,
    required this.duration,
  });

  final HijriDate date;
  final DateTime gregorian;
  final List<String> occasions;
  final bool isToday;
  final bool picked;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final extra = AppColors.of(context);
    final hasOccasion = occasions.isNotEmpty;
    final semantics = StringBuffer(_hijriLongDate(date));
    semantics.write('، ${_gregorianLongDate(gregorian)}');
    if (isToday) semantics.write('، اليوم');
    if (hasOccasion) semantics.write('، ${occasions.join('، ')}');

    return Semantics(
      label: semantics.toString(),
      child: AnimatedContainer(
        key: ValueKey('hijri-day-${date.day}'),
        duration: duration,
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
        decoration: BoxDecoration(
          color: isToday ? scheme.primary : null,
          border: Border.all(
            color: isToday || picked ? scheme.primary : scheme.outlineVariant,
            width: picked && !isToday ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                arabicDigits(date.day),
                maxLines: 1,
                style: text.titleMedium?.copyWith(
                  color: isToday ? scheme.onPrimary : scheme.onSurface,
                  fontWeight: isToday ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                arabicDigits(gregorian.day),
                maxLines: 1,
                style: text.bodySmall?.copyWith(
                  color: isToday
                      ? scheme.onPrimary.withValues(alpha: 0.85)
                      : extra.muted,
                ),
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 6,
              child: hasOccasion
                  ? Container(
                      key: ValueKey('occasion-dot-${date.day}'),
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: isToday ? scheme.onPrimary : extra.accent,
                        shape: BoxShape.circle,
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
