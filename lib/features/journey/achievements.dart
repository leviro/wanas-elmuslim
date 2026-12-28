/// What the user has done so far, counted from what the app already keeps.
/// Private and encouraging: nothing is compared with anyone.
library;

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
  });

  final String title;
  final int value;

  /// Ascending steps, each worth a star.
  final List<int> levels;

  int get stars => levels.where((step) => value >= step).length;

  /// The step being worked towards, null past the last.
  int? get next => levels.where((step) => value < step).firstOrNull;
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
  return [
    Achievement(
      title: 'أيام متتالية على فرائضك',
      value: obligationStreak(
        history: history,
        excused: user.restsOn,
        today: today,
      ),
      levels: const [3, 7, 30, 100, 365],
    ),
    Achievement(
      title: 'تحديات أسبوعية أتممتها',
      value: weeksWon,
      levels: const [1, 4, 12, 26, 52],
    ),
    Achievement(
      title: 'تسبيحات على السبحة',
      value: await user.sebhaTotal(),
      levels: const [100, 1000, 10000, 100000],
    ),
    Achievement(
      title: 'صفحات مختلفة من المصحف',
      value: await user.pagesReadBetween(DateTime(2000), today),
      levels: const [20, 100, 300, 604],
    ),
    Achievement(
      title: 'أحاديث حفظتها من الأربعين',
      value: decodeProgress(
        user.setting(kNawawiSettingKey),
      ).values.where((p) => p.memorised).length,
      levels: const [1, 10, 20, 42],
    ),
    Achievement(
      title: 'أيام صمتها هذا العام',
      value: fastedThisYear(history, today, offset: user.hijriOffset),
      levels: const [3, 10, 30, 70],
    ),
  ];
}
