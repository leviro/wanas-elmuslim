library;

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../data/companion.dart';
import '../../theme/app_theme.dart';
import '../adhkar/adhkar_home_screen.dart';
import '../calendar/hijri_calendar_screen.dart';
import '../cards/greeting_cards_screen.dart';
import '../fasting/fasting_screen.dart';
import '../journey/journey_screen.dart';
import '../mosques/mosques_screen.dart';
import '../names/names_screen.dart';
import '../nawawi/nawawi_screen.dart';
import '../prayer/prayer_screen.dart';
import '../qibla/qibla_screen.dart';
import '../quran/quran_home_screen.dart';
import '../reminders/reminders_screen.dart';
import '../support/support_screen.dart';
import '../tahara/tahara_screen.dart';
import '../tasbih/tasbih_screen.dart';

class AppDestination {
  const AppDestination({
    required this.title,
    required this.icon,
    required this.warmAccent,
    required this.open,
  });

  final String title;
  final IconData icon;
  final bool warmAccent;
  final void Function(BuildContext context) open;
}

void Function(BuildContext) _screen(Widget Function() builder) =>
    (context) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => builder()));

final List<AppDestination> kAppDestinations = <AppDestination>[
  AppDestination(
    title: 'القرآن',
    icon: Icons.menu_book_rounded,
    warmAccent: false,
    open: _screen(() => const QuranHomeScreen()),
  ),
  AppDestination(
    title: 'الأذكار',
    icon: Icons.auto_awesome_rounded,
    warmAccent: true,
    open: _screen(() => const AdhkarHomeScreen()),
  ),
  AppDestination(
    title: 'السبحة',
    icon: Icons.touch_app_rounded,
    warmAccent: false,
    open: _screen(() => const TasbihScreen()),
  ),
  AppDestination(
    title: 'المواقيت',
    icon: Icons.schedule_rounded,
    warmAccent: true,
    open: _screen(() => const PrayerScreen()),
  ),
  AppDestination(
    title: 'القبلة',
    icon: Icons.explore_rounded,
    warmAccent: false,
    open: _screen(() => const QiblaScreen()),
  ),
  AppDestination(
    title: 'الصيام',
    icon: Icons.nights_stay_outlined,
    warmAccent: false,
    open: _screen(() => const FastingScreen()),
  ),
  const AppDestination(
    title: 'المساجد',
    icon: Icons.mosque_outlined,
    warmAccent: true,
    open: openMosques,
  ),
  AppDestination(
    title: 'التهاني',
    icon: Icons.card_giftcard_rounded,
    warmAccent: false,
    open: _screen(() => const GreetingCardsScreen()),
  ),
  AppDestination(
    title: 'إنجازاتي',
    icon: Icons.emoji_events_outlined,
    warmAccent: false,
    open: _screen(() => const JourneyScreen()),
  ),
  AppDestination(
    title: 'التقويم',
    icon: Icons.calendar_month_rounded,
    warmAccent: true,
    open: _screen(() => const HijriCalendarScreen()),
  ),
  AppDestination(
    title: 'الأذان',
    icon: Icons.alarm_rounded,
    warmAccent: false,
    open: _screen(() => const RemindersScreen()),
  ),
  AppDestination(
    title: 'ادعمنا',
    icon: Icons.volunteer_activism_outlined,
    warmAccent: true,
    open: _screen(() => const SupportScreen()),
  ),
  AppDestination(
    title: 'الأربعون النووية',
    icon: Icons.school_outlined,
    warmAccent: true,
    open: _screen(() => const NawawiScreen()),
  ),
  AppDestination(
    title: 'أسماء الله الحسنى',
    icon: Icons.brightness_7_outlined,
    warmAccent: false,
    open: _screen(() => const NamesScreen()),
  ),
];

final AppDestination _tahara = AppDestination(
  title: 'الطهارة',
  icon: Icons.water_drop_outlined,
  warmAccent: false,
  open: _screen(() => const TaharaScreen()),
);

List<AppDestination> destinationsFor(List<String> titles) {
  return [
    for (final title in titles)
      kAppDestinations.firstWhere((item) => item.title == title),
  ];
}

class DestinationGrid extends StatelessWidget {
  const DestinationGrid({
    super.key,
    this.destinations,
    this.includeTahara = false,
  });

  final List<AppDestination>? destinations;
  final bool includeTahara;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool large = MediaQuery.textScalerOf(context).scale(10) > 15;

    Widget tile(AppDestination item, {bool wide = false}) => TactilePress(
      pressedScale: 0.95,
      child: Semantics(
        button: true,
        child: Material(
          color: scheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.tile),
            side: BorderSide(color: scheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => item.open(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
              child: Flex(
                direction: wide ? Axis.horizontal : Axis.vertical,
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: wide ? 10 : 6,
                children: [
                  Icon(
                    item.icon,
                    size: 24,
                    color: item.warmAccent
                        ? AppColors.of(context).accent
                        : scheme.onSurface,
                  ),
                  Flexible(
                    child: Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    final user = AppScope.of(context).user;

    return ListenableBuilder(
      listenable: user,
      builder: (context, _) => LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          const double gap = 8;
          final int columns = large ? 2 : 4;

          double across(int count) =>
              (box.maxWidth - gap * (count - 1)) / count - 0.01;

          final items = [...(destinations ?? kAppDestinations)];

          if (user.gender != null) {
            if (destinations == null) {
              items.insert(items.length - 2, _tahara);
            } else if (includeTahara) {
              items.add(_tahara);
            }
          }

          if (items.isEmpty) {
            return const SizedBox.shrink();
          }

          final int head = items.length >= 2 ? items.length - 2 : 0;
          final int leftOver = head % columns;
          final int full = head - leftOver;

          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final (i, item) in items.indexed)
                SizedBox(
                  width: across(
                    items.length == 1
                        ? 1
                        : i < full
                        ? columns
                        : i < head
                        ? leftOver
                        : 2,
                  ),
                  child: tile(item, wide: i >= full && !large),
                ),
            ],
          );
        },
      ),
    );
  }
}
