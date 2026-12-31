import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/features/quran/tafsir_sheet.dart';

import 'support.dart';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wanasmuslim/app/app_scope.dart';
import 'package:wanasmuslim/data/quran_repository.dart';
import 'dart:io';

class _FailOnceQuranRepository extends QuranRepository {
  _FailOnceQuranRepository(super.db);
  int attempts = 0;

  @override
  Future<String> tafsir(AyahRef ref) async {
    attempts++;

    if (attempts == 1) {
      throw StateError('Simulated tafsir loading failure');
    }

    return super.tafsir(ref);
  }
}

void main() {
  testWidgets('the commentary opens with its credit and walks the surah', (
    tester,
  ) async {
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(
      tester,
      services,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showTafsir(context, const AyahRef(103, 1)),
            child: const Text('افتح'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();

    expect(find.text('سورة العصر · الآية ١'), findsOneWidget);
    expect(find.textContaining('أقسم الله بالدهر'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(kTafsirCredit),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    final next = find.text('التالية');
    await tester.scrollUntilVisible(
      next,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.text('سورة العصر · الآية ٢'), findsOneWidget);
  });

  testWidgets('tafsir loading failure can be retried', (tester) async {
    final base = (await tester.runAsync(openTestServices))!;

    final db = (await tester.runAsync(
      () => databaseFactoryFfiNoIsolate.openDatabase(
        File('assets/content/content.db').absolute.path,
        options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
      ),
    ))!;

    addTearDown(db.close);

    final quran = _FailOnceQuranRepository(db);

    AppScope scope(Widget child) {
      final original = base.scope(child);

      return AppScope(
        quran: quran,
        adhkar: original.adhkar,
        user: original.user,
        manifest: original.manifest,
        pages: original.pages,
        recitations: original.recitations,
        notifications: original.notifications,
        clock: original.clock,
        report: original.report,
        child: child,
      );
    }

    final services = TestServices(scope, base.user, quran, base.adhkar);

    await pumpScreen(
      tester,
      services,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showTafsir(context, const AyahRef(103, 1)),
            child: const Text('افتح'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();

    expect(find.text('تعذّر تحميل التفسير.'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget);
    expect(quran.attempts, 1);

    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pumpAndSettle();

    expect(quran.attempts, 2);
    expect(find.text('تعذّر تحميل التفسير.'), findsNothing);
    expect(find.text('إعادة المحاولة'), findsNothing);
    expect(find.textContaining('أقسم الله بالدهر'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
