import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/data/prayer/qibla.dart';
import 'package:wanasmuslim/features/qibla/qibla_screen.dart';

import 'support.dart';

void main() {
  test('bearing from known cities', () {
    expect(qiblaBearing(30.0444, 31.2357), closeTo(136.1, 0.5)); // Cairo
    expect(qiblaBearing(51.5074, -0.1278), closeTo(119.0, 0.5)); // London
    expect(qiblaBearing(40.7128, -74.0060), closeTo(58.5, 0.5)); // New York
    expect(qiblaBearing(-6.2088, 106.8456), closeTo(295.1, 0.5)); // Jakarta
  });

  test('the short way round', () {
    expect(turnTo(10, 350), 20);
    expect(turnTo(350, 10), -20);
    expect(turnTo(180, 0), 180);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const channel = EventChannel('wanas/compass');
    tester.binding.defaultBinaryMessenger.setMockStreamHandler(
      channel,
      MockStreamHandler.inline(
        onListen: (_, events) => events.success({'heading': 0.0, 'poor': true}),
      ),
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockStreamHandler(
        channel,
        null,
      ),
    );
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(tester, services, const QiblaScreen());
    expect(tester.takeException(), isNull);
  });

  testWidgets('follows the compass and says which way to turn', (tester) async {
    const channel = EventChannel('wanas/compass');
    late MockStreamHandlerEventSink sink;
    Object? asked;
    tester.binding.defaultBinaryMessenger.setMockStreamHandler(
      channel,
      MockStreamHandler.inline(
        onListen: (arguments, events) {
          asked = arguments;
          sink = events;
        },
      ),
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockStreamHandler(
        channel,
        null,
      ),
    );
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(tester, services, const QiblaScreen());

    expect(asked, {'latitude': 30.0444, 'longitude': 31.2357});
    expect(find.text('القبلة ١٣٦° من الشمال'), findsOneWidget);

    sink.success({'heading': 100.0, 'poor': false});
    await tester.pumpAndSettle();
    expect(find.text('استدر يمينًا ٣٦°'), findsOneWidget);

    sink.success({'heading': 136.0, 'poor': true});
    await tester.pumpAndSettle();
    expect(find.text('أنت مستقبل القبلة'), findsOneWidget);
    expect(find.textContaining('دقة البوصلة ضعيفة'), findsOneWidget);

    sink.error(code: 'no_sensor');
    await tester.pumpAndSettle();
    expect(find.textContaining('لا توجد بوصلة'), findsOneWidget);
  });
}
