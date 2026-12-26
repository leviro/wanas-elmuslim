import 'package:in_app_review/in_app_review.dart';

import 'user_store.dart';

/// The slice of the in-app review plugin used here, so a test can fake it.
abstract class ReviewGateway {
  Future<bool> isAvailable();

  Future<void> requestReview();
}

/// The Play review dialog, through `in_app_review`.
class InAppReviewGateway implements ReviewGateway {
  const InAppReviewGateway();

  @override
  Future<bool> isAvailable() => InAppReview.instance.isAvailable();

  @override
  Future<void> requestReview() => InAppReview.instance.requestReview();
}

/// Two full days in milliseconds.
const _minAgeMs = 2 * 24 * 60 * 60 * 1000;

/// Asks Google Play for a rating at most once, and only after the app has
/// been installed for two full days.
///
/// The first call records `first_launch` as milliseconds since epoch and
/// returns. Once the app is old enough and `rating_asked` is still unset, the
/// gateway is asked whether it can show the dialog and [ReviewGateway.requestReview]
/// is called once, then `rating_asked` is set. Every plugin error is swallowed:
/// Play shows its own dialog, never one of ours.
Future<void> maybeAskForRating(
  UserStore user,
  DateTime now, {
  ReviewGateway? review,
}) async {
  final firstLaunch = user.setting('first_launch');
  if (firstLaunch == null) {
    await user.setSetting(
      'first_launch',
      now.millisecondsSinceEpoch.toString(),
    );
    return;
  }
  if (user.setting('rating_asked') != null) return;
  final startedAt = int.tryParse(firstLaunch);
  if (startedAt == null) return;
  if (now.millisecondsSinceEpoch - startedAt < _minAgeMs) return;

  final gateway = review ?? const InAppReviewGateway();
  bool canShow;
  try {
    canShow = await gateway.isAvailable();
  } catch (_) {
    return;
  }
  if (!canShow) return;

  await user.setSetting('rating_asked', '1');
  try {
    await gateway.requestReview();
  } catch (_) {
    // Nothing to do: the dialog is Google's to show or refuse.
  }
}
