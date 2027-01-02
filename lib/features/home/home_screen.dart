/// Hub home screen for "ونس المسلم".
library;

import '../../data/prayer/prayer_kind.dart';
import '../../data/prayer/prayer_calculator.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../core/hijri.dart';
import '../../data/companion.dart';
import '../../data/adhkar_repository.dart';
import '../../data/app_settings.dart';
import '../../data/quran_models.dart';
import '../../data/reminders/reminder_settings.dart';
import '../../data/user_store.dart';
import '../../data/weekly_challenge.dart';
import '../../theme/app_theme.dart';
import '../../theme/brand.dart';
import '../adhkar/adhkar_category_screen.dart';
import '../adhkar/adhkar_home_screen.dart';
import '../calendar/hijri_calendar_screen.dart';
import '../calendar/hijri_date_line.dart';
import '../checklist/checklist_card.dart';
import '../journey/journey_screen.dart';
import '../notifications/notifications_screen.dart';
import '../qibla/qibla_screen.dart';
import '../quran/open_mushaf.dart';
import '../settings/settings_screen.dart';
import '../tasbih/tasbih_screen.dart';
import '../wird/wird_detail_screen.dart';
import '../wird/wird_form.dart';
import '../wird/wird_format.dart';
import 'daily_card.dart';
import 'prayer_follow_up_card.dart';
import 'prayer_hero_card.dart';
import '../../widgets/async_states.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppScope scope = AppScope.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
          children: [
            const RevealIn(order: 0, child: _HomeHeader()),
            const _PermissionNudge(),
            if (scope.user.recoveredFromCorruption) ...[
              const SizedBox(height: 10),
              const _CorruptionNoticeCard(),
            ],
            const SizedBox(height: 10),
            const RevealIn(order: 1, child: PrayerHeroCard()),
            const SizedBox(height: 10),
            const RevealIn(order: 2, child: _QuickWorshipRow()),
            // Clear of the sky's glow and clouds.
            const SizedBox(height: 18),
            _HomeDynamicSections(scope: scope),
          ],
        ),
      ),
    );
  }
}

/// The adhan is on from the start, so ask for what it needs while it is
/// missing.
class _PermissionNudge extends StatefulWidget {
  const _PermissionNudge();

  @override
  State<_PermissionNudge> createState() => _PermissionNudgeState();
}

class _PermissionNudgeState extends State<_PermissionNudge>
    with WidgetsBindingObserver {
  bool _missing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _check();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _check() async {
    final scope = AppScope.of(context);
    final service = scope.notifications;
    if (service == null || !scope.user.reminders.anyOn) return;
    final bool allowed = await service.hasNotificationPermission();
    if (mounted && _missing == allowed) setState(() => _missing = !allowed);
  }

  Future<void> _allow() async {
    final service = AppScope.of(context).notifications;
    await service?.requestPermissions();
    await service?.reschedule();
    await _check();
  }

  @override
  Widget build(BuildContext context) {
    if (!_missing) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Card(
        child: ListTile(
          dense: true,
          leading: const Icon(Icons.notifications_off_outlined),
          title: const Text('اسمح بالإشعارات ليصلك الأذان'),
          trailing: TextButton(onPressed: _allow, child: const Text('السماح')),
        ),
      ),
    );
  }
}

String _greetingForHour(int hour) {
  if (hour >= 4 && hour < 12) return 'صباح الخير';
  if (hour >= 12 && hour < 17) return 'طاب نهارك';
  if (hour >= 17 && hour < 21) return 'مساء الخير';
  return 'طابت ليلتك';
}

/// Greeting over the Hijri date (which opens the calendar), then the
/// notification bell and settings.
class _HomeHeader extends StatelessWidget {
  const _HomeHeader();

  void _push(BuildContext context, Widget screen) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final AppScope scope = AppScope.of(context);
    final ThemeData theme = Theme.of(context);
    final AppColors extra = AppColors.of(context);
    final bool dark = theme.brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: scope.user,
      builder: (BuildContext context, _) {
        final DateTime now = scope.clock();
        final List<String> occasions = HijriDate.of(
          now,
          offset: scope.user.hijriOffset,
        ).occasions;
        final String dateLine = [
          formatHijriDate(context, now),
          ...occasions,
        ].join(' · ');

        return Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: dark ? BrandPalette.ink : BrandPalette.navy,
                borderRadius: BorderRadius.circular(AppRadii.chip),
              ),
              child: const Center(
                child: BrandMark(
                  size: 25,
                  color: BrandPalette.cream,
                  flame: BrandPalette.amber,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                button: true,
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadii.chip),
                  onTap: () => _push(context, const HijriCalendarScreen()),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          scope.user.name.isEmpty
                              ? _greetingForHour(now.hour)
                              : '${_greetingForHour(now.hour)} يا ${shortName(scope.user.name)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          dateLine,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: extra.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'القبلة',
              onPressed: () => _push(context, const QiblaScreen()),
              icon: const Icon(Icons.explore_outlined),
            ),
            FutureBuilder<int>(
              future: scope.user.unreadNotifications(now),
              builder: (BuildContext context, AsyncSnapshot<int> unread) {
                final int count = unread.data ?? 0;
                return IconButton(
                  tooltip: 'الإشعارات',
                  onPressed: () => _push(context, const NotificationsScreen()),
                  icon: Badge(
                    isLabelVisible: count > 0,
                    label: Text(arabicDigits(count > 9 ? '+9' : count)),
                    child: const Icon(Icons.notifications_none_rounded),
                  ),
                );
              },
            ),
            IconButton(
              tooltip: 'الإعدادات',
              onPressed: () => _push(context, const SettingsScreen()),
              icon: const Icon(Icons.settings_outlined),
            ),
          ],
        );
      },
    );
  }
}

class _CorruptionNoticeCard extends StatelessWidget {
  const _CorruptionNoticeCard();

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    return Card(
      color: scheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, color: scheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'تعرّضت قاعدة البيانات المحلية للتلف، فأُنشئت قاعدة بيانات جديدة على جهازك.',
                style: text.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeData {
  const _HomeData({
    required this.page,
    required this.surahName,
    required this.lastRead,
    required this.adhkarToday,
    required this.wirds,
    required this.lastSevenDays,
    required this.challengeDone,
  });

  final int page;
  final int challengeDone;
  final String surahName;
  final AyahRef? lastRead;

  /// The adhkar set for this time of day, and how much of it is done.
  final List<({AdhkarCategory category, int done})> adhkarToday;
  final List<Wird> wirds;
  final List<JourneyDay> lastSevenDays;
}

class _HomeDynamicSections extends StatelessWidget {
  const _HomeDynamicSections({required this.scope});

  final AppScope scope;

  Future<_HomeData> _load() async {
    final DateTime now = scope.clock();
    final DateTime today = logicalDay(scope.user.prayerConfig, now);
    final AyahRef? last = await scope.user.lastRead();
    final List<Surah> surahs = await scope.quran.surahs();
    final int page = last == null ? 1 : await scope.quran.pageOf(last);
    final Surah surah = last == null
        ? surahs.first
        : surahs.firstWhere(
            (Surah s) => s.number == last.surah,
            orElse: () => surahs.first,
          );

    final categories = await scope.adhkar.categories();
    final counts = await scope.user.dhikrCounts(today);
    final adhkarToday = <({AdhkarCategory category, int done})>[];
    final currentSeed = switch (currentPeriod(scope.user.prayerConfig, now)) {
      PrayerKind.fajr || PrayerKind.sunrise => 'morning',
      PrayerKind.dhuhr => 'after_prayer',
      PrayerKind.asr || PrayerKind.maghrib => 'evening',
      PrayerKind.isha => 'before_sleep',
    };
    for (final seed in {'morning', 'evening', currentSeed}) {
      final category = categories.where((c) => c.seed == seed).firstOrNull;
      if (category == null) continue;
      var done = 0;
      for (final item in await scope.adhkar.items(category.id)) {
        if ((counts[item.id] ?? 0) >= item.count) done++;
      }
      adhkarToday.add((category: category, done: done));
    }

    final List<Wird> wirds = await scope.user.wirds(today);
    final DateTime sevenStart = DateTime(
      today.year,
      today.month,
      today.day - 6,
    );
    final List<JourneyDay> lastSevenDays = await scope.user.journey(sevenStart);

    return _HomeData(
      page: page,
      surahName: surah.name,
      lastRead: last,
      adhkarToday: adhkarToday,
      wirds: wirds,
      lastSevenDays: lastSevenDays,
      challengeDone: await challengeProgress(
        scope.user,
        challengeFor(today),
        today,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: scope.user,
      builder: (BuildContext context, _) {
        return FutureBuilder<_HomeData>(
          future: _load(),
          builder: (BuildContext context, AsyncSnapshot<_HomeData> snapshot) {
            if (snapshot.hasError &&
                snapshot.connectionState == ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: ErrorState(
                  message: 'تعذّر تحميل بيانات الصفحة الرئيسية.',
                ),
              );
            }
            final _HomeData? data = snapshot.data;
            if (data == null) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: LoadingState(),
              );
            }
            final DateTime today = logicalDay(
              scope.user.prayerConfig,
              scope.clock(),
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _NowRow(data: data),
                const SizedBox(height: 10),
                // The checklist card below already says an excuse is on.
                if (!scope.user.excused(today)) ...[
                  const PrayerFollowUpCard(),
                  const SizedBox(height: 10),
                ],
                const ChecklistCard(preview: 3, prayersElsewhere: true),
                const SizedBox(height: 10),
                _WirdSection(wirds: data.wirds),
                const SizedBox(height: 10),
                const DailyCard(),
                const SizedBox(height: 10),
                _ChallengeCard(
                  challenge: challengeFor(today),
                  done: data.challengeDone,
                  lastPage: data.page,
                ),
                const SizedBox(height: 14),
                _LastSevenDaysSection(days: data.lastSevenDays, now: today),
              ],
            );
          },
        );
      },
    );
  }
}

/// Two short ways into the most used worship screens, right under the prayer
/// card.
class _QuickWorshipRow extends StatelessWidget {
  const _QuickWorshipRow();

  @override
  Widget build(BuildContext context) {
    void open(Widget screen) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));

    return Row(
      children: [
        Expanded(
          child: _QuickWorshipEntry(
            icon: Icons.auto_awesome_rounded,
            label: 'الأذكار',
            onTap: () => open(const AdhkarHomeScreen()),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _QuickWorshipEntry(
            icon: Icons.touch_app_rounded,
            label: 'التسبيح',
            onTap: () => open(const TasbihScreen()),
          ),
        ),
      ],
    );
  }
}

class _QuickWorshipEntry extends StatelessWidget {
  const _QuickWorshipEntry({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppColors extra = AppColors.of(context);
    return Semantics(
      button: true,
      label: label,
      child: TactilePress(
        child: Card(
          margin: EdgeInsets.zero,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadii.card),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Icon(icon, size: 20, color: extra.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// This week's goal, one line with how far it is. A tap goes where it is done.
class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({
    required this.challenge,
    required this.done,
    required this.lastPage,
  });

  final WeeklyChallenge challenge;
  final int done;
  final int lastPage;

  @override
  Widget build(BuildContext context) {
    final phrase = challenge.phrase;
    final reached = done >= challenge.target;
    return Card(
      child: ListTile(
        dense: true,
        leading: Icon(
          reached ? Icons.check_circle_rounded : Icons.emoji_events_outlined,
          color: AppColors.of(context).accent,
        ),
        title: Text('تحدي الأسبوع: ${challenge.title}'),
        subtitle: reached
            ? const Text('أنجزته، جزاك الله خيرًا')
            : Padding(
                padding: const EdgeInsets.only(top: 6),
                child: LinearProgressIndicator(
                  value: (done / challenge.target).clamp(0, 1),
                ),
              ),
        trailing: Text(
          '${arabicDigits(done)} من ${arabicDigits(challenge.target)}',
        ),
        onTap: () {
          if (phrase == null) {
            openMushaf(context, page: lastPage);
          } else {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => TasbihScreen(phrase: phrase),
              ),
            );
          }
        },
      ),
    );
  }
}

/// The two things most often wanted: the adhkar of this hour and the place
/// reading stopped.
class _NowRow extends StatelessWidget {
  const _NowRow({required this.data});

  final _HomeData data;

  @override
  Widget build(BuildContext context) {
    final tiles = [
      for (final entry in data.adhkarToday)
        _NowTile(
          icon: switch (entry.category.seed) {
            'morning' => Icons.wb_twilight_rounded,
            'after_prayer' => Icons.mosque_outlined,
            'before_sleep' => Icons.bedtime_outlined,
            _ => Icons.nights_stay_outlined,
          },
          title: switch (entry.category.seed) {
            'morning' => 'أذكار الصباح',
            'after_prayer' => 'أذكار بعد الصلاة',
            'before_sleep' => 'أذكار النوم',
            _ => 'أذكار المساء',
          },
          detail: entry.done >= entry.category.itemCount
              ? 'تمّت اليوم'
              : '${arabicDigits(entry.done)} من ${arabicDigits(entry.category.itemCount)}',
          progress: entry.category.itemCount == 0
              ? 0
              : entry.done / entry.category.itemCount,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => AdhkarCategoryScreen(category: entry.category),
            ),
          ),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _NowTile(
          icon: Icons.menu_book_rounded,
          title: data.lastRead == null ? 'ابدأ القراءة' : 'واصل قراءتك',
          detail: '${data.surahName} · ص ${arabicDigits(data.page)}',
          progress: data.lastRead == null ? 0 : data.page / kMushafPageCount,
          onTap: () =>
              openMushaf(context, page: data.page, highlight: data.lastRead),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final single =
                constraints.maxWidth < 300 ||
                MediaQuery.textScalerOf(context).scale(14) > 19;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tile in tiles)
                  SizedBox(
                    width: single
                        ? constraints.maxWidth
                        : (constraints.maxWidth - 8) / 2,
                    child: tile,
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _NowTile extends StatelessWidget {
  const _NowTile({
    required this.icon,
    required this.title,
    required this.detail,
    required this.progress,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String detail;
  final double progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppColors extra = AppColors.of(context);
    return TactilePress(
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(icon, size: 22, color: extra.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: theme.textTheme.titleSmall),
                          Text(
                            detail,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: extra.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              LinearProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                minHeight: 3,
                color: extra.accent,
                backgroundColor: theme.colorScheme.surfaceContainerHigh,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WirdSection extends StatelessWidget {
  const _WirdSection({required this.wirds});

  final List<Wird> wirds;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'وِردك',
          icon: Icons.track_changes_rounded,
          action: Tooltip(
            message: 'إضافة هدف',
            child: TextButton.icon(
              onPressed: () => showWirdForm(context),
              icon: const Icon(Icons.add_outlined, size: 18),
              label: const Text('إضافة'),
            ),
          ),
        ),
        if (wirds.isEmpty) const _EmptyWirdCard(),
        for (int i = 0; i < wirds.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          _WirdCard(wird: wirds[i]),
        ],
      ],
    );
  }
}

/// Shown before the first goal: says what a wird is and opens the form.
class _EmptyWirdCard extends StatelessWidget {
  const _EmptyWirdCard();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppColors extra = AppColors.of(context);
    return Card(
      key: const ValueKey('wird-empty-card'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.flag_outlined, size: 20, color: extra.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ابدأ وِردك الخاص',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'اختر هدفًا يناسبك: قراءة أو ذكر أو حفظ، بحجمٍ يساعدك على الاستمرار. وتابع تقدّمك بهدوء.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: extra.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final WirdSuggestion suggestion in kWirdSuggestions)
                  ActionChip(
                    label: Text(
                      suggestion.chipLabel,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onPressed: () => showWirdForm(context, initial: suggestion),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.tonalIcon(
                onPressed: () => showWirdForm(context),
                icon: const Icon(Icons.add_outlined, size: 18),
                label: const Text('إضافة هدف'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WirdCard extends StatelessWidget {
  const _WirdCard({required this.wird});

  final Wird wird;

  @override
  Widget build(BuildContext context) {
    final AppScope scope = AppScope.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final AppColors extra = AppColors.of(context);

    final int? target = wird.target;
    final bool hasTarget = target != null && target > 0;
    final bool reached = hasTarget && wird.done >= target;

    return TactilePress(
      child: Card(
        child: InkWell(
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => WirdDetailScreen(id: wird.id),
              ),
            );
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(wird.label, style: text.titleSmall),
                          Wrap(
                            spacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                wird.period.arabicName,
                                style: text.bodySmall?.copyWith(
                                  color: extra.muted,
                                ),
                              ),
                              Text(
                                formatWirdCompactProgress(wird),
                                style: text.bodySmall?.copyWith(
                                  color: extra.muted,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              if (reached)
                                Icon(
                                  Icons.check_outlined,
                                  size: 16,
                                  color: extra.accent,
                                  semanticLabel: 'تم بلوغ الهدف',
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: () => scope.user.tickWird(
                        wird.id,
                        logicalDay(scope.user.prayerConfig, scope.clock()),
                      ),
                      child: Text('+${arabicDigits(1)}'),
                    ),
                  ],
                ),
              ),
              if (hasTarget)
                LinearProgressIndicator(
                  value: (wird.done / target).clamp(0.0, 1.0),
                  minHeight: 3,
                  backgroundColor: scheme.surfaceContainerHigh,
                  color: reached ? extra.accent : scheme.primary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LastSevenDaysSection extends StatelessWidget {
  const _LastSevenDaysSection({required this.days, required this.now});

  final List<JourneyDay> days;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final AppColors extra = AppColors.of(context);

    final Map<String, JourneyDay> byDay = <String, JourneyDay>{
      for (final JourneyDay d in days) d.day: d,
    };
    final List<DateTime> dates = <DateTime>[
      for (int offset = 6; offset >= 0; offset--)
        DateTime(now.year, now.month, now.day - offset),
    ];
    final int pages = days.fold(0, (int s, JourneyDay d) => s + d.pages);
    final int adhkar = days.fold(0, (int s, JourneyDay d) => s + d.adhkar);
    final int wird = days.fold(0, (int s, JourneyDay d) => s + d.wird);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'آخر ${arabicDigits(7)} أيام',
          icon: Icons.route_rounded,
          action: TextButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const JourneyScreen()),
              );
            },
            child: const Text('إنجازاتي'),
          ),
        ),
        TactilePress(
          child: Card(
            child: InkWell(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const JourneyScreen(),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        for (int i = 0; i < dates.length; i++) ...[
                          if (i > 0) const SizedBox(width: 5),
                          Expanded(
                            child: _MiniDayPill(
                              date: dates[i],
                              active: byDay.containsKey(
                                formatLocalDay(dates[i]),
                              ),
                              isToday: i == dates.length - 1,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${arabicDigits(pages)} صفحات · '
                      '${arabicDigits(adhkar)} أذكار · '
                      '${arabicDigits(wird)} وِرد',
                      textAlign: TextAlign.center,
                      style: text.bodySmall?.copyWith(color: extra.muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MiniDayPill extends StatelessWidget {
  const _MiniDayPill({
    required this.date,
    required this.active,
    required this.isToday,
  });

  final DateTime date;
  final bool active;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final AppColors extra = AppColors.of(context);
    return Semantics(
      label:
          '${arabicDigits(date.day)}/${arabicDigits(date.month)}: ${active ? 'نشط' : 'هادئ'}',
      child: Container(
        height: 30,
        decoration: BoxDecoration(
          color: active ? scheme.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: isToday
                ? extra.accent
                : active
                ? scheme.primary.withValues(alpha: 0.35)
                : scheme.outlineVariant,
            width: isToday ? 1.5 : 1,
          ),
        ),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                arabicDigits(date.day),
                maxLines: 1,
                style: text.labelMedium?.copyWith(
                  color: active ? scheme.onPrimaryContainer : extra.muted,
                  fontWeight: active || isToday
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
