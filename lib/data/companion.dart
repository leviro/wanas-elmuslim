/// Following up with the person: whether and where they prayed, what got in the
/// way, and how long they have kept their obligations. The advice is the app's
/// own wording; ahadith come from the content database.
library;

import 'dart:convert';

import '../core/dates.dart';
import 'tasks.dart';
import 'user_store.dart';

/// Asked once, and kept on the phone only. It decides whether the app follows
/// praying in the mosque, or offers a pause for the days of excuse.
enum Gender { man, woman }

/// How long after the adhan the app asks about a prayer not ticked.
const int kAskAfterMinutes = 20;

/// Where a prayer was prayed.
enum PrayedAt { mosque, home }

/// What got in the way, and something to try next time.
enum Obstacle {
  asleep('النوم', 'فعّل تنبيه ما قبل الأذان، وضع هاتفك بعيدًا عن السرير.'),
  busy(
    'الانشغال',
    'اجعل الصلاة موعدًا ثابتًا في يومك، وفعّل تنبيهًا قبلها بربع ساعة.',
  ),
  forgot('النسيان', 'فعّل تنبيه الإقامة ليذكّرك إن فاتك الأذان.'),
  tired('التعب أو المرض', 'شفاك الله وعافاك. صلِّ على قدر استطاعتك.'),
  lazy('الكسل', 'قم وتوضأ الآن فقط، فأول خطوة أصعبها.'),
  far('بُعد المسجد', 'اخرج مع الأذان، واتفق مع صاحبٍ يصلي معك.');

  const Obstacle(this.label, this.advice);

  final String label;
  final String advice;

  /// Whether a phone reminder can help with it.
  bool get helpedByAlerts => this == asleep || this == busy || this == forgot;
}

typedef PrayerAnswer = ({PrayedAt? at, Obstacle? obstacle});

extension CompanionStore on UserStore {
  Gender? get gender => Gender.values.asNameMap()[setting('gender')];

  Future<void> setGender(Gender value) => setSetting('gender', value.name);

  /// The days of excuse, as `[from, to]` day keys; `to` is null while it lasts.
  List<(String, String?)> get _excuses {
    try {
      return [
        for (final r in jsonDecode(setting('excuses') ?? '[]') as List)
          ((r as List)[0] as String, r[1] as String?),
      ];
    } on FormatException {
      return const [];
    } on TypeError {
      return const [];
    } on RangeError {
      return const [];
    }
  }

  /// Whether no prayer is asked of her on [day].
  bool excused(DateTime day) {
    if (gender != Gender.woman) return false;
    final key = formatLocalDay(day);
    return _excuses.any(
      (r) =>
          r.$1.compareTo(key) <= 0 &&
          (r.$2 == null || key.compareTo(r.$2!) <= 0),
    );
  }

  /// Starts an excuse today, or ends it so that today counts again.
  Future<void> setExcused(bool on, DateTime now) {
    final today = formatLocalDay(now);
    final yesterday = formatLocalDay(
      DateTime(now.year, now.month, now.day - 1),
    );
    final ranges = [
      for (final (from, to) in _excuses)
        if (to != null)
          [from, to]
        else if (!on && from.compareTo(yesterday) <= 0)
          [from, yesterday],
      if (on)
        [_excuses.where((r) => r.$2 == null).firstOrNull?.$1 ?? today, null],
    ];
    return setSetting('excuses', jsonEncode(ranges));
  }

  Future<PrayerAnswer> answer(DateTime day, String prayer) async {
    final row = await prayerAnswer(day, prayer);
    return (
      at: PrayedAt.values.asNameMap()[row?.$1],
      obstacle: Obstacle.values.asNameMap()[row?.$2],
    );
  }

  Future<void> saveAnswer(
    DateTime day,
    String prayer, {
    PrayedAt? at,
    Obstacle? obstacle,
  }) => setPrayerAnswer(day, prayer, at?.name, obstacle?.name);
}

/// Days in a row, up to today, with every obligation ticked. A day still open
/// does not break the run; excused days ask for the adhkar only.
int obligationStreak({
  required Map<String, Set<String>> history,
  required bool Function(DateTime day) excused,
  required DateTime today,
}) {
  bool kept(DateTime day) {
    final done = history[formatLocalDay(day)] ?? const <String>{};
    final resting = excused(day);
    return kMandatoryTasks
        .where((t) => !(resting && t.kind == TaskKind.prayer))
        .every((t) => done.contains(t.id));
  }

  var streak = kept(today) ? 1 : 0;
  for (var i = 1; i <= history.length; i++) {
    if (!kept(DateTime(today.year, today.month, today.day - i))) break;
    streak++;
  }
  return streak;
}
