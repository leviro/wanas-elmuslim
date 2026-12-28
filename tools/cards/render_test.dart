/// Draws every greeting card as it first appears, for the thumbnails the cards
/// screen shows. Run it through tools/cards/build.py.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/features/cards/greeting_cards_screen.dart';
import 'package:wanasmuslim/features/cards/greetings.dart';
import 'package:wanasmuslim/theme/app_theme.dart';

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(
        Future.value(ByteData.sublistView(File(file).readAsBytesSync())),
      );
    }
    return loader.load();
  }

  await load(kQuranFont, ['assets/fonts/AmiriQuran-Regular.ttf']);
  await load(kUiFont, [
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold'])
      'assets/fonts/IBMPlexSansArabic-$weight.ttf',
  ]);
}

void main() {
  final out = Directory(Platform.environment['SHOT_DIR'] ?? 'build/cards')
    ..createSync(recursive: true);

  testWidgets('the cards as first shown', (tester) async {
    await tester.runAsync(_loadFonts);
    for (final (index, greeting) in kGreetings.indexed) {
      final key = GlobalKey();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: Center(
            child: RepaintBoundary(
              key: key,
              child: SizedBox(
                width: 360,
                height: 450,
                child: GreetingCard(greeting: greeting),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        // 1.5 times the card's width covers a phone's two-column grid.
        final image = await boundary.toImage(pixelRatio: 1.5);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File(
          '${out.path}/${index.toString().padLeft(2, '0')}.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
  });
}
