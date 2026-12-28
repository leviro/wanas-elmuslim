/// Sending a greeting card without the app's signature is paid for, through
/// Google Play: once for one card, or by the month for every card. There is no
/// server, so what Play says the account owns is what counts.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../../data/user_store.dart';
import '../support/store_gateway.dart';

/// The products to create in Play Console (docs/paid-signature.md).
const String kCardPassId = 'card_no_signature';
const String kMonthPassId = 'no_signature_monthly';

const String _subscribedKey = 'signature_subscribed';
const String _creditsKey = 'signature_credits';
const String _cardKey = 'signature_card';
const String _orderKey = 'signature_order';

class SignaturePass extends ChangeNotifier {
  SignaturePass(this.user, {this.store = const InAppStoreGateway()});

  final UserStore user;
  final StoreGateway store;

  StreamSubscription<List<PurchaseDetails>>? _updates;
  final Map<String, ProductDetails> products = {};

  /// Arabic, about the last purchase, when there is something to say.
  String? message;

  /// A purchase can answer after the editor has closed.
  bool _gone = false;

  @override
  void notifyListeners() {
    if (!_gone) super.notifyListeners();
  }

  bool get subscribed => user.setting(_subscribedKey) == '1';
  int get credits => int.tryParse(user.setting(_creditsKey) ?? '') ?? 0;

  /// Whether the card [key] describes may go without the signature.
  bool covers(String key) =>
      subscribed || credits > 0 || user.setting(_cardKey) == key;

  Future<void> start() async {
    _updates ??= store.purchaseStream.listen(_onUpdates);
    try {
      if (!await store.isAvailable()) return;
      final found = await store.queryProductDetails({
        kCardPassId,
        kMonthPassId,
      });
      for (final product in found.productDetails) {
        // A subscription comes once per offer; the first is the base one.
        products.putIfAbsent(product.id, () => product);
      }
      notifyListeners();
      await store.restore();
    } on Exception {
      // Offline, or no store: keep what is already known.
    }
  }

  @override
  void dispose() {
    _gone = true;
    _updates?.cancel();
    super.dispose();
  }

  Future<void> buy(String id) async {
    final product = products[id];
    if (product == null) return;
    message = null;
    try {
      // Kept until credited: consumed on its own, a card could be lost if the
      // editor closed before Play answered.
      final sent = await store.buyKept(product);
      if (!sent) message = 'تعذّر بدء عملية الدفع.';
    } on Exception {
      message = 'تعذّر بدء عملية الدفع.';
    }
    notifyListeners();
  }

  Future<void> restore() async {
    message = null;
    try {
      await store.restore();
    } on Exception {
      message = 'تعذّر الوصول إلى Google Play.';
      notifyListeners();
    }
  }

  /// Uses a one-card purchase on [key]; sending that card again is free.
  Future<void> spend(String key) async {
    if (subscribed || user.setting(_cardKey) == key || credits == 0) return;
    await user.setSetting(_cardKey, key);
    await user.setSetting(_creditsKey, '${credits - 1}');
    notifyListeners();
  }

  /// One credit for each order, even when Play hands it over twice.
  Future<void> _credit(PurchaseDetails purchase) async {
    final order = purchase.purchaseID ?? '';
    if (order.isNotEmpty && user.setting(_orderKey) == order) return;
    await user.setSetting(_orderKey, order);
    await user.setSetting(_creditsKey, '${credits + 1}');
  }

  Future<void> _onUpdates(List<PurchaseDetails> purchases) async {
    // A restore lists everything owned, so a missing subscription has ended.
    if (purchases.every((p) => p.status == PurchaseStatus.restored)) {
      await user.setSetting(
        _subscribedKey,
        purchases.any((p) => p.productID == kMonthPassId) ? '1' : '',
      );
    }
    for (final purchase in purchases) {
      // A failed purchase comes without its product.
      if (purchase.status == PurchaseStatus.error) {
        message = 'تعذّر إتمام الدفع. حاول مرة أخرى.';
      }
      final id = purchase.productID;
      if (id != kCardPassId && id != kMonthPassId) continue;
      switch (purchase.status) {
        case PurchaseStatus.purchased || PurchaseStatus.restored:
          if (id == kCardPassId) {
            await _credit(purchase);
            await store.consume(purchase);
          } else {
            await user.setSetting(_subscribedKey, '1');
          }
        case PurchaseStatus.pending:
          message = 'في انتظار إتمام الدفع…';
        case PurchaseStatus.error:
          message = 'تعذّر إتمام الدفع. حاول مرة أخرى.';
        case PurchaseStatus.canceled:
          break;
      }
      if (purchase.pendingCompletePurchase) await store.complete(purchase);
    }
    notifyListeners();
  }
}
