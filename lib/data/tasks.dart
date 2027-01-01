/// The tasks the user chose for their day.
library;

import 'dart:convert';

import '../core/dates.dart';
import 'prayer/prayer_kind.dart';
import 'user_store.dart';

enum TaskKind {
  morningAdhkar,
  eveningAdhkar,
  sleepAdhkar,
  afterPrayerAdhkar,

  /// Any other adhkar section.
  adhkar,

  /// Ticking off a prayer as prayed.
  prayer,

  /// Reading a number of mushaf pages; ticks itself.
  quran,

  /// Reaching a count on the tasbih; ticks itself.
  tasbih,

  /// One hadith of al-Nawawi's Forty at a time, [TaskDef.target] days each.
  nawawi,

  /// The user's own words.
  custom;

  /// Left out on the days a woman is excused from prayer.
  bool get ofPrayer => this == prayer || this == afterPrayerAdhkar;
}

const Set<int> kEveryDay = {1, 2, 3, 4, 5, 6, 7};

/// The hadiths in al-Nawawi's Forty, which holds two more than its name.
const int kFortyCount = 42;

class TaskDef {
  const TaskDef(
    this.kind, {
    this.prayer,
    this.category,
    this.number = 0,
    this.target = 0,
    this.title = '',
    this.weekdays = kEveryDay,
    this.since = '',
  });

  final TaskKind kind;

  /// For [TaskKind.afterPrayerAdhkar] and [TaskKind.prayer].
  final PrayerKind? prayer;

  /// For [TaskKind.adhkar]: the section's id.
  final int? category;

  /// Tells custom tasks apart. For [TaskKind.nawawi], the hadiths passed
  /// before [since].
  final int number;

  /// Pages for [TaskKind.quran], count for [TaskKind.tasbih], days a hadith
  /// stays for [TaskKind.nawawi].
  final int target;

  /// The section's title as stored, or the user's words for a custom task.
  final String title;

  /// `DateTime.weekday` values it appears on.
  final Set<int> weekdays;

  /// The day, `yyyy-mm-dd`, the current pace of [TaskKind.nawawi] started.
  final String since;

  /// The five prayers and the morning and evening adhkar stay on the list
  /// every day.
  bool get mandatory =>
      kind == TaskKind.prayer ||
      kind == TaskKind.morningAdhkar ||
      kind == TaskKind.eveningAdhkar;

  /// The other adhkar: not obliged, and encouraged.
  bool get recommended =>
      kind == TaskKind.afterPrayerAdhkar ||
      kind == TaskKind.sleepAdhkar ||
      kind == TaskKind.adhkar;

  /// Stable, because the history of ticks is kept under it.
  String get id => switch (kind) {
    TaskKind.morningAdhkar => 'adhkar:morning',
    TaskKind.eveningAdhkar => 'adhkar:evening',
    TaskKind.sleepAdhkar => 'adhkar:sleep',
    TaskKind.afterPrayerAdhkar => 'after:${prayer!.name}',
    TaskKind.adhkar => 'adhkar:cat:$category',
    TaskKind.prayer => 'prayer:${prayer!.name}',
    TaskKind.quran => 'quran',
    TaskKind.tasbih => 'tasbih',
    TaskKind.nawawi => 'nawawi',
    TaskKind.custom => 'task:$number',
  };

  /// What the list shows.
  String get label => switch (kind) {
    TaskKind.morningAdhkar => 'أذكار الصباح',
    TaskKind.eveningAdhkar => 'أذكار المساء',
    TaskKind.sleepAdhkar => 'أذكار النوم',
    TaskKind.afterPrayerAdhkar => 'أذكار بعد ${prayer!.arabicName}',
    TaskKind.prayer => 'صلاة ${prayer!.arabicName}',
    TaskKind.quran => 'ورد القرآن: ${arabicDigits(target)} ${_pages(target)}',
    TaskKind.tasbih => 'السبحة: ${arabicDigits(target)}',
    TaskKind.nawawi => 'حديث من الأربعين النووية',
    TaskKind.adhkar || TaskKind.custom => title,
  };

  static String _pages(int n) => n >= 3 && n <= 10 ? 'صفحات' : 'صفحة';

  TaskDef copyWith({
    int? number,
    int? target,
    String? title,
    Set<int>? weekdays,
    String? since,
  }) => TaskDef(
    kind,
    prayer: prayer,
    category: category,
    number: number ?? this.number,
    target: target ?? this.target,
    title: title ?? this.title,
    weekdays: weekdays ?? this.weekdays,
    since: since ?? this.since,
  );

  Map<String, Object> toJson() => {
    'kind': kind.name,
    'prayer': ?prayer?.name,
    'category': ?category,
    if (number != 0) 'number': number,
    if (target != 0) 'target': target,
    if (title.isNotEmpty) 'title': title,
    if (weekdays.length != 7) 'weekdays': weekdays.toList()..sort(),
    if (since.isNotEmpty) 'since': since,
  };

  /// Null for anything this version cannot show.
  static TaskDef? fromJson(Object? j) {
    if (j is! Map<String, Object?>) return null;
    final kind = TaskKind.values.asNameMap()[j['kind']];
    if (kind == null) return null;
    final def = TaskDef(
      kind,
      prayer: PrayerKind.values.asNameMap()[j['prayer']],
      category: j['category'] as int?,
      number: j['number'] as int? ?? 0,
      target: j['target'] as int? ?? 0,
      title: j['title'] as String? ?? '',
      weekdays: {...(j['weekdays'] as List?)?.cast<int>() ?? kEveryDay},
      since: j['since'] as String? ?? '',
    );
    final needsPrayer =
        kind == TaskKind.afterPrayerAdhkar || kind == TaskKind.prayer;
    if (needsPrayer && def.prayer == null) return null;
    if (kind == TaskKind.adhkar && def.category == null) return null;
    if (kind == TaskKind.nawawi && def.target < 1) return null;
    return def;
  }
}

/// What every list holds, in the order of the day.
const List<TaskDef> kMandatoryTasks = [
  TaskDef(TaskKind.prayer, prayer: PrayerKind.fajr),
  TaskDef(TaskKind.morningAdhkar),
  TaskDef(TaskKind.prayer, prayer: PrayerKind.dhuhr),
  TaskDef(TaskKind.prayer, prayer: PrayerKind.asr),
  TaskDef(TaskKind.prayer, prayer: PrayerKind.maghrib),
  TaskDef(TaskKind.eveningAdhkar),
  TaskDef(TaskKind.prayer, prayer: PrayerKind.isha),
];

/// The list before the user changes anything.
const List<TaskDef> kDefaultTasks = [
  TaskDef(TaskKind.prayer, prayer: PrayerKind.fajr),
  TaskDef(TaskKind.afterPrayerAdhkar, prayer: PrayerKind.fajr),
  TaskDef(TaskKind.morningAdhkar),
  TaskDef(TaskKind.prayer, prayer: PrayerKind.dhuhr),
  TaskDef(TaskKind.afterPrayerAdhkar, prayer: PrayerKind.dhuhr),
  TaskDef(TaskKind.prayer, prayer: PrayerKind.asr),
  TaskDef(TaskKind.afterPrayerAdhkar, prayer: PrayerKind.asr),
  TaskDef(TaskKind.prayer, prayer: PrayerKind.maghrib),
  TaskDef(TaskKind.afterPrayerAdhkar, prayer: PrayerKind.maghrib),
  TaskDef(TaskKind.eveningAdhkar),
  TaskDef(TaskKind.prayer, prayer: PrayerKind.isha),
  TaskDef(TaskKind.afterPrayerAdhkar, prayer: PrayerKind.isha),
  TaskDef(TaskKind.sleepAdhkar),
];

/// [chosen] with every obligation on it, on every day. A list that lacks any
/// gets them all at the top, in the order of the day.
List<TaskDef> withMandatory(List<TaskDef> chosen) {
  final ids = {for (final t in chosen) t.id};
  final complete = kMandatoryTasks.every((t) => ids.contains(t.id));
  return [
    if (!complete) ...kMandatoryTasks,
    for (final t in chosen)
      if (!t.mandatory) t else if (complete) t.copyWith(weekdays: kEveryDay),
  ];
}

extension TaskStore on UserStore {
  /// True once the user has chosen their own tasks.
  bool get tasksChosen => setting('tasks') != null;

  List<TaskDef> get tasks => withMandatory(_chosenTasks);

  List<TaskDef> get _chosenTasks {
    final raw = setting('tasks');
    if (raw == null) return kDefaultTasks;
    try {
      return [for (final j in jsonDecode(raw) as List) ?TaskDef.fromJson(j)];
    } on FormatException {
      return kDefaultTasks;
    } on TypeError {
      return kDefaultTasks;
    }
  }

  /// The hadith of the Forty [task] is on at [day], from 1. It moves on after
  /// [TaskDef.target] days ticked, and starts over after the last.
  Future<int> nawawiHadith(TaskDef task, DateTime day) async {
    final ticked = await checkedDays(task.id, from: task.since, before: day);
    return (task.number + ticked ~/ task.target) % kFortyCount + 1;
  }

  /// [nawawiHadith] for the list's own task, or null when it has none.
  Future<int?> dueNawawi(DateTime day) async {
    for (final task in tasks) {
      if (task.kind == TaskKind.nawawi) return nawawiHadith(task, day);
    }
    return null;
  }

  /// The number for a new custom task. A deleted task's number is not given
  /// again once ticked, since its ticks are still kept under it.
  Future<int> nextCustomTaskNumber() async {
    var last = 0;
    final ids = [for (final t in tasks) t.id, ...await checkedIds('task:')];
    for (final id in ids) {
      if (!id.startsWith('task:')) continue;
      final number = int.tryParse(id.substring('task:'.length)) ?? 0;
      if (number > last) last = number;
    }
    return last + 1;
  }

  Future<void> setTasks(List<TaskDef> value) =>
      setSetting('tasks', jsonEncode([for (final t in value) t.toJson()]));
}
