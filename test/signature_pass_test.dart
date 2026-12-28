import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/features/cards/greeting_cards_screen.dart';
import 'package:wanasmuslim/features/cards/signature_pass.dart';

import 'support.dart';
import 'support_screen_test.dart' show FakeStore;

ProductDetails _product(String id, String price) => ProductDetails(
  id: id,
  title: id,
  description: id,
  price: price,
  rawPrice: 5,
  currencyCode: 'EGP',
);

PurchaseDetails _bought(String id, {String order = 'o1'}) => PurchaseDetails(
  purchaseID: order,
  productID: id,
  verificationData: PurchaseVerificationData(
    localVerificationData: '',
    serverVerificationData: '',
    source: 'test',
  ),
  transactionDate: '0',
  status: PurchaseStatus.purchased,
);

void main() {
  testWidgets('a card pass covers one card, once per order', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;
    final store = FakeStore(available: true)
      ..products.addAll([
        _product(kCardPassId, 'E£5.00'),
        _product(kMonthPassId, 'E£30.00'),
      ]);
    await tester.runAsync(() async {
      final pass = SignaturePass(services.user, store: store);
      await pass.start();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(pass.covers('card a'), isFalse);
      store
        ..emit([_bought(kCardPassId)])
        ..emit([_bought(kCardPassId)]);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(pass.credits, 1);
      expect(pass.covers('card a'), isTrue);
      await pass.spend('card a');
      expect(pass.credits, 0);
      // Sending the same card again is free; another card is not.
      expect(pass.covers('card a'), isTrue);
      expect(pass.covers('card b'), isFalse);
      store.emit([_bought(kMonthPassId, order: 'o2')]);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(pass.covers('card b'), isTrue);
      // A restore that lists nothing means the month has ended.
      await pass.restore();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(pass.covers('card b'), isFalse);
      pass.dispose();
    });
  });

  testWidgets('taking the signature off offers to pay first', (tester) async {
    final services = (await tester.runAsync(openTestServices))!;
    final store = FakeStore(available: false);
    await pumpScreen(tester, services, GreetingCardsScreen(store: store));
    await tester.tap(find.bySemanticsLabel(RegExp('^كارت ')).first);
    await tester.pumpAndSettle();
    final chip = find.widgetWithText(FilterChip, 'توقيع ونس المسلم');
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.text('الشراء متاح في نسخة Google Play.'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(tester.widget<FilterChip>(chip).selected, isTrue);
  });
}
