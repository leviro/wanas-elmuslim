import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../data/app_settings.dart';
import '../../data/checklist.dart';
import '../../data/companion.dart';
import '../../data/prayer/prayer_calculator.dart';
import '../../data/prayer/prayer_config.dart';
import '../../data/prayer/prayer_kind.dart';
import '../../theme/app_theme.dart';
import '../../widgets/async_states.dart';
import '../companion/follow_up_screen.dart';
import '../prayer/prayer_format.dart';

const List<PrayerKind> _fivePrayers = <PrayerKind>[
  PrayerKind.fajr,
  PrayerKind.dhuhr,
  PrayerKind.asr,
  PrayerKind.maghrib,
  PrayerKind.isha,
];

class PrayerFollowUpCard extends StatefulWidget {
  const PrayerFollowUpCard({super.key});

  @override
  State<PrayerFollowUpCard> createState() => _PrayerFollowUpCardState();
}

class _PrayerFollowUpCardState extends State<PrayerFollowUpCard> {
  Timer? _timer;
  DateTime? _lastDay;
  List<PrayerKind> _lastStartedPrayers = [];
  PrayerDay? _cachedPrayerDay;
  String? _cachedConfig;
  Duration? _cachedTimeZoneOffset;

  @override
  void initState() {
    super.initState();

    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _checkPrayerTimes(),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return ListenableBuilder(
      listenable: scope.user,
      builder: (context, _) {
        // Read here, so resuming after Fajr moves on to the new logical day.
        final now = scope.clock();
        final config = scope.user.prayerConfig;
        final day = logicalDay(config, now);
        final prayerDay = _getPrayerDay(config, day, now.timeZoneOffset);
        _lastDay = day;
        _lastStartedPrayers = [
          for (final prayer in _fivePrayers)
            if (isTaskAvailableForDay('prayer:${prayer.name}', prayerDay, now))
              prayer,
        ];
        if (scope.user.excused(day)) return const _Excused();
        return FutureBuilder<Set<String>>(
          // Yesterday's answers must not show while today's load.
          key: ValueKey(formatLocalDay(day)),
          future: scope.user.checkedItems(day),
          builder: (context, snapshot) =>
              _card(context, snapshot, day, prayerDay, now),
        );
      },
    );
  }

  Widget _card(
    BuildContext context,
    AsyncSnapshot<Set<String>> snapshot,
    DateTime day,
    PrayerDay prayerDay,
    DateTime now,
  ) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final accent = colors.accent;
    final answers = snapshot.data;
    final completed = answers == null
        ? null
        : _fivePrayers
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
                  for (final prayer in _fivePrayers)
                    _prayerButton(
                      context,
                      prayer: prayer,
                      day: day,
                      prayerDay: prayerDay,
                      now: now,
                      prayed: answers.contains('prayer:${prayer.name}'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _prayerButton(
    BuildContext context, {
    required PrayerKind prayer,
    required DateTime day,
    required PrayerDay prayerDay,
    required DateTime now,
    required bool prayed,
  }) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final id = 'prayer:${prayer.name}';
    final available = isTaskAvailableForDay(id, prayerDay, now);
    final availableAt = taskAvailableAtForDay(id, prayerDay);
    final locked = !prayed && !available;
    final hint = locked && availableAt != null
        ? 'عند ${formatPrayerTime(availableAt)}'
        : null;

    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 5),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            prayer.arabicName,
            style: theme.textTheme.labelMedium?.copyWith(
              color: locked ? colors.muted : null,
            ),
          ),
          const SizedBox(height: 6),
          Icon(
            prayed
                ? Icons.check_circle_outline
                : locked
                ? Icons.lock_outline_rounded
                : Icons.radio_button_unchecked,
            color: prayed
                ? colors.accent
                : locked
                ? colors.muted
                : theme.colorScheme.onSurfaceVariant,
          ),
          if (hint != null) ...[
            const SizedBox(height: 2),
            Text(
              hint,
              style: theme.textTheme.labelSmall?.copyWith(color: colors.muted),
            ),
          ],
        ],
      ),
    );

    if (locked) {
      return Semantics(
        enabled: false,
        label: hint == null
            ? prayer.arabicName
            : '${prayer.arabicName}، متاح عند $hint',
        excludeSemantics: true,
        child: content,
      );
    }

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => FollowUpScreen(prayer: prayer, day: day),
        ),
      ),
      child: content,
    );
  }

  void _checkPrayerTimes() {
    if (!mounted) return;

    final scope = AppScope.of(context);
    final now = scope.clock();
    final config = scope.user.prayerConfig;
    final today = logicalDay(config, now);
    final prayerDay = _getPrayerDay(config, today, now.timeZoneOffset);

    final startedPrayers = [
      for (final prayer in _fivePrayers)
        if (isTaskAvailableForDay('prayer:${prayer.name}', prayerDay, now))
          prayer,
    ];
    if (_lastDay != today || !listEquals(_lastStartedPrayers, startedPrayers)) {
      setState(() {
        _lastDay = today;
        _lastStartedPrayers = startedPrayers;
      });
    }
  }

  PrayerDay _getPrayerDay(
    PrayerConfig config,
    DateTime day,
    Duration timeZoneOffset,
  ) {
    final normalized = DateTime(day.year, day.month, day.day);
    final encoded = config.encode();

    if (_cachedPrayerDay == null ||
        _cachedPrayerDay!.date != normalized ||
        _cachedConfig != encoded ||
        _cachedTimeZoneOffset != timeZoneOffset) {
      _cachedPrayerDay = prayerDayFor(config, normalized);
      _cachedConfig = encoded;
      _cachedTimeZoneOffset = timeZoneOffset;
    }

    return _cachedPrayerDay!;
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
