import 'package:material_ui/material_ui.dart';

import '../../data/quran_models.dart';
import 'mushaf_screen.dart';
import 'recitation_sheet.dart';

/// Opens the mushaf reader at [page], marking [highlight] when given, and
/// playing [recitation].
Future<void> openMushaf(
  BuildContext context, {
  required int page,
  AyahRef? highlight,
  RecitationRequest? recitation,
}) {
  // Opening from a search field would otherwise carry the keyboard along.
  FocusManager.instance.primaryFocus?.unfocus();
  return Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => MushafScreen(
        page: page,
        highlight: highlight,
        recitation: recitation,
      ),
    ),
  );
}
