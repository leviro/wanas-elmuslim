import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/data/app_settings.dart';
import 'package:wanasmuslim/features/adhkar/adhkar_category_screen.dart';
import 'package:wanasmuslim/features/adhkar/adhkar_home_screen.dart';
import 'package:wanasmuslim/features/adhkar/dhikr_text.dart';
import 'package:wanasmuslim/features/journey/journey_screen.dart';
import 'package:wanasmuslim/features/settings/settings_screen.dart';

import 'support.dart';

void main() {
  testWidgets('counting a dhikr to its target persists and stops', (
    tester,
  ) async {
    final services = (await tester.runAsync(openTestServices))!;
    final category = (await tester.runAsync(() async {
      final categories = await services.adhkar.categories();
      return categories.firstWhere((c) => c.id == 2);
    }))!;
    final firstItem = (await tester.runAsync(() async {
      final items = await services.adhkar.items(category.id);
      return items.first;
    }))!;
    expect(firstItem.count, 3);

    await pumpScreen(
      tester,
      services,
      AdhkarCategoryScreen(category: category),
    );

    await tester.tap(find.text('٠ / ٣'));
    await tester.pumpAndSettle();
    expect(find.text('١ / ٣'), findsOneWidget);
    await tester.tap(find.text('١ / ٣'));
    await tester.pumpAndSettle();
    expect(find.text('٢ / ٣'), findsOneWidget);
    await tester.tap(find.text('٢ / ٣'));
    // Still on the same page during the short pause: tap must not pass 3.
    for (var i = 0; i < 20 && find.text('٣ / ٣').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(find.text('٣ / ٣'), findsOneWidget);
    await tester.tap(find.text('٣ / ٣'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    final counts = await tester.runAsync(
      () => services.user.dhikrCounts(DateTime(2026, 12, 25)),
    );
    expect(counts?[firstItem.id], 3);
    expect(find.text('٢ من ١٥'), findsOneWidget);
  });

  testWidgets('a favourite appears in the favourites section', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;
    final itemText = (await tester.runAsync(() async {
      final items = await services.adhkar.items(2);
      return items.first.text;
    }))!;

    await pumpScreen(tester, services, const AdhkarHomeScreen());
    await tester.tap(find.text('أذكار النوم').first);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.favorite_border));
    await tester.pumpAndSettle();

    final favourites = await tester.runAsync(
      () => services.user.favoriteDhikr(),
    );
    expect(favourites, contains('rn0x:2:1'));

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('المفضلة'), findsOneWidget);
    // It quotes the Quran, which is drawn from the mushaf's words.
    expect(
      find.byWidgetPredicate((w) => w is DhikrText && w.text == itemText),
      findsOneWidget,
    );
  });

  testWidgets('theme switch persists', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;

    await pumpScreen(tester, services, const SettingsScreen());
    await tester.ensureVisible(find.text('داكن'));
    await tester.tap(find.text('داكن'));
    await tester.pumpAndSettle();

    final mode = await tester.runAsync(() async => services.user.themeMode);
    final stored = await tester.runAsync(
      () async => services.user.setting('theme'),
    );
    expect(mode, ThemeMode.dark);
    expect(stored, 'dark');
  });

  testWidgets('delete all data empties the store', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;
    await tester.runAsync(() async {
      await services.user.addNote('dhikr rn0x:2:1', 'ملاحظة اختبار');
      await services.user.toggleFavoriteDhikr('rn0x:2:1');
      await services.user.setThemeMode(ThemeMode.dark);
    });

    await pumpScreen(tester, services, const SettingsScreen());
    for (
      var i = 0;
      i < 15 && find.text('حذف كل البيانات').evaluate().isEmpty;
      i++
    ) {
      await tester.drag(find.byType(ListView), const Offset(0, -250));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.text('حذف كل البيانات'));
    await tester.tap(find.text('حذف كل البيانات'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حذف'));
    await tester.pumpAndSettle();

    final notes = await tester.runAsync(() => services.user.notes());
    final favourites = await tester.runAsync(
      () => services.user.favoriteDhikr(),
    );
    final storedTheme = await tester.runAsync(
      () async => services.user.setting('theme'),
    );
    expect(notes, isEmpty);
    expect(favourites, isEmpty);
    expect(storedTheme, isNull);
  });

  testWidgets('no overflow at 360x640 with text scale 1.8', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;
    final category = (await tester.runAsync(() async {
      final categories = await services.adhkar.categories();
      return categories.firstWhere((c) => c.id == 1);
    }))!;
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    Widget scaled(Widget screen) => MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.linear(1.8)),
      child: screen,
    );

    for (final screen in <Widget>[
      const AdhkarHomeScreen(),
      AdhkarCategoryScreen(category: category),
      const JourneyScreen(),
      const SettingsScreen(),
    ]) {
      await pumpScreen(tester, services, scaled(screen));
      final exc = tester.takeException();
      expect(exc, isNull, reason: screen.runtimeType.toString());
      final scrollable = find.byType(ListView).evaluate().isNotEmpty
          ? find.byType(ListView).first
          : null;
      if (scrollable != null) {
        for (var i = 0; i < 6; i++) {
          await tester.drag(scrollable, const Offset(0, -300));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      }
    }
  });
}
