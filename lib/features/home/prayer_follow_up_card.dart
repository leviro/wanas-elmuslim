import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../data/app_settings.dart';
import '../../data/companion.dart';
import '../../data/prayer/prayer_calculator.dart';
import '../../data/prayer/prayer_config.dart';
import '../../data/prayer/prayer_kind.dart';
import '../../theme/app_theme.dart';
import '../../widgets/async_states.dart';
import '../companion/follow_up_screen.dart';

class PrayerFollowUpCard extends StatefulWidget {
  const PrayerFollowUpCard({super.key});

  @override
  State<PrayerFollowUpCard> createState() => _PrayerFollowUpCardState();
}

class _PrayerFollowUpCardState extends State<PrayerFollowUpCard> {
  Timer? _timer;
  DateTime? _lastDay;
  List<PrayerKind> _lastVisiblePrayers = [];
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
        // Read here, so resuming after midnight moves on to the new day.
        final day = scope.clock();
        _lastDay = DateTime(day.year, day.month, day.day);

        _lastVisiblePrayers = startedPrayersForDay(
          _getPrayerDay(scope.user.prayerConfig, day),
          day,
        );
        if (scope.user.excused(day)) return const _Excused();
        return FutureBuilder<Set<String>>(
          // Yesterday's answers must not show while today's load.
          key: ValueKey(formatLocalDay(day)),
          future: scope.user.checkedItems(day),
          builder: (context, snapshot) => _card(context, snapshot, day),
        );
      },
    );
  }

  Widget _card(
    BuildContext context,
    AsyncSnapshot<Set<String>> snapshot,
    DateTime day,
  ) {
    final visiblePrayers = _lastVisiblePrayers;
    final theme = Theme.of(context);
    final accent = AppColors.of(context).accent;
    final answers = snapshot.data;
    final completed = answers == null
        ? null
        : visiblePrayers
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
            else if (visiblePrayers.isEmpty)
              const Text('لم يدخل وقت صلاة الفجر بعد')
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  for (final prayer in visiblePrayers)
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) =>
                              FollowUpScreen(prayer: prayer, day: day),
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

  void _checkPrayerTimes() {
    if (!mounted) return;

    final scope = AppScope.of(context);
    final now = scope.clock();
    final today = DateTime(now.year, now.month, now.day);

    final visiblePrayers = startedPrayersForDay(
      _getPrayerDay(scope.user.prayerConfig, now),
      now,
    );
    if (_lastDay != today || !listEquals(_lastVisiblePrayers, visiblePrayers)) {
      setState(() {
        _lastDay = today;
        _lastVisiblePrayers = visiblePrayers;
      });
    }
  }

  PrayerDay _getPrayerDay(PrayerConfig config, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);

    final encoded = config.encode();

    if (_cachedPrayerDay == null ||
        _cachedPrayerDay!.date != today ||
        _cachedConfig != encoded ||
        _cachedTimeZoneOffset != now.timeZoneOffset) {
      _cachedPrayerDay = prayerDayFor(config, now);
      _cachedConfig = encoded;
      _cachedTimeZoneOffset = now.timeZoneOffset;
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
