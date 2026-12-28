import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/features/tasbih/guided_session_screen.dart';
import 'package:wanasmuslim/features/tasbih/tasbih_logic.dart';
import 'package:wanasmuslim/features/tasbih/tasbih_screen.dart';

import 'support.dart';

void main() {
  final day = DateTime(2026, 12, 28, 9);

  /// Records what the app asks the phone to do.
  List<MethodCall> phone(
    WidgetTester tester, {
    bool voice = true,
    Map<int, double>? recorded,
  }) {
    final calls = <MethodCall>[];
    for (final name in ['wanas/device', 'wanas/tick']) {
      final channel = MethodChannel(name);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        calls.add(call);
        return switch (call.method) {
          'voice' => voice,
          'recorded' => recorded,
          _ => null,
        };
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
    }
    return calls;
  }

  testWidgets('a ready set counts its steps in order, each under its phrase', (
    tester,
  ) async {
    final calls = phone(tester);
    final services = (await tester.runAsync(
      () => openTestServices(clock: () => day),
    ))!;
    await pumpScreen(tester, services, const TasbihScreen());

    await tester.tap(find.byTooltip('كتم صوت العدّ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أوراد'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تسبيح بعد الصلاة'));
    await tester.pumpAndSettle();
    expect(find.text('الخطوة ١ من ٣'), findsOneWidget);

    for (var i = 0; i < 33; i++) {
      await tester.tap(find.text('من ٣٣'));
      await tester.pumpAndSettle();
    }
    expect(find.text('الخطوة ٢ من ٣'), findsOneWidget);
    for (var i = 0; i < 33; i++) {
      await tester.tap(find.text('من ٣٣'));
      await tester.pumpAndSettle();
    }
    for (var i = 0; i < 34; i++) {
      await tester.tap(find.text('من ٣٤'));
      await tester.pumpAndSettle();
    }
    expect(find.text('تمّ ورد تسبيح بعد الصلاة'), findsOneWidget);

    final counts = await tester.runAsync(() => services.user.dhikrCounts(day));
    expect(counts, {
      TasbihPhrase.subhanAllah.id: 33,
      TasbihPhrase.alhamdulillah.id: 33,
      TasbihPhrase.allahuAkbar.id: 34,
    });
    // Muted: the tick is not played.
    expect(calls.where((c) => c.method == 'play'), isEmpty);
    expect(services.user.setting(kTasbihSoundSettingKey), 'off');
  });

  testWidgets('the guided session says the dhikr and records on consent', (
    tester,
  ) async {
    final calls = phone(tester);
    final services = (await tester.runAsync(
      () => openTestServices(clock: () => day),
    ))!;
    await pumpScreen(
      tester,
      services,
      const GuidedSessionScreen(phrase: TasbihPhrase.istighfar),
    );
    await tester.tap(find.text('١ دقيقة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ'));
    await tester.pump();

    await tester.pump(const Duration(seconds: 61));
    await tester.pumpAndSettle();
    expect(find.text('انتهت الجلسة'), findsOneWidget);
    // One at the start and one every five seconds of the minute.
    final said = calls.where((c) => c.method == 'speak').toList();
    expect(said, hasLength(12));
    expect((said.first.arguments as Map)['text'], TasbihPhrase.istighfar.label);

    await tester.tap(find.text('أضف إلى السجل'));
    await tester.pumpAndSettle();
    final counts = await tester.runAsync(() => services.user.dhikrCounts(day));
    expect(counts, {TasbihPhrase.istighfar.id: 12});
  });

  testWidgets('the sheikh says what he recorded, without cutting himself off', (
    tester,
  ) async {
    final calls = phone(tester, recorded: {0: 2.2, 4: 5.8});
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(
      tester,
      services,
      const GuidedSessionScreen(phrase: TasbihPhrase.salat),
    );
    expect(find.text('صوت الشيخ حسام حسنين'), findsOneWidget);
    // He takes nearly six seconds, so the shorter paces are not offered.
    expect(find.text('٥ ثوانٍ'), findsNothing);
    await tester.ensureVisible(find.text('ابدأ'));
    await tester.tap(find.text('ابدأ'));
    await tester.pump(const Duration(seconds: 17));
    expect(calls.where((c) => c.method == 'recite').map((c) => c.arguments), [
      4,
      4,
      4,
    ]);
    expect(calls.where((c) => c.method == 'speak'), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('leaving the session silences it and pauses the count', (
    tester,
  ) async {
    final calls = phone(tester);
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(
      tester,
      services,
      const GuidedSessionScreen(phrase: TasbihPhrase.subhanAllah),
    );
    await tester.tap(find.text('ابدأ'));
    await tester.pump();
    // Another screen covers the session, as a tapped notification would.
    final context = tester.element(find.byType(GuidedSessionScreen));
    unawaited(
      Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const Scaffold())),
    );
    await tester.pump(const Duration(seconds: 12));
    expect(calls.where((c) => c.method == 'speak'), hasLength(1));
    expect(calls.where((c) => c.method == 'stopSpeaking'), isNotEmpty);
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    expect(find.text('متوقفة مؤقتًا'), findsOneWidget);
    await tester.tap(find.text('أكمل'));
    await tester.pump();
    expect(calls.where((c) => c.method == 'speak'), hasLength(2));
    await tester.pumpWidget(const SizedBox());
    expect(calls.where((c) => c.method == 'stopSpeaking').length, 2);
  });

  testWidgets('without an Arabic voice the session says so', (tester) async {
    phone(tester, voice: false);
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(
      tester,
      services,
      const GuidedSessionScreen(phrase: TasbihPhrase.free),
    );
    expect(find.textContaining('باهتزاز فقط'), findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget);
  });
}
