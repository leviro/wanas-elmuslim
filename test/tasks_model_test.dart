import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/app/widget_sync.dart';
import 'package:wanasmuslim/data/checklist.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';
import 'package:wanasmuslim/data/reminders/reminder_settings.dart';
import 'package:wanasmuslim/data/tasks.dart';

import 'support.dart';

void main() {
  final day = DateTime(2026, 12, 25, 9); // a Friday

  test('chosen tasks survive storage and keep to their weekdays', () async {
    final services = await openTestServices();
    expect(services.user.tasksChosen, isFalse);
    expect(services.user.tasks.first.id, 'prayer:fajr');

    await services.user.setTasks(const [
      TaskDef(TaskKind.prayer, prayer: PrayerKind.fajr),
      TaskDef(TaskKind.adhkar, category: 7, title: 'x'),
      TaskDef(TaskKind.custom, number: 2, title: 'y', weekdays: {4}),
    ]);
    // The obligations join whatever was chosen.
    final obligations = [for (final t in kMandatoryTasks) t.id];
    expect(services.user.tasks.map((t) => t.id), [
      ...obligations,
      'adhkar:cat:7',
      'task:2',
    ]);
    expect(
      dailyChecklist(
        tasks: services.user.tasks,
        wirds: const [],
        reminders: const ReminderSettings(),
        day: day,
      ).map((i) => i.id),
      [...obligations, 'adhkar:cat:7', kDailyAyahCheck, kDailyDhikrCheck],
    );
    await services.user.setSetting('tasks', '[{"kind": "from a newer app"}]');
    expect(services.user.tasks.map((t) => t.id), obligations);
  });

  test('reading and tasbih goals tick themselves and are remembered', () async {
    final services = await openTestServices();
    await services.user.setTasks(const [
      TaskDef(TaskKind.tasbih, target: 2),
      TaskDef(TaskKind.quran, target: 1),
    ]);
    List<ChecklistItem> items() => dailyChecklist(
      tasks: services.user.tasks,
      wirds: const [],
      reminders: const ReminderSettings(),
      day: day,
    );
    expect(await doneTasks(services.user, items(), const [], day), isEmpty);

    await services.user.tickDhikr('tasbih', day, 100);
    await services.user.tickDhikr('tasbih', day, 100);
    expect(await doneTasks(services.user, items(), const [], day), {'tasbih'});
    expect((await services.user.checkHistory(day))['2026-12-25'], {'tasbih'});
  });

  test('the widget gets a week of lists', () async {
    final services = await openTestServices();
    final week = await widgetTasks(services.user, day);
    expect(week.keys.first, '2026-12-25');
    expect(week.length, 7);
    expect((week['2026-12-25']! as List).first, {
      'id': 'prayer:fajr',
      'title': 'صلاة الفجر',
      'availableAt': isA<int>(),
      'availableTime': isA<String>(),
    });
  });
}
