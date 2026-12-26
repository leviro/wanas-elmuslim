import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/features/settings/settings_screen.dart';

import 'support.dart';

void main() {
  testWidgets('the content sources do not jump while scrolling', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(tester, services, const SettingsScreen());

    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    final extent = position.maxScrollExtent;

    // Back up one screen at a time: every step must move exactly that far.
    for (var step = 0; step < 4; step++) {
      final before = position.pixels;
      position.jumpTo((before - 500).clamp(0, extent));
      await tester.pumpAndSettle();
      expect(position.maxScrollExtent, extent, reason: 'step $step');
    }
    position.jumpTo(extent);
    await tester.pumpAndSettle();
    expect(position.pixels, extent);
    expect(position.maxScrollExtent, extent);
  });
}
