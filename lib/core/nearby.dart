/// Places around the user, found by the phone's own maps app. The app asks for
/// nothing and sends nothing itself.
library;

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'platform.dart';

Future<void> openNearbyMosques(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final query = Uri.encodeComponent('مسجد');
  final uri = Uri.parse(
    isIos ? 'https://maps.apple.com/?q=$query' : 'geo:0,0?q=$query',
  );
  var opened = false;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on Exception {
    // No app answers the address.
  }
  if (!opened) {
    messenger.showSnackBar(
      const SnackBar(content: Text('لا يوجد تطبيق خرائط على الهاتف.')),
    );
  }
}
