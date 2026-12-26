/// Prayer card on the home screen: next prayer, live countdown, progress
/// through the current period, and today's six times.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../data/app_settings.dart';
import '../../data/prayer/prayer_calculator.dart';
import '../../data/prayer/prayer_config.dart';
import '../../data/prayer/prayer_kind.dart';
import '../../theme/app_theme.dart';
import '../../theme/sky.dart';
import '../prayer/prayer_format.dart';
import '../prayer/prayer_screen.dart';

class PrayerHeroCard extends StatefulWidget {
  const PrayerHeroCard({super.key});

  @override
  State<PrayerHeroCard> createState() => _PrayerHeroCardState();
}

class _PrayerHeroCardState extends State<PrayerHeroCard> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  ({
    PrayerKind startKind,
    DateTime startAt,
    PrayerKind endKind,
    DateTime endAt,
    double progress,
  })
  _periodWindow(PrayerConfig config, DateTime now) {
    final DateTime base = DateTime(now.year, now.month, now.day);
    final List<({PrayerKind kind, DateTime at})> timeline =
        <({PrayerKind kind, DateTime at})>[];
    for (final int delta in const <int>[-1, 0, 1]) {
      final PrayerDay d = prayerDayFor(
        config,
        DateTime(base.year, base.month, base.day + delta),
      );
      for (final PrayerKind kind in PrayerKind.values) {
        timeline.add((kind: kind, at: d.times[kind]!));
      }
    }
    timeline.sort((a, b) => a.at.compareTo(b.at));

    ({PrayerKind kind, DateTime at}) start = timeline.first;
    ({PrayerKind kind, DateTime at}) end = timeline.last;
    for (final item in timeline) {
      if (!item.at.isAfter(now)) {
        start = item;
      } else {
        end = item;
        break;
      }
    }
    final int totalMs = end.at.difference(start.at).inMilliseconds;
    final int elapsedMs = now.difference(start.at).inMilliseconds;
    final double progress = totalMs <= 0
        ? 0.0
        : (elapsedMs / totalMs).clamp(0.0, 1.0);
    return (
      startKind: start.kind,
      startAt: start.at,
      endKind: end.kind,
      endAt: end.at,
      progress: progress,
    );
  }

  void _openPrayerScreen() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const PrayerScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final AppScope scope = AppScope.of(context);
    final bool disableAnimations = MediaQuery.disableAnimationsOf(context);
    final Duration animDuration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 240);
    final bool compactGrid =
        MediaQuery.textScalerOf(context).scale(14) >= 22 ||
        MediaQuery.sizeOf(context).width < 340;

    return ListenableBuilder(
      listenable: scope.user,
      builder: (BuildContext context, _) {
        final DateTime now = scope.clock();
        final PrayerConfig config = scope.user.prayerConfig;
        final PrayerKind period = currentPeriod(config, now);
        final ({PrayerKind kind, DateTime at}) next = nextPrayer(config, now);
        final PrayerDay today = prayerDayFor(config, now);
        final Sky style = Sky.at(now, today);
        final Duration remaining = next.at.difference(now);
        final window = _periodWindow(config, now);
        final int percent = (window.progress * 100).round();

        final TextTheme text = Theme.of(context).textTheme;
        final Color mutedOn = style.onColor.withValues(alpha: 0.78);
        final Color glass = style.panel;
        final Color strongGlass = style.onColor.withValues(alpha: 0.18);

        return TactilePress(
          child: AnimatedContainer(
            duration: animDuration,
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.hero),
              boxShadow: [
                BoxShadow(
                  color: style.colors[1].withValues(alpha: 0.28),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.hero),
              child: CustomPaint(
                painter: SkyPainter(
                  style,
                  // The middle of the top row is the one place with no text.
                  body: Offset(0.50 - 0.08 * Sky.travel(now, today), 0.14),
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    onTap: _openPrayerScreen,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            spacing: 8,
                            children: [
                              Text(
                                'الصلاة القادمة',
                                style: text.labelMedium?.copyWith(
                                  color: mutedOn,
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.location_on_outlined,
                                    size: 14,
                                    color: style.highlight,
                                  ),
                                  const SizedBox(width: 3),
                                  Flexible(
                                    child: Text(
                                      config.place.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: text.labelMedium?.copyWith(
                                        color: style.onColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 12,
                            runSpacing: 4,
                            children: [
                              Wrap(
                                spacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    next.kind.arabicName,
                                    style: text.headlineMedium?.copyWith(
                                      color: style.onColor,
                                    ),
                                  ),
                                  Text(
                                    formatPrayerTime(next.at),
                                    style: text.titleLarge?.copyWith(
                                      color: style.highlight,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: glass,
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.pill,
                                  ),
                                ),
                                child: Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    formatCountdown(remaining),
                                    style: text.titleSmall?.copyWith(
                                      color: style.onColor,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Semantics(
                            label:
                                'تقدّم فترة ${window.startKind.arabicName} إلى ${window.endKind.arabicName}: ${arabicDigits(percent)} بالمئة',
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(
                                AppRadii.pill,
                              ),
                              child: LinearProgressIndicator(
                                value: window.progress,
                                minHeight: 3,
                                backgroundColor: glass,
                                color: style.highlight,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: glass,
                              borderRadius: BorderRadius.circular(
                                AppRadii.tile,
                              ),
                            ),
                            child: compactGrid
                                ? _buildThreeByTwoTimes(
                                    today: today,
                                    period: period,
                                    nextKind: next.kind,
                                    style: style,
                                    activeBg: strongGlass,
                                    animDuration: animDuration,
                                    text: text,
                                  )
                                : Row(
                                    children: [
                                      for (final PrayerKind kind
                                          in PrayerKind.values)
                                        Expanded(
                                          child: _CompactHeroPrayerCell(
                                            kind: kind,
                                            time: today.times[kind]!,
                                            isCurrent: kind == period,
                                            isNext: kind == next.kind,
                                            style: style,
                                            activeBg: strongGlass,
                                            animDuration: animDuration,
                                            text: text,
                                          ),
                                        ),
                                    ],
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildThreeByTwoTimes({
    required PrayerDay today,
    required PrayerKind period,
    required PrayerKind nextKind,
    required Sky style,
    required Color activeBg,
    required Duration animDuration,
    required TextTheme text,
  }) {
    final List<PrayerKind> firstHalf = PrayerKind.values.sublist(0, 3);
    final List<PrayerKind> secondHalf = PrayerKind.values.sublist(3, 6);
    Widget rowOf(List<PrayerKind> kinds) => Row(
      children: [
        for (final PrayerKind kind in kinds)
          Expanded(
            child: _CompactHeroPrayerCell(
              kind: kind,
              time: today.times[kind]!,
              isCurrent: kind == period,
              isNext: kind == nextKind,
              style: style,
              activeBg: activeBg,
              animDuration: animDuration,
              text: text,
            ),
          ),
      ],
    );
    return Column(
      children: [
        rowOf(firstHalf),
        const SizedBox(height: 4),
        rowOf(secondHalf),
      ],
    );
  }
}

class _CompactHeroPrayerCell extends StatelessWidget {
  const _CompactHeroPrayerCell({
    required this.kind,
    required this.time,
    required this.isCurrent,
    required this.isNext,
    required this.style,
    required this.activeBg,
    required this.animDuration,
    required this.text,
  });

  final PrayerKind kind;
  final DateTime time;
  final bool isCurrent;
  final bool isNext;
  final Sky style;
  final Color activeBg;
  final Duration animDuration;
  final TextTheme text;

  @override
  Widget build(BuildContext context) {
    final Color nameColor = isCurrent
        ? style.highlight
        : style.onColor.withValues(alpha: isNext ? 0.95 : 0.72);
    final Color timeColor = isCurrent
        ? style.onColor
        : style.onColor.withValues(alpha: isNext ? 0.98 : 0.85);
    return Semantics(
      label:
          '${kind.arabicName} ${formatPrayerTime(time)}${isCurrent ? '، الوقت الحالي' : ''}',
      child: AnimatedContainer(
        duration: animDuration,
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        decoration: BoxDecoration(
          color: isCurrent ? activeBg : null,
          borderRadius: BorderRadius.circular(AppRadii.chip),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                kind.arabicName,
                maxLines: 1,
                style: text.labelSmall?.copyWith(
                  color: nameColor,
                  fontWeight: isCurrent || isNext
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                formatCompactPrayerTime(time),
                maxLines: 1,
                style: text.labelMedium?.copyWith(
                  color: timeColor,
                  fontWeight: isCurrent || isNext
                      ? FontWeight.w700
                      : FontWeight.w500,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
