import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import 'iap_service.dart';

/// Боевая реализация поверх `in_app_purchase` (Google Play Billing / App Store).
/// Отдельный файл: тесты и демо не тянут платформенный плагин.
class StoreIapService implements IapService {
  final InAppPurchase _iap;
  final _ctrl = StreamController<IapEvent>();
  final _details = <String, ProductDetails>{};
  StreamSubscription<List<PurchaseDetails>>? _sub;

  /// Не null, пока идёт восстановление: восстановленные покупки копим в корзину и отдаём одним списком.
  List<IapPurchase>? _restoreBucket;

  StoreIapService([InAppPurchase? iap]) : _iap = iap ?? InAppPurchase.instance {
    _sub = _iap.purchaseStream.listen(_onPurchases, onError: (Object e) => _ctrl.add(IapFailed(e.toString())));
  }

  static String get _platform => (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS) ? 'apple' : 'google';

  @override
  Stream<IapEvent> get events => _ctrl.stream;

  IapPurchase _wrap(PurchaseDetails p) => IapPurchase(
        productId: p.productID,
        platform: _platform,
        // google — purchaseToken; apple — serverVerificationData (подписанная транзакция StoreKit 2 либо чек StoreKit 1)
        token: p.verificationData.serverVerificationData,
        restored: p.status == PurchaseStatus.restored,
        native: p,
      );

  void _onPurchases(List<PurchaseDetails> list) {
    for (final p in list) {
      switch (p.status) {
        case PurchaseStatus.pending:
          _ctrl.add(const IapPending());
        case PurchaseStatus.purchased:
          _ctrl.add(IapPurchased(_wrap(p)));
        case PurchaseStatus.restored:
          final bucket = _restoreBucket;
          bucket != null ? bucket.add(_wrap(p)) : _ctrl.add(IapPurchased(_wrap(p)));
        case PurchaseStatus.canceled:
          _ctrl.add(const IapCanceled());
          _finish(p);
        case PurchaseStatus.error:
          _ctrl.add(IapFailed(p.error?.message ?? ''));
          _finish(p);
      }
    }
  }

  /// Неуспешные транзакции нужно закрыть, иначе iOS будет присылать их при каждом запуске.
  void _finish(PurchaseDetails p) {
    if (p.pendingCompletePurchase) _iap.completePurchase(p);
  }

  @override
  Future<bool> isAvailable() => _iap.isAvailable();

  @override
  Future<List<IapProduct>> loadProducts(Set<String> ids) async {
    final res = await _iap.queryProductDetails(ids);
    for (final d in res.productDetails) {
      _details[d.id] = d;
    }
    return [for (final d in res.productDetails) IapProduct(id: d.id, price: d.price, rawPrice: d.rawPrice, currency: d.currencyCode)];
  }

  @override
  Future<void> buy(String productId) async {
    var d = _details[productId];
    if (d == null) {
      await loadProducts({productId});
      d = _details[productId];
    }
    if (d == null) throw StateError('product_not_found');
    // подписки в in_app_purchase покупаются тем же вызовом, что и непотребляемые товары
    final started = await _iap.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: d));
    if (!started) throw StateError('purchase_not_started');
  }

  @override
  Future<List<IapPurchase>> restore() async {
    final bucket = _restoreBucket = <IapPurchase>[];
    try {
      await _iap.restorePurchases();
      // восстановленные покупки приходят в purchaseStream асинхронно и без маркера «конец» — ждём разумное время
      await Future<void>.delayed(const Duration(milliseconds: 2500));
    } finally {
      _restoreBucket = null;
    }
    return bucket;
  }

  @override
  Future<void> complete(IapPurchase purchase) async {
    final n = purchase.native;
    if (n is PurchaseDetails && n.pendingCompletePurchase) await _iap.completePurchase(n);
  }

  @override
  void dispose() {
    _sub?.cancel();
    _ctrl.close();
  }
}
