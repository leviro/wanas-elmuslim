import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/features/support/store_gateway.dart';
import 'package:wanasmuslim/features/support/support_screen.dart';

import 'support.dart';

ProductDetails product(String id, String price) => ProductDetails(
  id: id,
  title: id,
  description: '',
  price: price,
  rawPrice: 1,
  currencyCode: 'USD',
  currencySymbol: r'$',
);

PurchaseDetails purchased(String productId) => PurchaseDetails(
  purchaseID: 'purchase-1',
  productID: productId,
  verificationData: PurchaseVerificationData(
    localVerificationData: 'local',
    serverVerificationData: 'server',
    source: 'test',
  ),
  transactionDate: '1',
  status: PurchaseStatus.purchased,
)..pendingCompletePurchase = true;

class FakeStore implements StoreGateway {
  FakeStore({required this.available});

  final bool available;
  final products = <ProductDetails>[];
  final queried = <Set<String>>[];
  final bought = <String>[];
  final completed = <PurchaseDetails>[];
  final _events = StreamController<List<PurchaseDetails>>.broadcast();

  void emit(List<PurchaseDetails> purchases) => _events.add(purchases);

  @override
  Future<bool> isAvailable() async => available;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _events.stream;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) async {
    queried.add(ids);
    return ProductDetailsResponse(
      productDetails: products,
      notFoundIDs: [
        for (final id in ids)
          if (!products.any((p) => p.id == id)) id,
      ],
    );
  }

  @override
  Future<bool> buy(ProductDetails item) async {
    bought.add(item.id);
    return true;
  }

  @override
  Future<bool> buyKept(ProductDetails item) => buy(item);

  @override
  Future<void> restore() async => emit(const []);

  @override
  Future<void> consume(PurchaseDetails purchase) async {}

  @override
  Future<void> complete(PurchaseDetails purchase) async {
    completed.add(purchase);
  }
}

void main() {
  const unavailableLine = 'الدعم عبر Google Play غير متاح في هذه النسخة بعد';
  const amounts = [r'$1', r'$2', r'$5', r'$10', r'$50', r'$100'];

  testWidgets('an unavailable store shows the amounts disabled', (
    tester,
  ) async {
    final TestServices services = (await tester.runAsync(openTestServices))!;
    addTearDown(() => tester.runAsync(services.user.close));

    final store = FakeStore(available: false);
    await pumpScreen(tester, services, SupportScreen(store: store));

    expect(find.text(unavailableLine), findsOneWidget);
    expect(store.queried, isEmpty);
    for (final amount in amounts) {
      expect(find.text(amount), findsOneWidget);
      final button = tester.widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text(amount),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      );
      expect(button.enabled, isFalse, reason: '$amount must not be tappable');
    }
  });

  testWidgets('a successful purchase shows thanks and is completed', (
    tester,
  ) async {
    final TestServices services = (await tester.runAsync(openTestServices))!;
    addTearDown(() => tester.runAsync(services.user.close));

    final store = FakeStore(available: true);
    store.products.addAll([
      product('tip_1', r'$1.00'),
      product('tip_2', r'$2.00'),
      product('tip_5', r'$5.00'),
      product('tip_10', r'$10.00'),
      product('tip_50', r'$50.00'),
      product('tip_100', r'$100.00'),
    ]);
    await pumpScreen(tester, services, SupportScreen(store: store));
    await tester.pumpAndSettle();

    expect(find.text(unavailableLine), findsNothing);
    expect(
      store.queried.single.join(','),
      'tip_1,tip_2,tip_5,tip_10,tip_50,tip_100',
    );
    // The store's own price, not the fallback amount.
    expect(find.text(r'$5.00'), findsOneWidget);
    expect(find.text(r'$5'), findsNothing);

    await tester.ensureVisible(find.text(r'$5.00'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(r'$5.00'));
    await tester.pump();
    expect(store.bought, ['tip_5']);

    final purchase = purchased('tip_5');
    store.emit([purchase]);
    await tester.pumpAndSettle();

    expect(find.text('شكرًا لك! تم دعم التطبيق.'), findsOneWidget);
    expect(store.completed, [purchase]);
  });
}
