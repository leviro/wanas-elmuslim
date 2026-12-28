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

/// Whole years from [born] to [today].
int ageOn(DateTime born, DateTime today) {
  final had =
      today.month > born.month ||
      (today.month == born.month && today.day >= born.day);
  return today.year - born.year - (had ? 0 : 1);
}

/// Words that only make a name with the one after them, as in «عبد الله».
const _joined = {'عبد', 'أبو', 'ابو', 'أم', 'ام', 'آل', 'ابن', 'بن'};

/// The first name in [name], for where there is little room. A very long one
/// is cut.
String shortName(String name) {
  const limit = 14;
  final words = name.trim().split(RegExp(r'\s+'));
  final first = words.length > 1 && _joined.contains(words.first)
      ? '${words[0]} ${words[1]}'
      : words.first;
  return first.runes.length > limit
      ? '${String.fromCharCodes(first.runes.take(limit))}…'
      : first;
}

extension CompanionStore on UserStore {
  Gender? get gender => Gender.values.asNameMap()[setting('gender')];

  Future<void> setGender(Gender value) => setSetting('gender', value.name);

  /// What the user chose to tell about themselves. Optional, on the phone only.
  String get name => setting('profile_name') ?? '';

  DateTime? get birthDate => DateTime.tryParse(setting('profile_birth') ?? '');

  /// An empty or null field forgets what was there.
  Future<void> saveProfile({
    required String name,
    required DateTime? birthDate,
    required Gender? gender,
  }) async {
    await setSetting('profile_name', name.trim());
    await setSetting(
      'profile_birth',
      birthDate == null ? '' : formatLocalDay(birthDate),
    );
    await setSetting('gender', gender?.name ?? '');
  }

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

  /// The first day of the excuse running now, or null.
  DateTime? get excuseStarted {
    if (gender != Gender.woman) return null;
    final open = _excuses.where((r) => r.$2 == null).firstOrNull;
    return open == null ? null : DateTime.tryParse(open.$1);
  }

  /// The day after an excuse ends she may have been pure only for part of it,
  /// so it does not break a run either.
  bool restsOn(DateTime day) =>
      excused(day) || excused(DateTime(day.year, day.month, day.day - 1));

  /// How many days hers usually last: what she set, or else the average of the
  /// last three, or a week.
  int get excuseDays {
    final chosen = int.tryParse(setting('excuse_days') ?? '');
    if (chosen != null) return chosen.clamp(3, 15);
    DateTime? day(String key) {
      final d = DateTime.tryParse(key);
      return d == null ? null : DateTime.utc(d.year, d.month, d.day);
    }

    final lengths = [
      for (final (from, to) in _excuses)
        if (to != null)
          if ((day(from), day(to)) case (final DateTime a, final DateTime b))
            b.difference(a).inDays + 1,
    ];
    if (lengths.isEmpty) return 7;
    final recent = lengths.reversed.take(3).toList();
    return (recent.reduce((a, b) => a + b) / recent.length).round().clamp(
      3,
      15,
    );
  }

  Future<void> setExcuseDays(int days) =>
      setSetting('excuse_days', '${days.clamp(3, 15)}');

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
