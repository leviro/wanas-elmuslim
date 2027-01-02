import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/app/bootstrap/bootstrap_screen.dart';
import 'package:wanasmuslim/data/user_store.dart';

void main() {
  testWidgets('newer database requires an app update', (tester) async {
    var retried = false;

    const error = UnsupportedDatabaseVersionException(
      databaseVersion: 8,
      supportedVersion: 7,
    );

    await tester.pumpWidget(
      BootstrapScreen(error: error, onRetry: () => retried = true),
    );

    await tester.pumpAndSettle();

    expect(find.text(error.toString()), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsNothing);
    expect(retried, isFalse);
  });

  testWidgets('other errors allow retrying', (tester) async {
    var retried = false;

    await tester.pumpWidget(
      BootstrapScreen(
        error: StateError('Opening failed'),
        onRetry: () => retried = true,
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('إعادة المحاولة'), findsOneWidget);

    await tester.tap(find.text('إعادة المحاولة'));
    expect(retried, isTrue);
  });
}
