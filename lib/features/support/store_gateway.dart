import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import '../../core/platform.dart';

/// The slice of the in-app purchase plugin the app needs, so a test can put its
/// own store behind a screen.
abstract class StoreGateway {
  /// Whether the device can reach a store at all.
  Future<bool> isAvailable();

  /// Purchase updates for as long as the screen listens.
  Stream<List<PurchaseDetails>> get purchaseStream;

  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids);

  /// Starts a consumable purchase. The result arrives on [purchaseStream].
  Future<bool> buy(ProductDetails product);

  /// Starts a purchase that stays owned until [consume]d, or for a
  /// subscription until it ends.
  Future<bool> buyKept(ProductDetails product);

  /// Puts what the account still owns on [purchaseStream], an empty list when
  /// nothing.
  Future<void> restore();

  /// Lets a consumable be bought again.
  Future<void> consume(PurchaseDetails purchase);

  /// Marks a purchase as delivered to the user.
  Future<void> complete(PurchaseDetails purchase);
}

/// The real Google Play store, through `in_app_purchase`.
class InAppStoreGateway implements StoreGateway {
  const InAppStoreGateway();

  @override
  Future<bool> isAvailable() => InAppPurchase.instance.isAvailable();

  @override
  Stream<List<PurchaseDetails>> get purchaseStream =>
      InAppPurchase.instance.purchaseStream;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) =>
      InAppPurchase.instance.queryProductDetails(ids);

  @override
  Future<bool> buy(ProductDetails product) => InAppPurchase.instance
      .buyConsumable(purchaseParam: PurchaseParam(productDetails: product));

  @override
  Future<bool> buyKept(ProductDetails product) => InAppPurchase.instance
      .buyNonConsumable(purchaseParam: PurchaseParam(productDetails: product));

  @override
  Future<void> restore() => InAppPurchase.instance.restorePurchases();

  @override
  Future<void> consume(PurchaseDetails purchase) async {
    // The App Store consumes as it sells.
    if (isIos) return;
    await InAppPurchase.instance
        .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>()
        .consumePurchase(purchase);
  }

  @override
  Future<void> complete(PurchaseDetails purchase) =>
      InAppPurchase.instance.completePurchase(purchase);
}
