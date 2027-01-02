/// The day's to-do list: the tasks the user chose, then their wirds and their
/// own reminders. Ids are stored in the `checks` table per day.
library;

import '../core/dates.dart';
import 'app_settings.dart';
import 'prayer/prayer_calculator.dart';
import 'prayer/prayer_config.dart';
import 'prayer/prayer_kind.dart';
import 'reminders/reminder_settings.dart';
import 'tasbih.dart';
import 'tasks.dart';
import 'user_store.dart';

class ChecklistItem {
  const ChecklistItem({
    required this.id,
    required this.title,
    this.seed,
    this.categoryId,
    this.wirdId,
    this.link,
    this.task,
  });

  final String id;
  final String title;

  /// Adhkar category to open, by its seed or its id.
  final String? seed;
  final int? categoryId;

  /// Wird to open.
  final int? wirdId;

  /// Screen to open, in the form `openLink` reads.
  final String? link;

  /// The chosen task behind this row, when it is one.
  final TaskDef? task;
}

/// Ticked from the home card or checklist once the ayah of the day is read.
const String kDailyAyahCheck = 'daily_ayah';

/// Ticked from the home card, checklist, or adhkar counter once the dhikr of
/// the day is read.
const String kDailyDhikrCheck = 'daily_dhikr';

/// The daily ayah and dhikr rows kept on every day's checklist.
const List<ChecklistItem> kDailyChecklistItems = <ChecklistItem>[
  ChecklistItem(id: kDailyAyahCheck, title: 'آية اليوم', link: 'daily:ayah'),
  ChecklistItem(id: kDailyDhikrCheck, title: 'ذكر اليوم', link: 'daily:dhikr'),
];

/// The prayer [itemId] is gated on, or null if it has no start-time gate.
///
/// Prayers (`prayer:<name>`) and after-prayer adhkar (`after:<name>`) cannot
/// be marked before that prayer's time on the logical day.
PrayerKind? gatedPrayerForItem(String itemId) {
  final String name;
  if (itemId.startsWith('prayer:')) {
    name = itemId.substring('prayer:'.length);
  } else if (itemId.startsWith('after:')) {
    name = itemId.substring('after:'.length);
  } else {
    return null;
  }
  final PrayerKind? kind = PrayerKind.values.asNameMap()[name];
  return kind == PrayerKind.sunrise ? null : kind;
}

/// The instant [itemId] becomes available on [prayerDay], or null if it can be
/// marked at any time of the day.
DateTime? taskAvailableAtForDay(String itemId, PrayerDay prayerDay) {
  final PrayerKind? prayer = gatedPrayerForItem(itemId);
  return prayer == null ? null : prayerDay.times[prayer];
}

/// The instant [itemId] becomes available on logical [day], or null if it can
/// be marked at any time of the day.
DateTime? taskAvailableAt(String itemId, PrayerConfig config, DateTime day) {
  final PrayerKind? prayer = gatedPrayerForItem(itemId);
  if (prayer == null) return null;
  return prayerDayFor(config, day).times[prayer];
}

/// Whether [itemId] can be toggled on [prayerDay] at [now].
bool isTaskAvailableForDay(String itemId, PrayerDay prayerDay, DateTime now) {
  final DateTime? at = taskAvailableAtForDay(itemId, prayerDay);
  return at == null || !at.isAfter(now);
}

/// Whether [itemId] can be toggled on logical [day] at [now].
bool isTaskAvailable(
  String itemId,
  PrayerConfig config,
  DateTime day,
  DateTime now,
) {
  final PrayerKind? prayer = gatedPrayerForItem(itemId);
  if (prayer == null) return true;
  return hasPrayerStarted(config, prayer, day, now);
}

/// Sets [itemId] on logical [day] only when it is available at [now].
/// Returns true if the write took place, false when the task is still locked.
Future<bool> setTaskChecked(
  UserStore user,
  String itemId,
  DateTime day,
  bool on,
  DateTime now,
) async {
  if (!isTaskAvailable(itemId, user.prayerConfig, day, now)) return false;
  await user.setChecked(itemId, day, on);
  return true;
}

/// In the order the user keeps them.
List<ChecklistItem> dailyChecklist({
  required List<Wird> wirds,
  required ReminderSettings reminders,
  required DateTime day,
  List<TaskDef> tasks = kDefaultTasks,
  bool excused = false,
  int? nawawi,
}) => [
  for (final task in tasks)
    if (task.weekdays.contains(day.weekday) && !(excused && task.kind.ofPrayer))
      ChecklistItem(
        id: task.id,
        title: task.kind == TaskKind.nawawi && nawawi != null
            ? 'الأربعون النووية: الحديث ${arabicDigits(nawawi)}'
            : task.label,
        task: task,
        seed: switch (task.kind) {
          TaskKind.morningAdhkar => 'morning',
          TaskKind.eveningAdhkar => 'evening',
          TaskKind.sleepAdhkar => 'before_sleep',
          TaskKind.afterPrayerAdhkar => 'after_prayer',
          _ => null,
        },
        categoryId: task.category,
        link: switch (task.kind) {
          TaskKind.quran => 'quran:resume',
          TaskKind.tasbih => 'tasbih',
          TaskKind.prayer => 'prayer',
          TaskKind.nawawi => nawawi == null ? null : 'nawawi:$nawawi',
          _ => null,
        },
      ),
  for (final wird in wirds)
    ChecklistItem(id: 'wird:${wird.id}', title: wird.label, wirdId: wird.id),
  for (final r in reminders.custom)
    // A reminder for a wird is already on the list as that wird.
    if (r.on && r.wirdId == null && r.weekdays.contains(day.weekday))
      ChecklistItem(id: 'custom:${r.id}', title: r.title),
  ...kDailyChecklistItems,
];

/// The ids of [items] that are done on [day]: ticked, a wird that reached its
/// goal, or a task the app can see for itself. Those last are written down, so
/// the history and the home screen widget know them too.
Future<Set<String>> doneTasks(
  UserStore user,
  List<ChecklistItem> items,
  List<Wird> wirds,
  DateTime day,
) async {
  final checked = await user.checkedItems(day);
  final done = {
    ...checked,
    for (final w in wirds)
      if (w.target case final target? when w.done >= target) 'wird:${w.id}',
  };
  for (final item in items) {
    final task = item.task;
    if (task == null || task.target <= 0 || checked.contains(item.id)) continue;
    final reached = switch (task.kind) {
      TaskKind.quran => await user.pagesReadOn(day) >= task.target,
      TaskKind.tasbih =>
        tasbihTotal(await user.dhikrCounts(day)) >= task.target,
      _ => false,
    };
    if (reached) {
      done.add(item.id);
      await user.setChecked(item.id, day, true);
    }
  }
  return done;
}
