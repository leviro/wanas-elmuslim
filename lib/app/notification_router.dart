/// Opens the screen a link points at. Notifications, home screen widgets,
/// launcher shortcuts and web links (see web_link.dart) all speak this form.
library;

import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../features/adhkar/adhkar_category_screen.dart';
import '../features/adhkar/adhkar_home_screen.dart';
import '../features/calendar/hijri_calendar_screen.dart';
import '../features/companion/follow_up_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/prayer/prayer_screen.dart';
import '../features/quran/open_mushaf.dart';
import '../features/quran/quran_home_screen.dart';
import '../features/fasting/fasting_screen.dart';
import '../features/nawawi/hadith_screen.dart';
import '../features/nawawi/nawawi_screen.dart';
import '../features/tahara/tahara_screen.dart';
import '../features/tasbih/tasbih_screen.dart';
import '../features/tasks/task_history_screen.dart';
import '../features/wird/wird_detail_screen.dart';
import '../data/app_settings.dart';
import '../data/daily.dart';
import '../data/prayer/prayer_calculator.dart';
import '../data/quran_repository.dart';
import '../data/reminders/reminder_settings.dart';
import 'app_scope.dart';

/// [link] is `prayer`, `quran`, `quran:resume`, `quran:<surah>`,
/// `quran:<surah>:<ayah>`, `quran:page:<page>`, `adhkar`, `adhkar:<seed or id>`,
/// `tasbih`, `tasks`, `calendar`, `fasting`, `notifications`, `wird:<id>`,
/// `nawawi`, `nawawi:<number>`, `tahara` or
/// `followup:<prayer>:<yyyy-MM-dd>`. Anything else only opens the app.
Future<void> openLink(NavigatorState navigator, String link) async {
  final [kind, ...rest] = link.split(':');
  final value = rest.join(':');
  final scope = AppScope.of(navigator.context);
  Widget? screen;
  switch (kind) {
    case 'prayer':
      screen = const PrayerScreen();
    case 'quran' when value == 'resume':
      final last = await scope.user.lastRead();
      final page = last == null ? 1 : await scope.quran.pageOf(last);
      if (!navigator.mounted) return;
      await openMushaf(navigator.context, page: page, highlight: last);
      return;
    case 'quran' when value.isEmpty:
      screen = const QuranHomeScreen();
    case 'quran':
      final target = await _place(scope.quran, rest);
      if (target == null || !navigator.mounted) return;
      await openMushaf(
        navigator.context,
        page: target.page,
        highlight: target.ayah,
      );
      return;
    case 'adhkar' when value.isEmpty:
      screen = const AdhkarHomeScreen();
    case 'adhkar':
      // Links made before morning and evening were two sets.
      final wanted = value != 'morning_evening'
          ? value
          : scope.clock().hour < 12
          ? 'morning'
          : 'evening';
      final categories = await scope.adhkar.categories();
      final category = categories
          .where((c) => c.seed == wanted || '${c.id}' == wanted)
          .firstOrNull;
      if (category != null) {
        screen = AdhkarCategoryScreen(category: category);
      }
    case 'tasbih':
      screen = const TasbihScreen();
    case 'fasting':
      screen = const FastingScreen();
    case 'tahara':
      screen = const TaharaScreen();
    case 'tasks':
      screen = const TaskHistoryScreen();
    case 'followup':
      screen = _followUp(
        rest,
        logicalDay(scope.user.prayerConfig, scope.clock()),
      );
    case 'calendar':
      screen = const HijriCalendarScreen();
    case 'notifications':
      screen = const NotificationsScreen();
    case 'wird':
      final id = int.tryParse(value);
      if (id != null) screen = WirdDetailScreen(id: id);
    case 'nawawi':
      final number = int.tryParse(value);
      final forty = await scope.adhkar.forty();
      screen = number == null || number < 1 || number > forty.length
          ? const NawawiScreen()
          : HadithScreen(hadith: forty[number - 1]);
    case 'daily' when value == 'ayah':
      final today = logicalDay(scope.user.prayerConfig, scope.clock());
      final ref = ayahOfDay(today);
      final page = await scope.quran.pageOf(ref);
      if (!navigator.mounted) return;
      await openMushaf(navigator.context, page: page, highlight: ref);
      return;
    case 'daily' when value == 'dhikr':
      final today = logicalDay(scope.user.prayerConfig, scope.clock());
      final daily = await dhikrOfDay(scope.adhkar, today);
      if (!navigator.mounted) return;
      screen = AdhkarCategoryScreen(
        category: daily.category,
        initialItemId: daily.dhikr.id,
        markDailyDhikr: true,
      );
  }
  if (screen == null || !navigator.mounted) return;
  await navigator.push(MaterialPageRoute<void>(builder: (_) => screen!));
}

/// Where `page:<n>`, `<surah>` or `<surah>:<ayah>` is in the mushaf, or null
/// when the mushaf has no such place.
Future<({int page, AyahRef? ayah})?> _place(
  QuranRepository quran,
  List<String> parts,
) async {
  if (parts case ['page', final text]) {
    final page = int.tryParse(text);
    return page != null && page >= 1 && page <= kMushafPageCount
        ? (page: page, ayah: null)
        : null;
  }
  final numbers = parts.map(int.tryParse).toList();
  if (numbers.isEmpty || numbers.length > 2) return null;
  final surah = (await quran.surahs())
      .where((s) => s.number == numbers.first)
      .firstOrNull;
  if (surah == null) return null;
  if (numbers.length == 1) return (page: surah.startPage, ayah: null);
  final ayah = numbers.last;
  if (ayah == null || ayah < 1 || ayah > surah.ayahCount) return null;
  final ref = AyahRef(surah.number, ayah);
  return (page: await quran.pageOf(ref), ayah: ref);
}

/// The question about a prayer of today or yesterday; older ones are past
/// asking.
Widget? _followUp(List<String> parts, DateTime now) {
  if (parts case [final name, final text]) {
    final prayer = kAdhanPrayers.where((k) => k.name == name).firstOrNull;
    final day = DateTime.tryParse(text);
    if (prayer == null || day == null) return null;
    final age = calendarDaysBetween(day, now);
    if (age < 0 || age > 1) return null;
    return FollowUpScreen(prayer: prayer, day: day);
  }
  return null;
}
