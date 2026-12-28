import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/features/cards/card_art.dart';
import 'package:wanasmuslim/features/cards/greeting_cards_screen.dart';
import 'package:wanasmuslim/features/cards/greetings.dart';
import 'package:wanasmuslim/features/share/ayah_card.dart';
import 'package:wanasmuslim/features/share/share_image.dart';
import 'package:wanasmuslim/theme/app_theme.dart';

import 'support.dart';

Future<void> _loadFonts() async {
  for (final (family, files) in [
    (kQuranFont, ['AmiriQuran-Regular']),
    (kUiFont, ['IBMPlexSansArabic-Regular', 'IBMPlexSansArabic-Medium']),
  ]) {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(
        Future.value(
          ByteData.sublistView(
            File('assets/fonts/$file.ttf').readAsBytesSync(),
          ),
        ),
      );
    }
    await loader.load();
  }
}

/// The card being made. The design thumbnails carry no wish of their own.
Finder _made() =>
    find.byWidgetPredicate((w) => w is GreetingCard && w.wish != null);

void main() {
  test('every card has its ready picture', () {
    for (final greeting in kGreetings) {
      expect(
        File(thumbnailOf(greeting)).existsSync(),
        isTrue,
        reason: greeting.title,
      );
    }
  });

  testWidgets('all 20 print layouts fit full-length names', (tester) async {
    await tester.runAsync(_loadFonts);
    expect(kGreetings, hasLength(20));
    expect(kGreetings.map((g) => g.title).toSet(), hasLength(20));
    expect(
      kGreetings.map((g) => g.art.layout).toSet(),
      containsAll(CardLayout.values),
    );
    final to = 'س' * 30;
    final from = 'W' * 30;

    Rect bounds(Finder finder) => Rect.fromPoints(
      tester.getTopLeft(finder),
      tester.getBottomRight(finder),
    );

    for (final greeting in kGreetings) {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(Brightness.light),
          home: Material(
            child: Center(
              child: GreetingCard(greeting: greeting, to: to, from: from),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: greeting.title);
      final card = bounds(find.byType(GreetingCard));
      expect(card.size, const Size(360, 450));
      final recipient = bounds(find.text('إلى $to'));
      final wish = bounds(find.text(greeting.wish));
      final sender = bounds(find.text('من $from'));
      final signature = bounds(find.byType(CardSignature));
      for (final line in [recipient, wish, sender, signature]) {
        expect(card.intersect(line), line, reason: greeting.title);
      }
      final layout = greeting.art.layout;
      final baseline = card.top + layout.baseline;
      expect(baseline - recipient.bottom, greaterThanOrEqualTo(layout.size));
      expect(wish.top - baseline, greaterThanOrEqualTo(24));
      expect(wish.bottom, lessThan(sender.top));
      expect(sender.overlaps(signature), isFalse);
    }
  });

  testWidgets('filter and open each design on a small phone', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(tester, services, const GreetingCardsScreen());
    expect(tester.takeException(), isNull);
    expect(find.byType(ChoiceChip), findsNWidgets(12));
    await tester.tap(find.widgetWithText(ChoiceChip, 'رمضان'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<GridView>(find.byType(GridView)).semanticChildCount,
      3,
    );
    expect(
      tester
          .widgetList<Image>(
            find.descendant(
              of: find.byType(GridView),
              matching: find.byType(Image),
            ),
          )
          .map((image) => (image.image as AssetImage).assetName),
      [
        for (final g in kGreetings)
          if (g.name == 'رمضان') thumbnailOf(g),
      ],
    );
    await tester.tap(find.widgetWithText(ChoiceChip, 'الكل'));
    await tester.pumpAndSettle();

    for (final greeting in kGreetings) {
      final tile = find.bySemanticsLabel(
        'كارت ${greeting.name}، ${greeting.title}',
      );
      await tester.scrollUntilVisible(
        tile,
        200,
        scrollable: find.descendant(
          of: find.byType(GridView),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      expect(tester.getSize(tile).aspectRatio, closeTo(.8, .001));
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.byType(ShareImagePreview), findsOneWidget);
      expect(tester.takeException(), isNull, reason: greeting.title);
      expect(tester.widget<GreetingCard>(_made()).greeting, greeting);
      await tester.scrollUntilVisible(
        find.widgetWithText(TextField, 'إلى (اختياري)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('the sender changes the line, the design and the extras', (
    tester,
  ) async {
    final services = (await tester.runAsync(openTestServices))!;
    // Taking the signature off is paid; this sender has a card pass.
    await tester.runAsync(
      () => services.user.setSetting('signature_credits', '1'),
    );
    await pumpScreen(tester, services, const GreetingCardsScreen());
    final first = kGreetings.first;
    await tester.tap(
      find.bySemanticsLabel('كارت ${first.name}، ${first.title}'),
    );
    await tester.pumpAndSettle();
    GreetingCard card() => tester.widget<GreetingCard>(_made());
    expect(card().wish, first.wish);

    final list = find.byType(Scrollable).first;
    final wish = find.widgetWithText(TextField, 'نص التهنئة');
    await tester.scrollUntilVisible(wish, 200, scrollable: list);
    await tester.enterText(wish, 'كل سنة وانت طيب يا غالي');
    await tester.pumpAndSettle();
    expect(card().wish, 'كل سنة وانت طيب يا غالي');

    final second = find.bySemanticsLabel('تصميم ٢');
    await tester.scrollUntilVisible(second, -200, scrollable: list);
    await tester.tap(second);
    await tester.pumpAndSettle();
    expect(card().greeting, isNot(first));
    expect(card().greeting.name, first.name);
    // The sender's own words stay with the new design.
    expect(card().wish, 'كل سنة وانت طيب يا غالي');

    for (final label in ['الفاصل', 'توقيع ونس المسلم']) {
      final chip = find.widgetWithText(FilterChip, label);
      await tester.scrollUntilVisible(chip, 200, scrollable: list);
      await tester.tap(chip);
      await tester.pumpAndSettle();
    }
    expect(card().rule, isFalse);
    expect(card().signature, isFalse);
    expect(tester.takeException(), isNull);
  });
}
