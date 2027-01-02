import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/core/dates.dart';
import 'package:wanasmuslim/data/daily.dart';
import 'package:wanasmuslim/data/reminders/reminder_settings.dart';
import 'package:wanasmuslim/data/tasks.dart';
import 'package:wanasmuslim/features/home/daily_card.dart';

import 'support.dart';

void main() {
  testWidgets('the daily card moves to the new day at Fajr', (tester) async {
    var now = DateTime(2026, 12, 25, 23, 50);
    final services = (await tester.runAsync(
      () => openTestServices(clock: () => now),
    ))!;
    Future<void> settle() async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
    }

    Future<String> ayah(DateTime day) async =>
        (await tester.runAsync(() => services.quran.ayahText(ayahOfDay(day))))!;

    await pumpScreen(
      tester,
      services,
      const Scaffold(body: SingleChildScrollView(child: DailyCard())),
    );
    await settle();
    expect(find.text(await ayah(now)), findsOneWidget);

    // Still the same day: a day starts at Fajr.
    now = DateTime(2026, 12, 26, 0, 10);
    services.user.refresh(); // What resuming the app does.
    await settle();
    expect(find.text(await ayah(DateTime(2026, 12, 25))), findsOneWidget);

    now = DateTime(2026, 12, 26, 7);
    services.user.refresh();
    await settle();
    expect(find.text(await ayah(now)), findsOneWidget);
  });

  test('a new custom task does not take over a deleted one\'s ticks', () async {
    final services = await openTestServices();
    final user = services.user;
    expect(await user.nextCustomTaskNumber(), 1);
    await user.setTasks(const [
      TaskDef(TaskKind.custom, number: 1, title: 'قديمة'),
    ]);
    await user.setChecked('task:1', DateTime(2026, 12, 25), true);
    await user.setTasks(const []);
    expect(await user.nextCustomTaskNumber(), 2);
  });

  test('a new reminder does not take over a deleted one\'s ticks', () async {
    final services = await openTestServices();
    final user = services.user;
    expect(await user.nextCustomReminderId(), 1);
    await user.setChecked('custom:1', DateTime(2026, 12, 25), true);
    expect(await user.nextCustomReminderId(), 2);
    await user.setReminders(
      const ReminderSettings(
        custom: [CustomReminder(id: 2, title: 'ورد', minutes: 60)],
      ),
    );
    expect(await user.nextCustomReminderId(), 3);
  });

  test('calendar days are counted by date, not by hours', () {
    // Egypt's clocks move on the last Friday of April; run with
    // TZ=Africa/Cairo to cross a 23 hour day.
    expect(calendarDaysBetween(DateTime(2027, 4, 29), DateTime(2027, 5, 2)), 3);
    expect(
      calendarDaysBetween(DateTime(2027, 5, 2, 23), DateTime(2027, 5, 3, 1)),
      1,
    );
  });
}
