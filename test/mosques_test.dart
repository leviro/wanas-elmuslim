import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/data/mosques.dart';
import 'package:wanasmuslim/features/mosques/mosques_screen.dart';

import 'support.dart';

const String _answer = '''
{"places": [
  {"id": "far", "displayName": {"text": "مسجد النور"},
   "formattedAddress": "شارع ٢", "location": {"latitude": 30.06, "longitude": 31.25}},
  {"id": "near", "displayName": {"text": "مسجد الرحمة"},
   "location": {"latitude": 30.0455, "longitude": 31.2357}},
  {"id": "broken"}
]}''';

void main() {
  test('the answer is read, nearest first, and bad entries left out', () {
    final found = parseMosques(_answer, 30.0444, 31.2357);
    expect(found.map((m) => m.id), ['near', 'far']);
    expect(found.first.address, '');
    expect(found.first.meters, closeTo(122, 5));
    expect(parseMosques('{}', 30, 31), isEmpty);
    expect(formatDistance(found.first.meters), '١٢٠ م');
    expect(formatDistance(2140), '٢٫١ كم');
  });

  testWidgets('the mosques are listed and can be tried again', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;
    var tries = 0;
    await pumpScreen(
      tester,
      services,
      MosquesScreen(
        search: () async {
          if (tries++ == 0) {
            throw const MosqueSearchException('تعذّر الاتصال');
          }
          return parseMosques(_answer, 30.0444, 31.2357);
        },
      ),
    );
    expect(find.text('تعذّر الاتصال'), findsOneWidget);
    await tester.tap(find.text('حاول مرة أخرى'));
    await tester.pumpAndSettle();
    expect(find.text('مسجد الرحمة'), findsOneWidget);
    expect(find.text('النتائج من Google Maps'), findsOneWidget);
    await tester.tap(find.text('مسجد النور'));
    await tester.pumpAndSettle();
    expect(find.text('الاتجاهات'), findsOneWidget);
  });
}
