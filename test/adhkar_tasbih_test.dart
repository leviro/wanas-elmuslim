import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/data/adhkar_repository.dart';
import 'package:wanasmuslim/data/app_settings.dart';
import 'package:wanasmuslim/data/prayer/prayer_calculator.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';
import 'package:wanasmuslim/features/adhkar/adhkar_category_screen.dart';
import 'package:wanasmuslim/features/adhkar/adhkar_home_screen.dart';
import 'package:wanasmuslim/features/adhkar/adhkar_logic.dart';
import 'package:wanasmuslim/features/tasbih/tasbih_logic.dart';
import 'package:wanasmuslim/features/tasbih/tasbih_screen.dart';

import 'support.dart';

void main() {
  group('adhkar logic', () {
    const items = <DhikrItem>[
      DhikrItem(id: 'a:1', categoryId: 1, position: 1, text: '1', count: 3),
      DhikrItem(id: 'a:2', categoryId: 1, position: 2, text: '2', count: 1),
      DhikrItem(id: 'a:3', categoryId: 1, position: 3, text: '3', count: 2),
    ];

    test('progress and resume index', () {
      final initial = computeSetProgress(items, const {});
      expect(initial.completedItems, 0);
      expect(initial.totalItems, 3);
      expect(initial.progress, 0);
      expect(initial.hasStarted, isFalse);
      expect(initial.isComplete, isFalse);
      expect(firstUnfinishedIndex(items, const {}), 0);

      final partial = computeSetProgress(items, const {'a:1': 3, 'a:2': 0});
      expect(partial.completedItems, 1);
      expect(partial.hasStarted, isTrue);
      expect(partial.isComplete, isFalse);
      expect(partial.progress, closeTo(1 / 3, 0.001));
      expect(firstUnfinishedIndex(items, const {'a:1': 3}), 1);
      expect(firstUnfinishedIndex(items, const {'a:1': 3, 'a:2': 1}), 2);
      expect(
        initialReaderIndex(items, const {'a:1': 3}, initialItemId: 'a:3'),
        2,
      );

      final done = computeSetProgress(items, const {
        'a:1': 3,
        'a:2': 1,
        'a:3': 2,
      });
      expect(done.completedItems, 3);
      expect(done.progress, 1.0);
      expect(done.isComplete, isTrue);
      expect(
        firstUnfinishedIndex(items, const {'a:1': 3, 'a:2': 1, 'a:3': 2}),
        0,
      );
    });

    test('checklist id mapping for main seeds and periods', () {
      expect(
        checklistIdForCompletedSeed(
          kSeedMorningEvening,
          now: DateTime(2026, 12, 25, 11, 59),
          period: PrayerKind.sunrise,
        ),
        'adhkar:morning',
      );
      expect(
        checklistIdForCompletedSeed(
          kSeedMorningEvening,
          now: DateTime(2026, 12, 25, 12, 0),
          period: PrayerKind.dhuhr,
        ),
        'adhkar:evening',
      );
      expect(
        checklistIdForCompletedSeed(
          kSeedBeforeSleep,
          now: DateTime(2026, 12, 25, 22, 0),
          period: PrayerKind.isha,
        ),
        'adhkar:sleep',
      );
      for (final kind in const [
        PrayerKind.fajr,
        PrayerKind.dhuhr,
        PrayerKind.asr,
        PrayerKind.maghrib,
        PrayerKind.isha,
      ]) {
        expect(
          checklistIdForCompletedSeed(
            kSeedAfterPrayer,
            now: DateTime(2026, 12, 25, 13, 0),
            period: kind,
          ),
          'after:${kind.name}',
        );
      }
      expect(
        checklistIdForCompletedSeed(
          kSeedAfterPrayer,
          now: DateTime(2026, 12, 25, 7, 30),
          period: PrayerKind.sunrise,
        ),
        isNull,
      );
      expect(
        checklistIdForCompletedSeed(
          kSeedOnWaking,
          now: DateTime(2026, 12, 25, 6, 0),
          period: PrayerKind.fajr,
        ),
        isNull,
      );
    });

    test('tasbih snapshot calculations', () {
      final zero = computeTasbihSnapshot(
        todayTotal: 0,
        target: TasbihTarget.t33,
      );
      expect(zero.displayCount, 0);
      expect(zero.rounds, 0);
      expect(zero.ringProgress, 0);
      expect(zero.justCompletedRound, isFalse);

      final at33 = computeTasbihSnapshot(
        todayTotal: 33,
        target: TasbihTarget.t33,
      );
      expect(at33.displayCount, 33);
      expect(at33.rounds, 1);
      expect(at33.ringProgress, 1.0);
      expect(at33.justCompletedRound, isTrue);

      final at34 = computeTasbihSnapshot(
        todayTotal: 34,
        target: TasbihTarget.t33,
      );
      expect(at34.displayCount, 1);
      expect(at34.rounds, 1);
      expect(at34.justCompletedRound, isFalse);

      final open = computeTasbihSnapshot(
        todayTotal: 45,
        target: TasbihTarget.open,
      );
      expect(open.displayCount, 45);
      expect(open.rounds, 0);
      expect(open.todayTotal, 45);
    });
  });

  group('adhkar reader & checklist integration', () {
    testWidgets(
      'resumes at first unfinished dhikr and restarts on completion',
      (tester) async {
        final day = DateTime(2026, 12, 25, 9, 30);
        final services = (await tester.runAsync(
          () => openTestServices(clock: () => day),
        ))!;
        final category = (await tester.runAsync(() async {
          final categories = await services.adhkar.categories();
          return categories.firstWhere((c) => c.seed == kSeedOnWaking);
        }))!;
        final items = (await tester.runAsync(
          () => services.adhkar.items(category.id),
        ))!;
        expect(items.length, 4);

        // Complete first two items beforehand.
        await tester.runAsync(() async {
          for (final item in items.take(2)) {
            for (var i = 0; i < item.count; i++) {
              await services.user.tickDhikr(item.id, day, item.count);
            }
          }
        });

        await pumpScreen(
          tester,
          services,
          AdhkarCategoryScreen(category: category),
        );
        expect(find.text('٣ من ٤'), findsOneWidget);

        // Finish item 3 and item 4 in focus mode.
        for (final item in items.skip(2)) {
          for (var i = 0; i < item.count; i++) {
            await tester.tap(find.textContaining('/'));
            await tester.pump(const Duration(milliseconds: 50));
          }
          await tester.pump(const Duration(milliseconds: 450));
          await tester.pumpAndSettle();
        }

        // Completion state shown with back and restart buttons.
        expect(find.text('العودة'), findsOneWidget);
        expect(find.text('إعادة البدء'), findsOneWidget);

        await tester.tap(find.text('إعادة البدء'));
        await tester.pumpAndSettle();
        expect(find.text('١ من ٤'), findsOneWidget);

        final counts = await tester.runAsync(
          () => services.user.dhikrCounts(day),
        );
        for (final item in items) {
          expect(counts?[item.id], isNull);
        }
      },
    );

    testWidgets('switching to list view shows all items with counters', (
      tester,
    ) async {
      final services = (await tester.runAsync(openTestServices))!;
      final category = (await tester.runAsync(() async {
        final categories = await services.adhkar.categories();
        return categories.firstWhere((c) => c.seed == kSeedOnWaking);
      }))!;

      await pumpScreen(
        tester,
        services,
        AdhkarCategoryScreen(category: category),
      );
      await tester.tap(find.byTooltip('عرض القائمة'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('وضع التركيز'), findsOneWidget);
      expect(find.byType(ListView), findsOneWidget);
    });

    testWidgets(
      'completing morning_evening marks morning before 12 and evening after',
      (tester) async {
        for (final (hour, expectedId) in const [
          (9, 'adhkar:morning'),
          (17, 'adhkar:evening'),
        ]) {
          final now = DateTime(2026, 12, 25, hour, 15);
          final services = (await tester.runAsync(
            () => openTestServices(clock: () => now),
          ))!;
          final category = (await tester.runAsync(() async {
            final categories = await services.adhkar.categories();
            return categories.firstWhere((c) => c.seed == kSeedMorningEvening);
          }))!;
          final items = (await tester.runAsync(
            () => services.adhkar.items(category.id),
          ))!;

          // Complete all items except the last tap of the final item.
          await tester.runAsync(() async {
            for (var i = 0; i < items.length; i++) {
              final item = items[i];
              final taps = i == items.length - 1 ? item.count - 1 : item.count;
              for (var t = 0; t < taps; t++) {
                await services.user.tickDhikr(item.id, now, item.count);
              }
            }
          });

          await pumpScreen(
            tester,
            services,
            AdhkarCategoryScreen(key: ValueKey(hour), category: category),
          );
          await tester.tap(find.textContaining('/'));
          await tester.pump(const Duration(milliseconds: 450));
          await tester.pumpAndSettle();

          final checked = await tester.runAsync(
            () => services.user.checkedItems(now),
          );
          expect(checked, contains(expectedId));
        }
      },
    );

    testWidgets('completing before_sleep marks adhkar:sleep', (tester) async {
      final now = DateTime(2026, 12, 25, 22, 0);
      final services = (await tester.runAsync(
        () => openTestServices(clock: () => now),
      ))!;
      final category = (await tester.runAsync(() async {
        final categories = await services.adhkar.categories();
        return categories.firstWhere((c) => c.seed == kSeedBeforeSleep);
      }))!;
      final items = (await tester.runAsync(
        () => services.adhkar.items(category.id),
      ))!;

      await tester.runAsync(() async {
        for (var i = 0; i < items.length; i++) {
          final item = items[i];
          final taps = i == items.length - 1 ? item.count - 1 : item.count;
          for (var t = 0; t < taps; t++) {
            await services.user.tickDhikr(item.id, now, item.count);
          }
        }
      });

      await pumpScreen(
        tester,
        services,
        AdhkarCategoryScreen(category: category),
      );
      await tester.tap(find.textContaining('/'));
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pumpAndSettle();

      final checked = await tester.runAsync(
        () => services.user.checkedItems(now),
      );
      expect(checked, contains('adhkar:sleep'));
    });

    testWidgets(
      'completing after_prayer marks current prayer and skips sunrise',
      (tester) async {
        final base = DateTime(2026, 12, 25);
        final initialServices = (await tester.runAsync(openTestServices))!;
        final prayerDay = prayerDayFor(initialServices.user.prayerConfig, base);
        final dhuhrTime = prayerDay.times[PrayerKind.dhuhr]!.add(
          const Duration(minutes: 10),
        );
        final sunriseTime = prayerDay.times[PrayerKind.sunrise]!.add(
          const Duration(minutes: 10),
        );

        for (final (at, expectedMarked) in [
          (dhuhrTime, 'after:dhuhr'),
          (sunriseTime, null),
        ]) {
          final services = (await tester.runAsync(
            () => openTestServices(clock: () => at),
          ))!;
          final category = (await tester.runAsync(() async {
            final categories = await services.adhkar.categories();
            return categories.firstWhere((c) => c.seed == kSeedAfterPrayer);
          }))!;
          final items = (await tester.runAsync(
            () => services.adhkar.items(category.id),
          ))!;

          await tester.runAsync(() async {
            for (var i = 0; i < items.length; i++) {
              final item = items[i];
              final taps = i == items.length - 1 ? item.count - 1 : item.count;
              for (var t = 0; t < taps; t++) {
                await services.user.tickDhikr(item.id, at, item.count);
              }
            }
          });

          await pumpScreen(
            tester,
            services,
            AdhkarCategoryScreen(key: ValueKey(at), category: category),
          );
          await tester.tap(find.textContaining('/'));
          await tester.pump(const Duration(milliseconds: 450));
          await tester.pumpAndSettle();

          final checked = await tester.runAsync(
            () => services.user.checkedItems(at),
          );
          if (expectedMarked != null) {
            expect(checked, contains(expectedMarked));
          } else {
            expect(checked!.where((id) => id.startsWith('after:')), isEmpty);
          }
        }
      },
    );
  });

  group('tasbih screen', () {
    testWidgets(
      'counts persistently, persists target, tracks rounds, resets with confirmation',
      (tester) async {
        final day = DateTime(2026, 12, 25, 9, 30);
        final services = (await tester.runAsync(
          () => openTestServices(clock: () => day),
        ))!;

        await pumpScreen(tester, services, const TasbihScreen());

        final revBeforeTaps = services.user.settingsRevision.value;
        for (var i = 0; i < 3; i++) {
          await tester.tap(find.text('من ٣٣'));
          await tester.pumpAndSettle();
        }
        // Tapping must never call setSetting.
        expect(services.user.settingsRevision.value, revBeforeTaps);

        final counts = await tester.runAsync(
          () => services.user.dhikrCounts(day),
        );
        expect(counts?[kTasbihDhikrId], 3);

        // Switch target to 99 and verify persistence.
        await tester.tap(find.text('٩٩'));
        await tester.pumpAndSettle();
        expect(services.user.setting(kTasbihTargetSettingKey), '99');

        // Switch back to 33 and pre-fill to 32, then tap once to finish a round.
        await tester.tap(find.text('٣٣'));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          for (var i = 0; i < 29; i++) {
            await services.user.tickDhikr(
              kTasbihDhikrId,
              day,
              kTasbihMaxTarget,
            );
          }
        });
        await tester.pumpAndSettle();

        await tester.tap(find.text('من ٣٣'));
        await tester.pumpAndSettle();
        final afterRound = await tester.runAsync(
          () => services.user.dhikrCounts(day),
        );
        expect(afterRound?[kTasbihDhikrId], 33);
        expect(find.text('١'), findsOneWidget);

        // Re-mount TasbihScreen: count & target survive.
        await pumpScreen(tester, services, const TasbihScreen());
        expect(find.text('٣٣'), findsWidgets);
        expect(find.text('١'), findsOneWidget);

        // Reset with confirmation: cancel first, then confirm.
        await tester.tap(find.byTooltip('تصفير السبحة'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('إلغاء'));
        await tester.pumpAndSettle();
        final afterCancel = await tester.runAsync(
          () => services.user.dhikrCounts(day),
        );
        expect(afterCancel?[kTasbihDhikrId], 33);

        await tester.tap(find.byTooltip('تصفير السبحة'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('تصفير'));
        await tester.pumpAndSettle();
        final afterReset = await tester.runAsync(
          () => services.user.dhikrCounts(day),
        );
        expect(afterReset?[kTasbihDhikrId], isNull);
      },
    );

    testWidgets('home screen opens tasbih and filters categories by search', (
      tester,
    ) async {
      final services = (await tester.runAsync(openTestServices))!;
      await pumpScreen(tester, services, const AdhkarHomeScreen());

      // Search filters categories.
      await tester.enterText(find.byType(TextField), 'السفر');
      await tester.pumpAndSettle();
      expect(find.text('نتائج البحث'), findsOneWidget);

      await tester.tap(find.byTooltip('مسح البحث'));
      await tester.pumpAndSettle();

      // Open Tasbih from the home screen entry.
      await tester.tap(find.text('السبحة'));
      await tester.pumpAndSettle();
      expect(find.byType(TasbihScreen), findsOneWidget);
    });
  });

  testWidgets(
    'no overflow at 320 dp width and 1.5x text scale across all three screens',
    (tester) async {
      final services = (await tester.runAsync(openTestServices))!;
      final category = (await tester.runAsync(() async {
        final categories = await services.adhkar.categories();
        return categories.firstWhere((c) => c.seed == kSeedMorningEvening);
      }))!;

      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      Widget scaled(Widget screen) => MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 568),
          textScaler: TextScaler.linear(1.5),
        ),
        child: screen,
      );

      for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
        await tester.runAsync(() => services.user.setThemeMode(mode));

        for (final screen in <Widget>[
          const AdhkarHomeScreen(),
          AdhkarCategoryScreen(category: category),
          const TasbihScreen(),
        ]) {
          await pumpScreen(tester, services, scaled(screen));
          expect(
            tester.takeException(),
            isNull,
            reason: '${screen.runtimeType} in $mode',
          );
        }

        // Also check reader list view at 320 dp + 1.5x text scale.
        await pumpScreen(
          tester,
          services,
          scaled(AdhkarCategoryScreen(category: category)),
        );
        await tester.tap(find.byTooltip('عرض القائمة'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'List view in $mode');
      }
    },
  );
}
