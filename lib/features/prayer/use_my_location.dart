import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../data/app_settings.dart';
import '../../data/prayer/location.dart';

/// Sets the prayer place to where the phone is. When location is off or not
/// allowed, says so and offers the settings page that fixes it.
Future<void> useMyLocation(BuildContext context) async {
  final user = AppScope.of(context).user;
  final messenger = ScaffoldMessenger.of(context);
  try {
    final place = await currentGpsPlace();
    await user.setPrayerConfig(user.prayerConfig.copyWith(place: place));
  } on PrayerLocationException catch (problem) {
    final open = problem.openSettings;
    if (open == null || !context.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(problem.message)));
      return;
    }
    // Not awaited: the caller stops showing that it is locating, while the
    // dialog stays up.
    showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const Text('الموقع غير متاح'),
        content: Text(problem.message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('فتح الإعدادات'),
          ),
        ],
      ),
    ).then((go) {
      if (go == true) open();
    });
  }
}
