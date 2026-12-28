/// One goal the app sets for each week, Saturday to Friday. Progress is read
/// from what the sebha and the mushaf already record.
library;

import '../core/dates.dart';
import 'tasbih.dart';
import 'user_store.dart';

class WeeklyChallenge {
  const WeeklyChallenge(this.title, this.target, [this.phrase]);

  final String title;
  final int target;

  /// Counted on the sebha. Null counts mushaf pages.
  final TasbihPhrase? phrase;
}

/// A juz is about twenty pages of the mushaf.
const WeeklyChallenge _juz = WeeklyChallenge('اقرأ جزءًا من القرآن', 20);

/// Taken in turn, a week each.
const List<WeeklyChallenge> kWeeklyChallenges = [
  WeeklyChallenge('ألف استغفار', 1000, TasbihPhrase.istighfar),
  _juz,
  WeeklyChallenge('ألف صلاة على النبي ﷺ', 1000, TasbihPhrase.salat),
  _juz,
  WeeklyChallenge('ألف «لا إله إلا الله»', 1000, TasbihPhrase.tahlil),
  _juz,
  WeeklyChallenge('ألف «سبحان الله»', 1000, TasbihPhrase.subhanAllah),
  _juz,
];

WeeklyChallenge challengeFor(DateTime day) {
  final start = WirdPeriod.week.start(day);
  // Counted in UTC so that a clock change cannot shorten a week.
  final days = DateTime.utc(
    start.year,
    start.month,
    start.day,
  ).difference(DateTime.utc(2026, 12, 26)).inDays;
  return kWeeklyChallenges[(days ~/ 7) % kWeeklyChallenges.length];
}

/// How much of this week's [challenge] is done by [day].
Future<int> challengeProgress(
  UserStore user,
  WeeklyChallenge challenge,
  DateTime day,
) {
  final from = WirdPeriod.week.start(day);
  final phrase = challenge.phrase;
  return phrase == null
      ? user.pagesReadBetween(from, day)
      : user.dhikrSum(phrase.id, from, day);
}
