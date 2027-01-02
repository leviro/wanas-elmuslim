import 'package:wanasmuslim/features/more/screens/more_screen.dart';
import 'package:wanasmuslim/features/library/screens/library_screen.dart';
import 'package:wanasmuslim/features/worship/screens/worship_screen.dart';
import 'package:wanasmuslim/app/navigation/app_nav_bar.dart';
import 'package:wanasmuslim/app/navigation/main_shell.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/features/notifications/notifications_screen.dart';
import 'package:wanasmuslim/core/dates.dart';
import 'package:wanasmuslim/data/app_settings.dart';
import 'package:wanasmuslim/data/prayer/prayer_calculator.dart';
import 'package:wanasmuslim/data/prayer/prayer_config.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';
import 'package:wanasmuslim/data/quran_models.dart';
import 'package:wanasmuslim/data/user_store.dart';
import 'package:wanasmuslim/features/adhkar/adhkar_category_screen.dart';
import 'package:wanasmuslim/features/adhkar/adhkar_home_screen.dart';
import 'package:wanasmuslim/features/calendar/hijri_calendar_screen.dart';
import 'package:wanasmuslim/features/checklist/checklist_card.dart';
import 'package:wanasmuslim/features/home/home_screen.dart';
import 'package:wanasmuslim/features/journey/journey_screen.dart';
import 'package:wanasmuslim/features/prayer/prayer_format.dart';
import 'package:wanasmuslim/features/prayer/prayer_screen.dart';
import 'package:wanasmuslim/features/quran/quran_home_screen.dart';
import 'package:wanasmuslim/features/settings/settings_screen.dart';
import 'package:wanasmuslim/features/support/support_screen.dart';
import 'package:wanasmuslim/theme/brand.dart';

import 'support.dart';
import 'package:wanasmuslim/features/companion/follow_up_screen.dart';
import 'package:wanasmuslim/features/home/prayer_follow_up_card.dart';

class _DisabledGeolocator extends GeolocatorPlatform {
  @override
  Future<bool> isLocationServiceEnabled() async => false;
}

void main() {
  testWidgets(
    'home hub shows header, prayer hero, checklist, summaries, and pushes screens',
    (WidgetTester tester) async {
      const PrayerConfig config = PrayerConfig();
      final PrayerDay day = prayerDayFor(config, DateTime(2026, 12, 25));
      // 30 minutes after sunrise -> period is sunrise, next prayer is dhuhr.
      final DateTime fixedNow = day.times[PrayerKind.sunrise]!.add(
        const Duration(minutes: 30),
      );
      final ({PrayerKind kind, DateTime at}) expectedNext = nextPrayer(
        config,
        fixedNow,
      );
      expect(expectedNext.kind, PrayerKind.dhuhr);

      final TestServices services = (await tester.runAsync(
        () => openTestServices(clock: () => fixedNow),
      ))!;
      addTearDown(() => tester.runAsync(services.user.close));

      await pumpScreen(tester, services, const HomeScreen());

      // Standalone HomeScreen does not own the navigation bar.
      expect(find.byType(AppNavBar), findsNothing);

      // Header: BrandMark, notifications & settings buttons.
      expect(find.byType(BrandMark), findsOneWidget);
      expect(find.byTooltip('الإشعارات'), findsOneWidget);
      expect(find.byTooltip('الإعدادات'), findsOneWidget);

      // Prayer hero: next prayer, location, time, countdown, period progress, 6 times.
      expect(find.text('الصلاة القادمة'), findsOneWidget);
      expect(find.text(config.place.name), findsOneWidget);
      expect(find.text(formatPrayerTime(expectedNext.at)), findsOneWidget);
      expect(
        find.text(formatCountdown(expectedNext.at.difference(fixedNow))),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp('فترة الشروق')), findsOneWidget);
      for (final PrayerKind kind in PrayerKind.values) {
        expect(find.text(kind.arabicName), findsAtLeastNWidgets(1));
      }

      // ChecklistCard is placed on Home.
      await tester.scrollUntilVisible(find.byType(ChecklistCard), 250);
      await tester.pumpAndSettle();
      expect(find.byType(ChecklistCard), findsOneWidget);

      // Continue reading offers page 1 when nothing has been read yet.
      await tester.scrollUntilVisible(find.text('ابدأ القراءة'), -250);
      await tester.pumpAndSettle();
      expect(find.textContaining('ص ${arabicDigits(1)}'), findsOneWidget);

      // The adhkar of this hour: mid morning.
      expect(find.text('أذكار الصباح'), findsWidgets);

      // Last 7 days summary is present.
      await tester.scrollUntilVisible(
        find.text('آخر ${arabicDigits(7)} أيام'),
        250,
      );
      await tester.pumpAndSettle();
      expect(find.text('آخر ${arabicDigits(7)} أيام'), findsOneWidget);

      // Scroll back to top and tap the prayer hero -> pushes PrayerScreen with back button.
      await tester.scrollUntilVisible(find.text('الصلاة القادمة'), -300);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('الصلاة القادمة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('الصلاة القادمة'));
      await tester.pumpAndSettle();
      expect(find.byType(PrayerScreen), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);

      // The bell opens the notifications, not their settings.
      await tester.scrollUntilVisible(find.byTooltip('الإشعارات'), -300);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('الإشعارات'));
      await tester.pumpAndSettle();
      expect(find.byType(NotificationsScreen), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Header settings button opens SettingsScreen.
      await tester.tap(find.byTooltip('الإعدادات'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // The shell provides section navigation and access to support.
      await pumpScreen(tester, services, const MainShell());
      expect(find.byType(AppNavBar), findsOneWidget);
      Future<void> selectTab(String label, Type screen) async {
        final tab = find.descendant(
          of: find.byType(AppNavBar),
          matching: find.text(label),
        );
        await tester.tap(tab);
        await tester.pumpAndSettle();
        expect(find.byType(screen), findsOneWidget);
      }

      await selectTab('القرآن', QuranHomeScreen);
      await selectTab('العبادات', WorshipScreen);
      await selectTab('المكتبة', LibraryScreen);
      await selectTab('المزيد', MoreScreen);
      await tester.scrollUntilVisible(
        find.text('طرق الخير'),
        250,
        scrollable: find
            .descendant(
              of: find.byType(MoreScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      final support = find.text('طرق الخير');

      await tester.ensureVisible(support);
      await tester.pumpAndSettle();

      await tester.tap(support.hitTestable());
      await tester.pumpAndSettle();
      expect(find.byType(SupportScreen), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(MoreScreen), findsOneWidget);
      await selectTab('الرئيسية', HomeScreen);
    },
  );

  testWidgets('the adhkar of this hour open in one tap', (
    WidgetTester tester,
  ) async {
    const PrayerConfig config = PrayerConfig();
    final PrayerDay day = prayerDayFor(config, DateTime(2026, 12, 25));
    // 10 minutes after dhuhr -> period is dhuhr -> after_prayer.
    final DateTime dhuhrNow = day.times[PrayerKind.dhuhr]!.add(
      const Duration(minutes: 10),
    );

    final TestServices services = (await tester.runAsync(
      () => openTestServices(clock: () => dhuhrNow),
    ))!;
    addTearDown(() => tester.runAsync(services.user.close));

    await pumpScreen(tester, services, const HomeScreen());

    await tester.scrollUntilVisible(find.text('أذكار بعد الصلاة'), 250);
    await tester.pumpAndSettle();
    await tester.tap(find.text('أذكار بعد الصلاة'));
    await tester.pumpAndSettle();
    expect(find.byType(AdhkarCategoryScreen), findsOneWidget);
  });

  testWidgets('continue reading reflects recorded reading position', (
    WidgetTester tester,
  ) async {
    final DateTime fixedNow = DateTime(2026, 12, 25, 9, 30);
    final TestServices services = (await tester.runAsync(
      () => openTestServices(clock: () => fixedNow),
    ))!;
    addTearDown(() => tester.runAsync(services.user.close));

    await tester.runAsync(
      () => services.user.recordReading(const AyahRef(2, 255), 42, fixedNow),
    );

    await pumpScreen(tester, services, const HomeScreen());

    final Finder position = find.textContaining(
      'البقرة · ص ${arabicDigits(42)}',
    );
    await tester.scrollUntilVisible(position, 250);
    await tester.pumpAndSettle();
    expect(position, findsOneWidget);
  });

  testWidgets('adding and ticking +1 on a wird persists', (
    WidgetTester tester,
  ) async {
    final DateTime fixedNow = DateTime(2026, 12, 25, 9, 30);
    final TestServices services = (await tester.runAsync(
      () => openTestServices(clock: () => fixedNow),
    ))!;
    addTearDown(() => tester.runAsync(services.user.close));

    await pumpScreen(tester, services, const HomeScreen());

    // Scroll to the wird section and open the add dialog.
    await tester.scrollUntilVisible(find.text('وِردك'), 250);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('إضافة'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('إضافة'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'اسم الوِرد'),
      'الاستغفار',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'الهدف (اختياري)'),
      '١٠٠',
    );
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();

    expect(find.text('الاستغفار'), findsOneWidget);
    expect(
      find.text('${arabicDigits(0)} / ${arabicDigits(100)}'),
      findsOneWidget,
    );

    // Tap +1 and verify UI + database persistence.
    await tester.scrollUntilVisible(find.text('+${arabicDigits(1)}'), 200);
    await tester.tap(find.text('+${arabicDigits(1)}'));
    await tester.pumpAndSettle();

    expect(
      find.text('${arabicDigits(1)} / ${arabicDigits(100)}'),
      findsOneWidget,
    );

    final List<Wird> stored = (await tester.runAsync(
      () => services.user.wirds(fixedNow),
    ))!;
    expect(stored, hasLength(1));
    expect(stored.first.label, 'الاستغفار');
    expect(stored.first.target, 100);
    expect(stored.first.done, 1);
  });

  testWidgets('choosing a city in PrayerScreen persists it', (
    WidgetTester tester,
  ) async {
    const PrayerConfig config = PrayerConfig();
    final PrayerDay day = prayerDayFor(config, DateTime(2026, 12, 25));
    final DateTime fixedNow = day.times[PrayerKind.sunrise]!.add(
      const Duration(minutes: 30),
    );

    final TestServices services = (await tester.runAsync(
      () => openTestServices(clock: () => fixedNow),
    ))!;
    addTearDown(() => tester.runAsync(services.user.close));

    await pumpScreen(tester, services, const PrayerScreen());

    expect(find.text('مواقيت الصلاة'), findsOneWidget);
    expect(find.text('القادمة • متبقي'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('اختيار مدينة'), 200);
    await tester.pumpAndSettle();
    expect(find.text('القاهرة'), findsOneWidget);

    await tester.tap(find.text('اختيار مدينة'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'ابحث عن مدينة'),
      'مكة',
    );
    await tester.pumpAndSettle();

    expect(find.text('مكة المكرمة'), findsOneWidget);
    await tester.tap(find.text('مكة المكرمة'));
    await tester.pumpAndSettle();

    expect(services.user.prayerConfig.place.name, 'مكة المكرمة');
    expect(find.text('مكة المكرمة'), findsOneWidget);

    // Calculation method and Hanafi Asr persist too.
    await tester.scrollUntilVisible(find.text('طريقة الحساب'), 200);
    await tester.tap(find.text('طريقة الحساب'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(PrayerMethod.ummAlQura.arabicName));
    await tester.pumpAndSettle();
    expect(services.user.prayerConfig.method, PrayerMethod.ummAlQura);

    await tester.scrollUntilVisible(find.text('العصر على المذهب الحنفي'), 200);
    await tester.tap(find.text('العصر على المذهب الحنفي'));
    await tester.pumpAndSettle();
    expect(services.user.prayerConfig.hanafiAsr, isTrue);

    // Offline + timezone statement is present.
    await tester.scrollUntilVisible(
      find.textContaining('دون الحاجة إلى إنترنت'),
      200,
    );
    expect(find.textContaining('بتوقيت هاتفك'), findsOneWidget);
  });

  testWidgets('PrayerScreen switches days and returns to today', (
    WidgetTester tester,
  ) async {
    const PrayerConfig config = PrayerConfig();
    final PrayerDay day = prayerDayFor(config, DateTime(2026, 12, 25));
    final DateTime fixedNow = day.times[PrayerKind.sunrise]!.add(
      const Duration(minutes: 30),
    );

    final TestServices services = (await tester.runAsync(
      () => openTestServices(clock: () => fixedNow),
    ))!;
    addTearDown(() => tester.runAsync(services.user.close));

    await pumpScreen(tester, services, const PrayerScreen());

    expect(find.text('اليوم'), findsOneWidget);
    expect(find.text('القادمة • متبقي'), findsOneWidget);

    await tester.tap(find.byTooltip('اليوم التالي'));
    await tester.pumpAndSettle();

    expect(find.text('اليوم'), findsNothing);
    expect(find.text('القادمة • متبقي'), findsNothing);
    expect(find.text('العودة إلى اليوم'), findsOneWidget);
    expect(find.text(formatArabicDate(DateTime(2026, 12, 26))), findsOneWidget);

    await tester.tap(find.text('العودة إلى اليوم'));
    await tester.pumpAndSettle();
    expect(find.text('اليوم'), findsOneWidget);
  });

  testWidgets(
    'PrayerScreen shows snackbar when GPS fails and banner after Isha',
    (WidgetTester tester) async {
      final GeolocatorPlatform originalPlatform = GeolocatorPlatform.instance;
      GeolocatorPlatform.instance = _DisabledGeolocator();
      addTearDown(() => GeolocatorPlatform.instance = originalPlatform);

      const PrayerConfig config = PrayerConfig();
      final PrayerDay day = prayerDayFor(config, DateTime(2026, 12, 25));
      // 15 minutes after Isha -> next prayer is tomorrow's Fajr.
      final DateTime afterIsha = day.times[PrayerKind.isha]!.add(
        const Duration(minutes: 15),
      );

      final TestServices services = (await tester.runAsync(
        () => openTestServices(clock: () => afterIsha),
      ))!;
      addTearDown(() => tester.runAsync(services.user.close));

      await pumpScreen(tester, services, const PrayerScreen());

      expect(find.textContaining('الفجر (غداً)'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('موقعي الحالي'), 200);
      await tester.ensureVisible(find.text('موقعي الحالي'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('موقعي الحالي'));
      await tester.pumpAndSettle();

      // Location is off: the dialog says so and offers the settings page.
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.textContaining('خدمة الموقع معطّلة'), findsOneWidget);
      expect(find.text('فتح الإعدادات'), findsOneWidget);
    },
  );

  testWidgets('no overflow at 360x640 with TextScaler.linear(2.0)', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    const PrayerConfig config = PrayerConfig();
    final PrayerDay day = prayerDayFor(config, DateTime(2026, 12, 25));
    final DateTime fixedNow = day.times[PrayerKind.sunrise]!.add(
      const Duration(minutes: 30),
    );

    final TestServices services = (await tester.runAsync(
      () => openTestServices(clock: () => fixedNow),
    ))!;
    addTearDown(() => tester.runAsync(services.user.close));

    await tester.runAsync(
      () => services.user.addWird('الاستغفار والصلاة على النبي يومياً', 100),
    );
    await tester.runAsync(
      () => services.user.recordReading(const AyahRef(2, 255), 42, fixedNow),
    );

    await pumpScreen(tester, services, const HomeScreen());
    final BuildContext homeCtx = tester.element(find.byType(HomeScreen));
    expect(MediaQuery.textScalerOf(homeCtx).scale(10), closeTo(20, 0.01));
    expect(tester.takeException(), isNull);

    // Scroll through the entire Home hub at 2.0x text scale.
    for (int i = 0; i < 12; i++) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -320));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Home scroll step $i');
    }

    // Check every redesigned section screen at 360x640 with text scale 2.0.
    for (final Widget screen in <Widget>[
      const PrayerScreen(),
      const QuranHomeScreen(),
      const WorshipScreen(),
      const LibraryScreen(),
      const MoreScreen(),
      const AdhkarHomeScreen(),
      const JourneyScreen(),
      const HijriCalendarScreen(),
      const SettingsScreen(),
    ]) {
      await pumpScreen(tester, services, screen);
      expect(tester.takeException(), isNull, reason: '${screen.runtimeType}');
      final Finder scrollable = find.byType(Scrollable);
      if (scrollable.evaluate().isNotEmpty) {
        for (int i = 0; i < 5; i++) {
          await tester.drag(scrollable.first, const Offset(0, -300));
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: '${screen.runtimeType} scroll $i',
          );
        }
      }
    }
    // Verify dark theme and reduced motion both render cleanly without errors.
    await tester.runAsync(() => services.user.setThemeMode(ThemeMode.dark));
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpScreen(tester, services, const HomeScreen());
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'prayer follow-up locks prayers before their time and rolls over at Fajr',
    (tester) async {
      const config = PrayerConfig();
      final date = DateTime(2026, 12, 25);
      final day = prayerDayFor(config, date);

      var now = day.times[PrayerKind.fajr]!.subtract(
        const Duration(seconds: 1),
      );

      final services = (await tester.runAsync(
        () => openTestServices(clock: () => now),
      ))!;

      addTearDown(() => tester.runAsync(services.user.close));

      await pumpScreen(
        tester,
        services,
        const Scaffold(body: PrayerFollowUpCard()),
      );

      Future<void> settle() async {
        await tester.pump(const Duration(seconds: 1));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pumpAndSettle();
      }

      const prayers = [
        PrayerKind.fajr,
        PrayerKind.dhuhr,
        PrayerKind.asr,
        PrayerKind.maghrib,
        PrayerKind.isha,
      ];

      await settle();

      // One second before Dec 25 Fajr is still Dec 24: all 5 prayers are open.
      for (final prayer in prayers) {
        expect(find.text(prayer.arabicName), findsOneWidget);
      }
      expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);

      // As each Dec 25 prayer time arrives, it unlocks while later prayers stay
      // visible and locked with their time hints.
      for (var i = 0; i < prayers.length; i++) {
        now = day.times[prayers[i]]!;
        await settle();

        for (final prayer in prayers) {
          expect(find.text(prayer.arabicName), findsOneWidget);
        }
        expect(
          find.byIcon(Icons.lock_outline_rounded),
          findsNWidgets(prayers.length - 1 - i),
        );
        for (var j = i + 1; j < prayers.length; j++) {
          expect(
            find.text('عند ${formatPrayerTime(day.times[prayers[j]]!)}'),
            findsOneWidget,
          );
        }
      }

      // After midnight, 1 second before Dec 26 Fajr: still Dec 25 logical day,
      // so Dec 25's Isha remains open to log.
      final tomorrow = prayerDayFor(config, DateTime(2026, 12, 26));
      now = tomorrow.times[PrayerKind.fajr]!.subtract(
        const Duration(seconds: 1),
      );
      await settle();
      expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);

      // Exactly at Dec 26 Fajr: logical day rolls over to Dec 26; Fajr is open
      // and the remaining four prayers are locked.
      now = tomorrow.times[PrayerKind.fajr]!;
      await settle();
      expect(find.byIcon(Icons.lock_outline_rounded), findsNWidgets(4));

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'prayer follow-up allows logging yesterday\'s Isha when Isha falls after midnight',
    (tester) async {
      final date = DateTime(2026, 12, 25);
      const base = PrayerConfig();
      final baseIsha = prayerDayFor(base, date).times[PrayerKind.isha]!;
      final minsToMidnight = DateTime(
        date.year,
        date.month,
        date.day + 1,
      ).difference(baseIsha).inMinutes;
      // Place west enough that Dec 25's Isha lands at ~00:25 on Dec 26 local.
      final config = PrayerConfig(
        place: PrayerPlace(
          name: 'غرب',
          latitude: 30.0,
          longitude: base.place.longitude - (minsToMidnight + 25) / 4.0,
        ),
        method: PrayerMethod.egyptian,
      );
      final ishaTime = prayerDayFor(config, date).times[PrayerKind.isha]!;
      expect(ishaTime.day, 26);

      // 1 minute before post-midnight Isha: still Dec 25, Isha is locked.
      var now = ishaTime.subtract(const Duration(minutes: 1));
      final services = (await tester.runAsync(
        () => openTestServices(clock: () => now),
      ))!;
      addTearDown(() => tester.runAsync(services.user.close));
      await tester.runAsync(() => services.user.setPrayerConfig(config));

      await pumpScreen(
        tester,
        services,
        const Scaffold(body: PrayerFollowUpCard()),
      );

      Future<void> settle() async {
        await tester.pump(const Duration(seconds: 1));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pumpAndSettle();
      }

      await settle();
      expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
      expect(find.text('عند ${formatPrayerTime(ishaTime)}'), findsOneWidget);

      // 5 minutes after post-midnight Isha (before Dec 26 Fajr): unlocks and
      // logs under Dec 25 (not Dec 26).
      now = ishaTime.add(const Duration(minutes: 5));
      await settle();
      expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);

      await tester.tap(find.text(PrayerKind.isha.arabicName));
      await settle();
      expect(find.byType(FollowUpScreen), findsOneWidget);
      await tester.tap(find.text('صليت'));
      await settle();

      expect(
        (await tester.runAsync(() => services.user.checkedItems(date)))!,
        contains('prayer:isha'),
      );
      expect(
        (await tester.runAsync(
          () => services.user.checkedItems(DateTime(2026, 12, 26)),
        ))!,
        isNot(contains('prayer:isha')),
      );

      await tester.pumpWidget(const SizedBox());
    },
  );
}
