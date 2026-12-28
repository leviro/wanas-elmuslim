/// Every section of the app, one tap from the home screen.
library;

import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import '../adhkar/adhkar_home_screen.dart';
import '../calendar/hijri_calendar_screen.dart';
import '../journey/journey_screen.dart';
import '../prayer/prayer_screen.dart';
import '../qibla/qibla_screen.dart';
import '../quran/quran_home_screen.dart';
import '../reminders/reminders_screen.dart';
import '../support/support_screen.dart';
import '../tasbih/tasbih_screen.dart';

class AppDestination {
  const AppDestination({
    required this.title,
    required this.icon,
    required this.warmAccent,
    required this.builder,
  });

  final String title;
  final IconData icon;
  final bool warmAccent;
  final Widget Function() builder;
}

final List<AppDestination> kAppDestinations = <AppDestination>[
  AppDestination(
    title: 'القرآن',
    icon: Icons.menu_book_rounded,
    warmAccent: false,
    builder: () => const QuranHomeScreen(),
  ),
  AppDestination(
    title: 'الأذكار',
    icon: Icons.auto_awesome_rounded,
    warmAccent: true,
    builder: () => const AdhkarHomeScreen(),
  ),
  AppDestination(
    title: 'السبحة',
    icon: Icons.touch_app_rounded,
    warmAccent: false,
    builder: () => const TasbihScreen(),
  ),
  AppDestination(
    title: 'المواقيت',
    icon: Icons.schedule_rounded,
    warmAccent: true,
    builder: () => const PrayerScreen(),
  ),
  AppDestination(
    title: 'القبلة',
    icon: Icons.explore_rounded,
    warmAccent: false,
    builder: () => const QiblaScreen(),
  ),
  AppDestination(
    title: 'طريقي',
    icon: Icons.route_rounded,
    warmAccent: false,
    builder: () => const JourneyScreen(),
  ),
  AppDestination(
    title: 'التقويم',
    icon: Icons.calendar_month_rounded,
    warmAccent: true,
    builder: () => const HijriCalendarScreen(),
  ),
  AppDestination(
    title: 'الأذان',
    icon: Icons.alarm_rounded,
    warmAccent: false,
    builder: () => const RemindersScreen(),
  ),
  AppDestination(
    title: 'ادعمنا',
    icon: Icons.volunteer_activism_outlined,
    warmAccent: true,
    builder: () => const SupportScreen(),
  ),
];

/// Three to a row, two when the text is very large.
class DestinationGrid extends StatelessWidget {
  const DestinationGrid({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool large = MediaQuery.textScalerOf(context).scale(10) > 15;

    Widget tile(AppDestination item) => TactilePress(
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
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => item.builder())),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    item.icon,
                    size: 24,
                    color: item.warmAccent
                        ? AppColors.of(context).accent
                        : scheme.onSurface,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        const double gap = 8;
        final int columns = large ? 2 : 3;
        final double width = (box.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final AppDestination item in kAppDestinations)
              SizedBox(width: width, child: tile(item)),
          ],
        );
      },
    );
  }
}
