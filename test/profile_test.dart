import 'package:wanasmuslim/features/library/screens/library_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/data/companion.dart';
import 'package:wanasmuslim/features/home/home_screen.dart';
import 'package:wanasmuslim/features/profile/profile_screen.dart';
import 'package:wanasmuslim/features/tahara/tahara_screen.dart';

import 'support.dart';

void main() {
  test('age counts whole years', () {
    expect(ageOn(DateTime(2000, 12, 29), DateTime(2026, 12, 28)), 25);
    expect(ageOn(DateTime(2000, 12, 28), DateTime(2026, 12, 28)), 26);
  });

  test('the header says the first name, keeping paired names whole', () {
    expect(shortName('عبدالرحمن دياب'), 'عبدالرحمن');
    expect(shortName('  عبد الله محمد '), 'عبد الله');
    expect(shortName('أبو بكر'), 'أبو بكر');
    expect(shortName('Christopherpatrick'), 'Christopherpat…');
  });

  testWidgets('the profile is saved, and nothing in it is required', (
    tester,
  ) async {
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(tester, services, const ProfileScreen());
    expect(find.textContaining('لا يرسلها إلى أي جهة'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '  سلمى ');
    await tester.tap(find.text('امرأة'));
    Future<void> choose(String label, String value) async {
      await tester.tap(find.widgetWithText(InputDecorator, label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(value).last);
      await tester.pumpAndSettle();
    }

    await choose('اليوم', '٢');
    await choose('الشهر', 'يناير');
    await choose('السنة', '٢٠٢٥');
    expect(find.text('العمر: ١ سنة'), findsOneWidget);
    await tester.ensureVisible(find.text('حفظ'));
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(services.user.name, 'سلمى');
    expect(services.user.birthDate, DateTime(2025, 1, 2));
    expect(services.user.gender, Gender.woman);

    await pumpScreen(tester, services, const HomeScreen());
    expect(find.textContaining('يا سلمى'), findsOneWidget);
    await pumpScreen(tester, services, const LibraryScreen());
    await tester.scrollUntilVisible(
      find.text('الطهارة'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('الطهارة'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('each gender sees its own part of purification', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;
    Future<void> show(Gender? gender) async {
      await tester.runAsync(
        () => services.user.setSetting('gender', gender?.name ?? ''),
      );
      await tester.pumpWidget(const SizedBox());
      await pumpScreen(tester, services, const TaharaScreen());
    }

    Future<void> reveal(String text) async {
      await tester.scrollUntilVisible(
        find.text(text),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(text), findsOneWidget);
    }

    await show(null);
    expect(find.textContaining('اختر الجنس'), findsOneWidget);
    await show(Gender.man);
    expect(find.text('طهرتُ'), findsNothing);
    expect(find.text('عندي عذر'), findsNothing);
    await reveal('للرجال');
    expect(find.text('للنساء'), findsNothing);
    await show(Gender.woman);
    expect(find.text('عندي عذر'), findsOneWidget);
    await reveal('للنساء');
    expect(find.text('للرجال'), findsNothing);
  });
}
