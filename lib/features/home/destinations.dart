/// Every section of the app and how to open it.
library;

import 'package:material_ui/material_ui.dart';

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

  /// Goes there from the screen that lists it.
  final void Function(BuildContext context) open;
}

/// Opens a screen of the app.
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
