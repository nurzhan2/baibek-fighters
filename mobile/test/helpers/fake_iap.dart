import 'dart:async';

import 'package:baibek_fighters/data/iap_service.dart';

/// Поддельный магазин для тестов: фиксирует порядок вызовов и позволяет эмулировать события стора.
class FakeIap implements IapService {
  final _ctrl = StreamController<IapEvent>();
  final log = <String>[];
  List<IapProduct> products;
  List<IapPurchase> restorable;
  bool available;

  /// Событие, которое стор пришлёт в ответ на `buy`.
  IapEvent? onBuy;

  FakeIap({this.products = const [], this.restorable = const [], this.available = true});

  void emit(IapEvent e) => _ctrl.add(e);

  @override
  Stream<IapEvent> get events => _ctrl.stream;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<List<IapProduct>> loadProducts(Set<String> ids) async => products;

  @override
  Future<void> buy(String productId) async {
    log.add('buy:$productId');
    final e = onBuy ?? IapPurchased(IapPurchase(productId: productId, platform: 'mock', token: 'tok-$productId'));
    scheduleMicrotask(() => _ctrl.add(e));
  }

  @override
  Future<List<IapPurchase>> restore() async {
    log.add('restore');
    return restorable;
  }

  @override
  Future<void> complete(IapPurchase purchase) async => log.add('complete:${purchase.productId}');

  @override
  void dispose() => _ctrl.close();
}
