/// What the user has done so far, counted from what the app already keeps.
/// Private and encouraging: nothing is compared with anyone.
library;

import 'package:material_ui/material_ui.dart';

import '../../data/app_settings.dart';
import '../../data/companion.dart';
import '../../data/fasting.dart';
import '../../data/user_store.dart';
import '../../data/weekly_challenge.dart';
import '../nawawi/memorize.dart';

class Achievement {
  const Achievement({
    required this.title,
    required this.value,
    required this.levels,
    this.unit = '',
    this.icon = Icons.star_rounded,
  });

  final String title;
  final int value;

  /// Ascending steps, each one moves the achievement up a level.
  final List<int> levels;

  /// What [value] counts, for messages such as "بقي ٣ أيام".
  final String unit;

  final IconData icon;

  /// How many steps were reached.
  int get stars => levels.where((step) => value >= step).length;

  /// The step being worked towards, null past the last.
  int? get next => levels.where((step) => value < step).firstOrNull;

  /// The level shown to the user. Level 1 is where every achievement starts;
  /// each completed step moves it one level up.
  int get level => stars + 1;

  /// How far along the current level, from 0 to 1.
  double get levelProgress {
    final int? target = next;
    if (target == null) return 1;
    final int previous = stars == 0 ? 0 : levels[stars - 1];
    final int span = target - previous;
    if (span <= 0) return 0;
    return ((value - previous) / span).clamp(0.0, 1.0);
  }
}

/// A week whose challenge was met.
typedef WonWeek = ({WeeklyChallenge challenge, DateTime start, int done});

/// The first week the app set a challenge, a Saturday.
final DateTime _firstWeek = DateTime(2026, 12, 26);

/// Weeks whose challenge was met, the latest first.
Future<List<WonWeek>> wonWeeks(UserStore user, DateTime today) async {
  final won = <WonWeek>[];
  for (
    var start = _firstWeek;
    !start.isAfter(today);
    start = DateTime(start.year, start.month, start.day + 7)
  ) {
    final challenge = challengeFor(start);
    final end = DateTime(start.year, start.month, start.day + 6);
    final done = await challengeProgress(
      user,
      challenge,
      end.isAfter(today) ? today : end,
    );
    if (done >= challenge.target) {
      won.add((challenge: challenge, start: start, done: done));
    }
  }
  return won.reversed.toList();
}

Future<List<Achievement>> achievements(
  UserStore user,
  DateTime today, {
  required int weeksWon,
}) async {
  final history = await user.checkHistory(
    DateTime(today.year - 1, today.month, today.day),
  );
  final List<JourneyDay> journeyDays = await user.journey(DateTime(2000));
  final int adhkarDays = journeyDays.where((d) => d.adhkar > 0).length;
  final int adhkarTotal = journeyDays.fold(0, (int sum, d) => sum + d.adhkar);
  final int readingDays = journeyDays.where((d) => d.pages > 0).length;
  final int wirdSteps = journeyDays.fold(0, (int sum, d) => sum + d.wird);
  // A day with both counts once.
  final int adhkarRoutineDays = history.values
      .where(
        (done) =>
            done.contains('adhkar:morning') || done.contains('adhkar:evening'),
      )
      .length;

  return [
    Achievement(
      title: 'أيام متتالية على فرائضك',
      value: obligationStreak(
        history: history,
        excused: user.restsOn,
        today: today,
      ),
      levels: const [3, 7, 14, 30, 60, 100, 200, 365],
      unit: 'أيام',
      icon: Icons.local_fire_department_rounded,
    ),
    Achievement(
      title: 'أيام دوّنت فيها',
      value: history.length,
      levels: const [1, 7, 14, 30, 60, 120, 240, 365],
      unit: 'أيام',
      icon: Icons.event_available_rounded,
    ),
    Achievement(
      title: 'تحديات أسبوعية أتممتها',
      value: weeksWon,
      levels: const [1, 2, 4, 8, 12, 26, 52, 104],
      unit: 'تحديات',
      icon: Icons.emoji_events_rounded,
    ),
    Achievement(
      title: 'صلوات في المسجد',
      value: await user.mosquePrayers(DateTime(2000)),
      levels: const [1, 5, 10, 25, 50, 100, 250, 500],
      unit: 'صلوات',
      icon: Icons.mosque_rounded,
    ),
    Achievement(
      title: 'تسبيحات على السبحة',
      value: await user.sebhaTotal(),
      levels: const [50, 100, 500, 1000, 5000, 10000, 50000, 100000],
      unit: 'تسبيحات',
      icon: Icons.touch_app_rounded,
    ),
    Achievement(
      title: 'أذكار عدّدتها',
      value: adhkarTotal,
      levels: const [100, 500, 1000, 5000, 10000, 25000, 50000, 100000],
      unit: 'أذكار',
      icon: Icons.auto_awesome_rounded,
    ),
    Achievement(
      title: 'أيام فيها أذكار',
      value: adhkarDays,
      levels: const [1, 7, 14, 30, 60, 120, 240, 365],
      unit: 'أيام',
      icon: Icons.spa_rounded,
    ),
    Achievement(
      title: 'أيام أذكار الصباح والمساء',
      value: adhkarRoutineDays,
      levels: const [1, 3, 7, 14, 30, 60, 120, 180],
      unit: 'أيام',
      icon: Icons.wb_twilight_rounded,
    ),
    Achievement(
      title: 'صفحات مختلفة من المصحف',
      value: await user.pagesReadBetween(DateTime(2000), today),
      levels: const [10, 20, 50, 100, 200, 300, 450, 604],
      unit: 'صفحات',
      icon: Icons.menu_book_rounded,
    ),
    Achievement(
      title: 'أيام قرأت فيها',
      value: readingDays,
      levels: const [1, 7, 14, 30, 60, 120, 240, 365],
      unit: 'أيام',
      icon: Icons.auto_stories_rounded,
    ),
    Achievement(
      title: 'مرات تقدّم وردك',
      value: wirdSteps,
      levels: const [1, 5, 15, 30, 60, 120, 250, 500],
      unit: 'مرات',
      icon: Icons.track_changes_rounded,
    ),
    Achievement(
      title: 'أحاديث حفظتها من الأربعين',
      value: decodeProgress(
        user.setting(kNawawiSettingKey),
      ).values.where((p) => p.memorised).length,
      levels: const [1, 5, 10, 15, 20, 25, 30, 42],
      unit: 'أحاديث',
      icon: Icons.school_rounded,
    ),
    Achievement(
      title: 'أيام صمتها هذا العام',
      value: fastedThisYear(history, today, offset: user.hijriOffset),
      levels: const [1, 3, 5, 10, 15, 20, 30, 70],
      unit: 'أيام',
      icon: Icons.nights_stay_rounded,
    ),
  ];
}
