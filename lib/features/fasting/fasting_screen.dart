/// Fasting days: today and its times, the last week to record, the days
/// ahead, and reminders for the evening before.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../core/hijri.dart';
import '../../data/app_settings.dart';
import '../../data/fasting.dart';
import '../../data/prayer/prayer_calculator.dart';
import '../../data/prayer/prayer_kind.dart';
import '../../data/reminders/reminder_settings.dart';
import '../../theme/app_theme.dart';
import '../calendar/hijri_date_line.dart';
import '../prayer/prayer_format.dart';
import '../../widgets/async_states.dart';

/// Days looked ahead, a whole Hijri year so every kind has a next one, and
/// days back that can be recorded.
const int _ahead = 385;
const int _week = 7;

/// Fasts that come once a year, set apart from the weekly and monthly ones.
const Set<FastKind> _yearly = {
  FastKind.ramadan,
  FastKind.arafah,
  FastKind.ashura,
  FastKind.tasua,
  FastKind.dhulHijjah,
};

String _labelOf(List<FastKind> kinds) =>
    kinds.map((k) => k.arabicName).join('، ');

String _inDays(int days) => switch (days) {
  1 => 'غدًا',
  2 => 'بعد يومين',
  <= 10 => 'بعد ${arabicDigits(days)} أيام',
  _ => 'بعد ${arabicDigits(days)} يومًا',
};

class FastingScreen extends StatefulWidget {
  const FastingScreen({super.key});

  @override
  State<FastingScreen> createState() => _FastingScreenState();
}

class _FastingScreenState extends State<FastingScreen> {
  Timer? _minute;

  @override
  void initState() {
    super.initState();
    // The time left to iftar moves on.
    _minute = Timer.periodic(
      const Duration(minutes: 1),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _minute?.cancel();
    super.dispose();
  }

  Future<void> _remind(AppScope scope, FastKind kind, bool on) async {
    final settings = scope.user.reminders;
    final fasting = {...settings.fasting};
    on ? fasting.add(kind) : fasting.remove(kind);
    await scope.user.setReminders(settings.copyWith(fasting: fasting));
    if (on) await scope.notifications?.requestPermissions();
    await scope.notifications?.reschedule();
  }

  /// What the clock means for a fast today, or null when nothing.
  String? _timeLine(AppScope scope, DateTime now, bool fasting, bool due) {
    final times = prayerDayFor(scope.user.prayerConfig, now).times;
    final fajr = times[PrayerKind.fajr]!.toLocal();
    final maghrib = times[PrayerKind.maghrib]!.toLocal();
    if (fasting) {
      if (!now.isBefore(maghrib)) return 'تقبّل الله صيامك';
      final left = maghrib.difference(now);
      final hours = left.inHours == 0 ? '' : '${arabicDigits(left.inHours)} س ';
      return 'الإفطار ${formatPrayerTime(maghrib)}، بعد '
          '$hours${arabicDigits(left.inMinutes % 60)} د';
    }
    if (due && now.isBefore(fajr)) {
      return 'الإمساك عند الفجر ${formatPrayerTime(fajr)}';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: extra.muted);
    final now = scope.clock();
    final today = DateTime(now.year, now.month, now.day);

    return Scaffold(
      appBar: AppBar(title: const Text('الصيام')),
      body: ListenableBuilder(
        listenable: scope.user,
        builder: (context, _) => FutureBuilder<Map<String, Set<String>>>(
          future: scope.user.checkHistory(
            DateTime(today.year - 1, today.month, today.day - 30),
          ),
          builder: (context, snapshot) {
            if (snapshot.hasError &&
                snapshot.connectionState == ConnectionState.done) {
              return const ErrorState(message: 'تعذّر تحميل سجل الصيام.');
            }

            final history = snapshot.data;

            if (history == null) {
              return const LoadingState();
            }
            final offset = scope.user.hijriOffset;
            final hijri = HijriDate.of(today, offset: offset);
            final kinds = fastsOn(today, offset: offset);
            bool fasted(DateTime day) =>
                history[formatLocalDay(day)]?.contains(kFastCheckId) ?? false;
            Future<void> record(DateTime day, bool on) =>
                scope.user.setChecked(kFastCheckId, day, on);

            // The next day of each kind, soonest first.
            final upcoming = <FastKind, ({int days, DateTime date})>{};
            for (var i = 1; i <= _ahead; i++) {
              final date = DateTime(today.year, today.month, today.day + i);
              for (final kind in fastsOn(date, offset: offset)) {
                upcoming.putIfAbsent(kind, () => (days: i, date: date));
              }
            }
            final line = _timeLine(scope, now, fasted(today), kinds.isNotEmpty);

            Widget card(List<Widget> children) => Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            );

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                card([
                  Text(
                    fastingForbidden(hijri)
                        ? 'اليوم لا يُصام'
                        : kinds.isEmpty
                        ? 'لا صيام مخصوص اليوم'
                        : 'اليوم: ${_labelOf(kinds)}',
                    style: theme.textTheme.titleMedium,
                  ),
                  Text(formatHijriDate(context, today), style: muted),
                  if (line != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      line,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: extra.accent,
                      ),
                    ),
                  ],
                  if (!fastingForbidden(hijri)) ...[
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: () => record(today, !fasted(today)),
                      icon: Icon(
                        fasted(today)
                            ? Icons.check_circle_rounded
                            : Icons.circle_outlined,
                      ),
                      label: Text(
                        fasted(today) ? 'سُجّل صيام اليوم' : 'أنا صائم',
                      ),
                    ),
                  ],
                ]),
                const SizedBox(height: 10),
                card([
                  Text('آخر أسبوع', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      // Oldest first, so today ends the row.
                      for (var i = _week - 1; i >= 0; i--)
                        Expanded(
                          child: _DayToggle(
                            date: DateTime(
                              today.year,
                              today.month,
                              today.day - i,
                            ),
                            offset: offset,
                            fasted: fasted(
                              DateTime(today.year, today.month, today.day - i),
                            ),
                            onChanged: record,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'صمت هذا العام الهجري '
                    '${arabicDigits(fastedThisYear(history, today, offset: offset))}'
                    ' يومًا',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                ]),
                const SizedBox(height: 10),
                card([
                  Text('القادم', style: theme.textTheme.titleSmall),
                  for (final MapEntry(key: kind, value: day)
                      in upcoming.entries)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Row(
                        spacing: 8,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  kind.arabicName,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: _yearly.contains(kind)
                                        ? extra.accent
                                        : scheme.onSurface,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${formatArabicDate(day.date)} · '
                                  '${formatHijriDate(context, day.date)}',
                                  style: muted,
                                ),
                              ],
                            ),
                          ),
                          Text(_inDays(day.days), style: muted),
                        ],
                      ),
                    ),
                ]),
                const SizedBox(height: 10),
                card([
                  Text(
                    'التذكير في الليلة السابقة',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final kind in kRemindableFasts)
                        FilterChip(
                          label: Text(kind.arabicName),
                          selected: scope.user.reminders.fasting.contains(kind),
                          onSelected: (on) => _remind(scope, kind, on),
                        ),
                    ],
                  ),
                ]),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// One of the last days: its number in the Hijri month, filled when fasted.
class _DayToggle extends StatelessWidget {
  const _DayToggle({
    required this.date,
    required this.offset,
    required this.fasted,
    required this.onChanged,
  });

  final DateTime date;
  final int offset;
  final bool fasted;
  final Future<void> Function(DateTime, bool) onChanged;

  static const List<String> _names = [
    'إثنين',
    'ثلاثاء',
    'أربعاء',
    'خميس',
    'جمعة',
    'سبت',
    'أحد',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);
    final hijri = HijriDate.of(date, offset: offset);
    final forbidden = fastingForbidden(hijri);
    final due = fastsOn(date, offset: offset).isNotEmpty;

    return Semantics(
      button: true,
      toggled: fasted,
      enabled: !forbidden,
      label: '${formatArabicDate(date)}${due ? '، يوم صيام' : ''}',
      excludeSemantics: true,
      onTap: forbidden ? null : () => onChanged(date, !fasted),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.tile),
        onTap: forbidden ? null : () => onChanged(date, !fasted),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            spacing: 6,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _names[date.weekday - 1],
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: extra.muted,
                  ),
                ),
              ),
              SizedBox.square(
                dimension: 34,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: fasted ? extra.accent : null,
                    border: Border.all(
                      width: due ? 1.6 : 1,
                      color: fasted || due
                          ? extra.accent
                          : scheme.outlineVariant,
                    ),
                  ),
                  child: Center(
                    child: MediaQuery.withNoTextScaling(
                      child: Text(
                        arabicDigits(hijri.day),
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: fasted
                              ? scheme.surface
                              : forbidden
                              ? extra.muted
                              : scheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
