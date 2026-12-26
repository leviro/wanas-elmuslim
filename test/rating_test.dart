import 'package:flutter_test/flutter_test.dart';
import 'package:wanasmuslim/data/rating.dart';

import 'support.dart';

class FakeReview implements ReviewGateway {
  FakeReview({this.available = true, this.broken = false});

  final bool available;

  /// When true both calls throw, as a plugin without Play services would.
  final bool broken;
  var asked = 0;

  @override
  Future<bool> isAvailable() async {
    if (broken) throw StateError('no play services');
    return available;
  }

  @override
  Future<void> requestReview() async {
    asked++;
    if (broken) throw StateError('no play services');
  }
}

void main() {
  testWidgets('rating waits two full days and asks only once', (tester) async {
    final TestServices services = (await tester.runAsync(openTestServices))!;
    addTearDown(() => tester.runAsync(services.user.close));
    final user = services.user;
    final review = FakeReview();
    final firstLaunch = DateTime(2026, 12, 1, 9);

    await tester.runAsync(
      () => maybeAskForRating(user, firstLaunch, review: review),
    );
    expect(
      user.setting('first_launch'),
      firstLaunch.millisecondsSinceEpoch.toString(),
    );
    expect(review.asked, 0);
    expect(user.setting('rating_asked'), isNull);

    // One day short of two full days: still nothing.
    await tester.runAsync(
      () => maybeAskForRating(
        user,
        firstLaunch.add(const Duration(days: 1, hours: 23)),
        review: review,
      ),
    );
    expect(review.asked, 0);
    expect(user.setting('rating_asked'), isNull);

    final twoDaysLater = firstLaunch.add(const Duration(days: 2));
    await tester.runAsync(
      () => maybeAskForRating(user, twoDaysLater, review: review),
    );
    expect(review.asked, 1);
    expect(user.setting('rating_asked'), isNotNull);

    // Later launches never ask again.
    await tester.runAsync(
      () => maybeAskForRating(
        user,
        twoDaysLater.add(const Duration(days: 3)),
        review: review,
      ),
    );
    expect(review.asked, 1);
  });

  testWidgets('a plugin error is swallowed without asking', (tester) async {
    final TestServices services = (await tester.runAsync(openTestServices))!;
    addTearDown(() => tester.runAsync(services.user.close));
    final user = services.user;
    final review = FakeReview(broken: true);
    final firstLaunch = DateTime(2026, 12, 1, 9);

    await tester.runAsync(
      () => maybeAskForRating(user, firstLaunch, review: review),
    );
    await tester.runAsync(
      () => maybeAskForRating(
        user,
        firstLaunch.add(const Duration(days: 3)),
        review: review,
      ),
    );

    expect(review.asked, 0);
    expect(user.setting('rating_asked'), isNull);
  });
}
