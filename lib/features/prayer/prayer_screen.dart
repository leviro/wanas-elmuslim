import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/arabic_search.dart';
import '../../data/app_settings.dart';
import '../../data/prayer/cities.dart';
import '../../data/prayer/prayer_calculator.dart';
import '../../data/prayer/prayer_config.dart';
import '../../data/prayer/prayer_kind.dart';
import '../mosques/mosques_screen.dart';
import '../../theme/app_theme.dart';
import '../../theme/sky.dart';
import '../calendar/hijri_date_line.dart';
import '../reminders/reminders_screen.dart';
import 'prayer_alert_screen.dart';
import 'prayer_format.dart';
import 'timetable_screen.dart';
import 'use_my_location.dart';

class PrayerScreen extends StatefulWidget {
  const PrayerScreen({super.key});

  @override
  State<PrayerScreen> createState() => _PrayerScreenState();
}

class _PrayerScreenState extends State<PrayerScreen> {
  int _dayOffset = 0;
  bool _locatingGps = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _dayOffset == 0) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _pickCity(PrayerConfig config) async {
    final PrayerPlace? picked = await showModalBottomSheet<PrayerPlace>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CityPickerSheet(current: config.place),
    );
    if (picked == null || !mounted) return;
    await AppScope.of(
      context,
    ).user.setPrayerConfig(config.copyWith(place: picked));
  }

  Future<void> _useGps() async {
    if (_locatingGps) return;
    setState(() => _locatingGps = true);
    try {
      await useMyLocation(context);
    } finally {
      if (mounted) setState(() => _locatingGps = false);
    }
  }

  Future<void> _pickMethod(PrayerConfig config) async {
    final PrayerMethod? picked = await showModalBottomSheet<PrayerMethod>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _MethodPickerSheet(current: config.method),
    );
    if (picked == null || !mounted) return;
    await AppScope.of(
      context,
    ).user.setPrayerConfig(config.copyWith(method: picked));
  }

  @override
  Widget build(BuildContext context) {
    final AppScope scope = AppScope.of(context);
    final bool disableAnimations = MediaQuery.disableAnimationsOf(context);
    final Duration animDuration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 240);

    return Scaffold(
      appBar: AppBar(
        title: const Text('مواقيت الصلاة'),
        actions: [
          IconButton(
            tooltip: 'الأيام القادمة',
            icon: const Icon(Icons.calendar_view_week_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const TimetableScreen()),
            ),
          ),
          IconButton(
            tooltip: 'إعدادات الأذان',
            icon: const Icon(Icons.notifications_active_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const RemindersScreen()),
            ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: scope.user,
        builder: (BuildContext context, _) {
          final DateTime now = scope.clock();
          final DateTime todayDate = DateTime(now.year, now.month, now.day);
          final DateTime selectedDate = DateTime(
            todayDate.year,
            todayDate.month,
            todayDate.day + _dayOffset,
          );
          final bool isToday = _dayOffset == 0;
          final PrayerConfig config = scope.user.prayerConfig;
          final PrayerDay day = prayerDayFor(config, selectedDate);
          final ({PrayerKind kind, DateTime at})? next = isToday
              ? nextPrayer(config, now)
              : null;
          final bool nextIsToday =
              next != null && isSameLocalDay(next.at, todayDate);

          final ColorScheme scheme = Theme.of(context).colorScheme;
          final TextTheme text = Theme.of(context).textTheme;
          final AppColors extra = AppColors.of(context);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              RevealIn(
                order: 0,
                child: _DaySwitcherCard(
                  date: selectedDate,
                  isToday: isToday,
                  onPrevious: () => setState(() => _dayOffset--),
                  onNext: () => setState(() => _dayOffset++),
                  onResetToday: () => setState(() => _dayOffset = 0),
                ),
              ),
              const SizedBox(height: 14),
              if (next != null && !nextIsToday) ...[
                _NextTomorrowBanner(
                  next: next,
                  remaining: next.at.difference(now),
                ),
                const SizedBox(height: 14),
              ],
              RevealIn(
                order: 1,
                child: Column(
                  children: [
                    for (final PrayerKind kind in PrayerKind.values)
                      _PrayerTimeRow(
                        kind: kind,
                        time: day.times[kind]!,
                        isNext: nextIsToday && next.kind == kind,
                        remaining: nextIsToday && next.kind == kind
                            ? next.at.difference(now)
                            : null,
                        animDuration: animDuration,
                        onTap: kind == PrayerKind.sunrise
                            ? null
                            : () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => PrayerAlertScreen(kind: kind),
                                ),
                              ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const SectionHeader(
                title: 'الموقع',
                icon: Icons.location_on_outlined,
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
                          IconBadge(
                            icon: Icons.location_on_outlined,
                            backgroundColor: scheme.primaryContainer,
                            foregroundColor: scheme.onPrimaryContainer,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  config.place.name,
                                  style: text.titleMedium,
                                ),
                                Text(
                                  'المدينة الحالية',
                                  style: text.bodySmall?.copyWith(
                                    color: extra.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      LayoutBuilder(
                        builder: (BuildContext context, BoxConstraints box) {
                          final bool stack =
                              box.maxWidth < 270 ||
                              MediaQuery.textScalerOf(context).scale(14) > 18;
                          final Widget cityButton = OutlinedButton.icon(
                            onPressed: () => _pickCity(config),
                            icon: const Icon(Icons.search_outlined),
                            label: const Text('اختيار مدينة'),
                          );
                          final Widget locationButton = OutlinedButton.icon(
                            onPressed: _locatingGps ? null : _useGps,
                            icon: _locatingGps
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.my_location_outlined),
                            label: const Text('موقعي الحالي'),
                          );
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (stack) ...[
                                cityButton,
                                const SizedBox(height: 10),
                                locationButton,
                              ] else
                                Row(
                                  children: [
                                    Expanded(child: cityButton),
                                    const SizedBox(width: 10),
                                    Expanded(child: locationButton),
                                  ],
                                ),
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                onPressed: () => openMosques(context),
                                icon: const Icon(Icons.mosque_outlined),
                                label: const Text('المساجد القريبة'),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const SectionHeader(
                title: 'إعدادات الحساب',
                icon: Icons.tune_rounded,
              ),
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      minTileHeight: 56,
                      leading: const Icon(Icons.calculate_outlined),
                      title: const Text('طريقة الحساب'),
                      subtitle: Text(config.method.arabicName),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _pickMethod(config),
                    ),
                    Divider(height: 1, color: scheme.outlineVariant),
                    SwitchListTile(
                      title: const Text('العصر على المذهب الحنفي'),
                      subtitle: const Text('المذهب الحنفي لوقت صلاة العصر'),
                      value: config.hanafiAsr,
                      onChanged: (bool value) => scope.user.setPrayerConfig(
                        config.copyWith(hanafiAsr: value),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Card(
                color: scheme.surfaceContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, color: extra.muted),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'تُحسب مواقيت الصلاة محلياً على جهازك دون الحاجة إلى إنترنت، وتُعرض بتوقيت هاتفك الحالي.',
                          style: text.bodyMedium?.copyWith(color: extra.muted),
                        ),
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

class _DaySwitcherCard extends StatelessWidget {
  const _DaySwitcherCard({
    required this.date,
    required this.isToday,
    required this.onPrevious,
    required this.onNext,
    required this.onResetToday,
  });

  final DateTime date;
  final bool isToday;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onResetToday;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final AppColors extra = AppColors.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'اليوم السابق',
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: onPrevious,
                ),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        formatArabicDate(date),
                        textAlign: TextAlign.center,
                        style: text.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatHijriDate(context, date),
                        textAlign: TextAlign.center,
                        style: text.bodyMedium?.copyWith(color: extra.muted),
                      ),
                      if (isToday) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                          ),
                          child: Text(
                            'اليوم',
                            style: text.labelSmall?.copyWith(
                              color: scheme.onSecondaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'اليوم التالي',
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: onNext,
                ),
              ],
            ),
            if (!isToday)
              TextButton(
                onPressed: onResetToday,
                child: const Text('العودة إلى اليوم'),
              ),
          ],
        ),
      ),
    );
  }
}

class _NextTomorrowBanner extends StatelessWidget {
  const _NextTomorrowBanner({required this.next, required this.remaining});

  final ({PrayerKind kind, DateTime at}) next;
  final Duration remaining;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    return Card(
      color: scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'الصلاة القادمة: ${next.kind.arabicName} (غداً) ${formatPrayerTime(next.at)}',
              style: text.titleSmall?.copyWith(
                color: scheme.onSecondaryContainer,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'متبقي ',
                  style: text.bodyMedium?.copyWith(
                    color: scheme.onSecondaryContainer,
                  ),
                ),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    formatCountdown(remaining),
                    style: text.bodyMedium?.copyWith(
                      color: scheme.onSecondaryContainer,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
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

/// One time of the day on its own piece of sky.
class _PrayerTimeRow extends StatelessWidget {
  const _PrayerTimeRow({
    required this.kind,
    required this.time,
    required this.isNext,
    required this.remaining,
    required this.animDuration,
    this.onTap,
  });

  final PrayerKind kind;
  final DateTime time;
  final bool isNext;
  final Duration? remaining;
  final Duration animDuration;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final Sky sky = Sky.of(kind);
    final Color on = sky.onColor;
    final radius = BorderRadius.circular(AppRadii.tile);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AnimatedContainer(
        duration: animDuration,
        curve: Curves.easeOutCubic,
        foregroundDecoration: BoxDecoration(
          borderRadius: radius,
          border: isNext
              ? Border.all(color: AppColors.of(context).accent, width: 3)
              : null,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              child: CustomPaint(
                // The sun or moon sits between the name and the time, higher or
                // lower as it would be.
                painter: SkyPainter(
                  sky,
                  body: Offset(0.31, switch (kind) {
                    PrayerKind.dhuhr => 0.32,
                    PrayerKind.sunrise || PrayerKind.maghrib => 0.66,
                    _ => 0.46,
                  }),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: isNext ? 20 : 16,
                  ),
                  child: Row(
                    children: [
                      Icon(prayerIcon(kind), color: on, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              kind.arabicName,
                              style: text.titleMedium?.copyWith(
                                color: on,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (isNext && remaining != null) ...[
                              const SizedBox(height: 2),
                              Wrap(
                                spacing: 6,
                                runSpacing: 2,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'القادمة • متبقي',
                                    style: text.bodySmall?.copyWith(
                                      color: sky.highlight,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      formatCountdown(remaining!),
                                      style: text.bodySmall?.copyWith(
                                        color: sky.highlight,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        formatPrayerTime(time),
                        style: text.titleMedium?.copyWith(
                          color: on,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (onTap != null) ...[
                        const SizedBox(width: 8),
                        Icon(
                          Icons.tune_rounded,
                          color: on,
                          size: 18,
                          semanticLabel: 'إعدادات الصلاة',
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CityPickerSheet extends StatefulWidget {
  const _CityPickerSheet({required this.current});

  final PrayerPlace current;

  @override
  State<_CityPickerSheet> createState() => _CityPickerSheetState();
}

class _CityPickerSheetState extends State<_CityPickerSheet> {
  final TextEditingController _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final AppColors extra = AppColors.of(context);

    final String needle = normalizeArabicForSearch(_query.text);
    final List<PrayerPlace> filtered = needle.isEmpty
        ? kCities
        : kCities
              .where(
                (PrayerPlace c) =>
                    normalizeArabicForSearch(c.name).contains(needle),
              )
              .toList();

    final double maxHeight = MediaQuery.sizeOf(context).height * 0.8;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('اختيار مدينة', style: text.titleLarge),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _query,
                    decoration: const InputDecoration(
                      labelText: 'ابحث عن مدينة',
                      prefixIcon: Icon(Icons.search_outlined),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: scheme.outlineVariant),
            Flexible(
              child: filtered.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'لا توجد مدينة مطابقة',
                        textAlign: TextAlign.center,
                        style: text.bodyMedium?.copyWith(color: extra.muted),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: filtered.length,
                      itemBuilder: (BuildContext context, int index) {
                        final PrayerPlace city = filtered[index];
                        final bool selected = city == widget.current;
                        return ListTile(
                          minTileHeight: 48,
                          title: Text(city.name),
                          trailing: selected
                              ? Icon(
                                  Icons.check_outlined,
                                  color: scheme.primary,
                                )
                              : null,
                          onTap: () => Navigator.of(context).pop(city),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MethodPickerSheet extends StatelessWidget {
  const _MethodPickerSheet({required this.current});

  final PrayerMethod current;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.75;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Text('طريقة الحساب', style: text.titleLarge),
          ),
          Divider(height: 1, color: scheme.outlineVariant),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: PrayerMethod.values.length,
              itemBuilder: (BuildContext context, int index) {
                final PrayerMethod method = PrayerMethod.values[index];
                final bool selected = method == current;
                return ListTile(
                  minTileHeight: 48,
                  title: Text(method.arabicName),
                  trailing: selected
                      ? Icon(Icons.check_outlined, color: scheme.primary)
                      : null,
                  onTap: () => Navigator.of(context).pop(method),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
