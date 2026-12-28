import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/features/names/names_screen.dart';

import 'support.dart';

void main() {
  testWidgets('a name opens with its meaning and is marked learnt', (
    tester,
  ) async {
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(tester, services, const NamesScreen());
    expect(find.text(kNamesNote), findsOneWidget);
    expect(find.text('حفظت ٠ من ٩٩'), findsOneWidget);

    await tester.tap(find.text('الله'));
    await tester.pumpAndSettle();
    expect(find.textContaining('الاسم الأعظم'), findsOneWidget);
    await tester.tap(find.text('علّم أني حفظته'));
    await tester.pumpAndSettle();
    expect(find.text('حفظته'), findsOneWidget);
    expect(decodeLearnt(services.user.setting(kLearntNamesKey)), {1});
    expect(find.text('حفظت ١ من ٩٩'), findsOneWidget);
  });
}
