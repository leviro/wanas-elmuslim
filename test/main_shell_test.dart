import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/app/navigation/app_nav_bar.dart';
import 'package:wanasmuslim/app/navigation/main_shell.dart';
import 'package:wanasmuslim/data/app_settings.dart';
import 'package:wanasmuslim/data/companion.dart';
import 'package:wanasmuslim/data/quran_models.dart';
import 'package:wanasmuslim/features/checklist/checklist_card.dart';
import 'package:wanasmuslim/features/companion/follow_up_screen.dart';
import 'package:wanasmuslim/features/home/home_screen.dart';
import 'package:wanasmuslim/features/home/prayer_follow_up_card.dart';
import 'package:wanasmuslim/features/quran/quran_home_screen.dart';

import 'support.dart';

const _excusedLine = 'العذر مفعّل: لا أسئلة عن الصلاة';

Finder _tab(String label) =>
    find.descendant(of: find.byType(AppNavBar), matching: find.text(label));

int _selected(WidgetTester tester) =>
    tester.widget<AppNavBar>(find.byType(AppNavBar)).index;

void _useScreen(WidgetTester tester, Size size, {double textScale = 1}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

void main() {
  testWidgets('tabs switch, keep their state, and back returns home', (
    tester,
  ) async {
    final s = (await tester.runAsync(openTestServices))!;
    await pumpScreen(tester, s, const MainShell());

    await tester.tap(_tab('القرآن'));
    await tester.pumpAndSettle();
    expect(_selected(tester), 1);
    await tester.enterText(find.byType(TextField), 'الحمد');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    await tester.tap(_tab('المزيد'));
    await tester.pumpAndSettle();
    await tester.tap(_tab('القرآن'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'الحمد'), findsOneWidget);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(_selected(tester), 0);
    // From home the system takes the back press and leaves the app.
    expect(await tester.binding.handlePopRoute(), isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the pill slides to the chosen tab', (tester) async {
    _useScreen(tester, const Size(360, 780));
    final s = (await tester.runAsync(openTestServices))!;
    await pumpScreen(tester, s, const MainShell());
    Rect pill() => tester.getRect(find.byKey(const ValueKey('nav-pill')));
    double centre(String label) => tester.getCenter(_tab(label)).dx;

    expect(pill().center.dx, closeTo(centre('الرئيسية'), .5));
    final width = pill().width;

    await tester.tap(_tab('العبادات'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    // On the way: stretched between the two.
    expect(pill().width, greaterThan(width + 1));
    await tester.pumpAndSettle();
    expect(pill().center.dx, closeTo(centre('العبادات'), .5));
    expect(pill().width, closeTo(width, .5));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('with reduced motion a tab change is immediate', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final s = (await tester.runAsync(openTestServices))!;
    await pumpScreen(tester, s, const MainShell());

    await tester.tap(_tab('المكتبة'));
    await tester.pump();
    expect(
      tester.getCenter(find.byKey(const ValueKey('nav-pill'))).dx,
      closeTo(tester.getCenter(_tab('المكتبة')).dx, .5),
    );
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('every tab fits 360x640 with large text, ${mode.name}', (
      tester,
    ) async {
      _useScreen(tester, const Size(360, 640), textScale: 1.8);
      final s = (await tester.runAsync(openTestServices))!;
      await tester.runAsync(() => s.user.setThemeMode(mode));
      await pumpScreen(tester, s, const MainShell());
      for (final label in ['القرآن', 'العبادات', 'المكتبة', 'المزيد']) {
        await tester.tap(_tab(label));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: label);
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('an excused woman is not asked about prayers', (tester) async {
    final s = (await tester.runAsync(openTestServices))!;
    await tester.runAsync(() async {
      await s.user.setGender(Gender.woman);
      await s.user.setExcused(true, DateTime(2026, 12, 25, 9, 30));
    });

    await pumpScreen(tester, s, const HomeScreen());
    await tester.scrollUntilVisible(
      find.byType(ChecklistCard),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(PrayerFollowUpCard), findsNothing);
    expect(find.text(_excusedLine), findsOneWidget);

    // The page the worship tab opens.
    await pumpScreen(tester, s, const Scaffold(body: PrayerFollowUpCard()));
    expect(find.text('هل صليت اليوم؟'), findsNothing);
    expect(find.text(_excusedLine), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('after Fajr the follow-up card is about the new day', (
    tester,
  ) async {
    var now = DateTime(2026, 12, 25, 23, 50);
    final s = (await tester.runAsync(
      () => openTestServices(clock: () => now),
    ))!;
    await tester.runAsync(() => s.user.setChecked('prayer:fajr', now, true));
    await pumpScreen(tester, s, const Scaffold(body: PrayerFollowUpCard()));
    expect(find.text('١ / ٥'), findsOneWidget);

    now = DateTime(2026, 12, 26, 6);
    s.user.refresh(); // As resuming the app does.
    await tester.pumpAndSettle();
    expect(find.text('٠ / ٥'), findsOneWidget);

    await tester.tap(find.text('الفجر'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<FollowUpScreen>(find.byType(FollowUpScreen)).day,
      DateTime(2026, 12, 26),
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the Quran tab shows the index and brings up bookmarks', (
    tester,
  ) async {
    _useScreen(tester, const Size(360, 640));
    final s = (await tester.runAsync(openTestServices))!;
    await tester.runAsync(() async {
      await s.user.toggleBookmark(const AyahRef(2, 255));
      await s.user.recordReading(
        const AyahRef(20, 78),
        317,
        DateTime(2026, 12, 25),
      );
    });
    await pumpScreen(tester, s, const QuranHomeScreen());
    expect(find.text('الفاتحة').hitTestable(), findsOneWidget);

    await tester.tap(find.text('العلامات المرجعية'));
    await tester.pumpAndSettle();
    // Ayat al-Kursi fills the screen, so its place line is below the button.
    expect(find.byTooltip('إزالة العلامة').hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
