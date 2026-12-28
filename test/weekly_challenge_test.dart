import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/data/checklist.dart';
import 'package:wanasmuslim/data/quran_models.dart';
import 'package:wanasmuslim/data/reminders/reminder_settings.dart';
import 'package:wanasmuslim/data/tasbih.dart';
import 'package:wanasmuslim/data/tasks.dart';
import 'package:wanasmuslim/data/weekly_challenge.dart';
import 'package:wanasmuslim/features/tasbih/tasbih_screen.dart';

import 'support.dart';

void main() {
  test('one challenge from Saturday to Friday, then the next', () {
    final saturday = DateTime(2026, 12, 26);
    expect(challengeFor(saturday), same(kWeeklyChallenges[0]));
    expect(challengeFor(DateTime(2027, 1, 1)), same(kWeeklyChallenges[0]));
    expect(challengeFor(DateTime(2027, 1, 2)), same(kWeeklyChallenges[1]));
    expect(challengeFor(DateTime(2026, 12, 25)), same(kWeeklyChallenges.last));
  });

  testWidgets('phrases count apart, sum per month and feed the task', (
    tester,
  ) async {
    final services = (await tester.runAsync(openTestServices))!;
    final user = services.user;
    final november = DateTime(2026, 11, 30);
    final saturday = DateTime(2026, 12, 26);
    final monday = DateTime(2026, 12, 28);

    await tester.runAsync(() async {
      Future<void> count(TasbihPhrase p, DateTime day, int times) async {
        for (var i = 0; i < times; i++) {
          await user.tickDhikr(p.id, day, 1000);
        }
      }

      await count(TasbihPhrase.free, november, 2);
      await count(TasbihPhrase.istighfar, saturday, 3);
      await count(TasbihPhrase.istighfar, monday, 4);
      await count(TasbihPhrase.salat, monday, 1);
      await user.recordReading(const AyahRef(1, 1), 1, saturday);
      await user.recordReading(const AyahRef(1, 1), 1, monday);
      await user.recordReading(const AyahRef(2, 1), 2, monday);

      expect(await challengeProgress(user, kWeeklyChallenges[0], monday), 7);
      expect(await challengeProgress(user, kWeeklyChallenges[1], monday), 2);

      final months = await user.dhikrByMonth([
        for (final p in TasbihPhrase.values) p.id,
      ]);
      expect(months.first.month, '2026-12');
      expect(months.last, (month: '2026-11', id: 'tasbih', count: 2));

      // The day's tasbih task counts every phrase.
      const task = TaskDef(TaskKind.tasbih, target: 5);
      final items = dailyChecklist(
        wirds: const [],
        reminders: const ReminderSettings(),
        day: monday,
        tasks: const [task],
      );
      expect(await doneTasks(user, items, const [], monday), {task.id});
    });
  });

  testWidgets('phrase choice, countdown and monthly sheet', (tester) async {
    final day = DateTime(2026, 12, 28, 9);
    final services = (await tester.runAsync(
      () => openTestServices(clock: () => day),
    ))!;
    await pumpScreen(
      tester,
      services,
      const TasbihScreen(phrase: TasbihPhrase.istighfar),
    );

    await tester.tap(find.text('من ٣٣'));
    await tester.pumpAndSettle();
    final counts = await tester.runAsync(() => services.user.dhikrCounts(day));
    expect(counts, {TasbihPhrase.istighfar.id: 1});

    await tester.tap(find.byTooltip('المؤقت'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('مؤقت ٥ دقيقة'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 61));
    expect(find.textContaining('٠٣:'), findsOneWidget);
    await tester.pump(const Duration(minutes: 5));
    await tester.pumpAndSettle();
    expect(find.textContaining('انتهى المؤقت'), findsOneWidget);

    await tester.tap(find.byTooltip('سجل الشهور'));
    await tester.pumpAndSettle();
    expect(find.text('ديسمبر ٢٠٢٦: ١'), findsOneWidget);
  });
}
