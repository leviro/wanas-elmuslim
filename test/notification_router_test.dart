import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/app/app.dart';
import 'package:wanasmuslim/app/notification_router.dart';
import 'package:wanasmuslim/data/quran_models.dart';
import 'package:wanasmuslim/features/adhkar/adhkar_category_screen.dart';
import 'package:wanasmuslim/features/prayer/prayer_screen.dart';
import 'package:wanasmuslim/features/quran/mushaf_screen.dart';

import 'support.dart';

void main() {
  testWidgets('a tapped notification opens its screen', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      WanasApp(
        scope: services.scope,
        user: services.user,
        navigatorKey: navigator,
        home: const Scaffold(),
      ),
    );

    Future<void> open(String payload) async {
      await tester.runAsync(() async {
        // The push completes when the route is popped, so it is not awaited.
        openLink(navigator.currentState!, payload).ignore();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    await open('adhkar:before_sleep');
    expect(
      tester
          .widget<AdhkarCategoryScreen>(find.byType(AdhkarCategoryScreen))
          .category
          .seed,
      'before_sleep',
    );
    navigator.currentState!.pop();
    await open('prayer');
    expect(find.byType(PrayerScreen), findsOneWidget);
    navigator.currentState!.pop();
    await open('renewal');
    expect(find.byType(PrayerScreen), findsNothing);

    await open('quran:2:255');
    final mushaf = tester.widget<MushafScreen>(find.byType(MushafScreen));
    expect(mushaf.highlight, const AyahRef(2, 255));
    navigator.currentState!.pop();
    await tester.pump(const Duration(seconds: 1));
    // Places the mushaf does not have open nothing.
    for (final bad in [
      'quran:115',
      'quran:1:8',
      'quran:page:0',
      'quran:1:1:1',
    ]) {
      await open(bad);
      expect(find.byType(MushafScreen), findsNothing, reason: bad);
    }
    await open('adhkar:2');
    expect(find.byType(AdhkarCategoryScreen), findsOneWidget);
    navigator.currentState!.pop();
    await tester.pumpWidget(const SizedBox());
  });
}
