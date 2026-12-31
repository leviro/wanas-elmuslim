import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/widgets/async_states.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
}

void main() {
  testWidgets('LoadingState shows a progress indicator', (tester) async {
    await _pump(tester, const LoadingState());

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('ErrorState displays its message', (tester) async {
    await _pump(tester, const ErrorState(message: 'تعذّر التحميل.'));

    expect(find.text('تعذّر التحميل.'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('ErrorState displays retry button when provided', (tester) async {
    await _pump(tester, ErrorState(message: 'تعذّر التحميل.', onRetry: () {}));

    expect(find.text('إعادة المحاولة'), findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget);
  });

  testWidgets('ErrorState invokes retry callback', (tester) async {
    int retryCalls = 0;

    await _pump(
      tester,
      ErrorState(message: 'تعذّر التحميل.', onRetry: () => retryCalls++),
    );

    expect(retryCalls, 0);

    await tester.tap(find.byType(FilledButton));
    await tester.pump();

    expect(retryCalls, 1);
  });

  testWidgets('EmptyState displays its message', (tester) async {
    await _pump(tester, const EmptyState(message: 'لا توجد بيانات.'));

    expect(find.text('لا توجد بيانات.'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
  });
}
