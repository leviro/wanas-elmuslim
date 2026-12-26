import 'package:in_app_purchase/in_app_purchase.dart';

/// The slice of the in-app purchase plugin the support screen needs, so a
/// test can put its own store behind the screen.
abstract class StoreGateway {
  /// Whether the device can reach a store at all.
  Future<bool> isAvailable();

  /// Purchase updates for as long as the screen listens.
  Stream<List<PurchaseDetails>> get purchaseStream;

  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids);

  /// Starts a consumable purchase. The result arrives on [purchaseStream].
  Future<bool> buy(ProductDetails product);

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
  Future<void> complete(PurchaseDetails purchase) =>
      InAppPurchase.instance.completePurchase(purchase);
}
