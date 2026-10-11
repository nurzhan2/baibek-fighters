import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

/// Продукты подписки ИИ (id совпадают со сторами и с docs/API.md §9b).
const kIapMonthly = 'ai_monthly';
const kIapYearly = 'ai_yearly';
const kIapProducts = {kIapMonthly, kIapYearly};

/// Ключ shared_preferences демо-подписки: общий для демо-покупок и демо-репозитория ИИ.
const kDemoSubPrefKey = 'demo_ai_sub';

/// Товар из стора: цена уже отформатирована магазином (валюта и язык пользователя), `rawPrice` — для расчёта «выгоды».
class IapProduct {
  final String id;
  final String price;
  final double? rawPrice;
  final String currency;
  const IapProduct({required this.id, required this.price, this.rawPrice, this.currency = ''});
}

/// Покупка, готовая к проверке на сервере.
class IapPurchase {
  final String productId;
  final String platform; // google | apple | mock
  final String token; // google: purchaseToken; apple: подписанная транзакция/чек
  final bool restored;

  /// Нативный объект стора (PurchaseDetails) — нужен только реализации для `completePurchase`.
  final Object? native;
  const IapPurchase({required this.productId, required this.platform, required this.token, this.restored = false, this.native});
}

sealed class IapEvent {
  const IapEvent();
}

class IapPurchased extends IapEvent {
  final IapPurchase purchase;
  const IapPurchased(this.purchase);
}

/// Оплата ожидает подтверждения (семейный доступ, отложенный платёж и т. п.).
class IapPending extends IapEvent {
  const IapPending();
}

class IapCanceled extends IapEvent {
  const IapCanceled();
}

class IapFailed extends IapEvent {
  final String message;
  const IapFailed([this.message = '']);
}

/// Абстракция над магазином: боевая реализация — `StoreIapService` (in_app_purchase), демо — [DemoIapService].
/// Благодаря ей контроллер подписки тестируется без платформенных каналов.
abstract class IapService {
  /// События покупок. Поток с буфером: покупка, пришедшая до подписки контроллера (незавершённая с прошлого запуска), не теряется.
  Stream<IapEvent> get events;

  Future<bool> isAvailable();
  Future<List<IapProduct>> loadProducts(Set<String> ids);
  Future<void> buy(String productId);

  /// Восстановление: возвращает найденные покупки (пустой список — нечего восстанавливать).
  Future<List<IapPurchase>> restore();

  /// Подтверждает покупку магазину. Вызывается только ПОСЛЕ того, как сервер принял её.
  Future<void> complete(IapPurchase purchase);
  void dispose();
}

/// Демо: покупка имитируется локально (короткая задержка), подписка хранится в shared_preferences.
class DemoIapService implements IapService {
  final Duration delay;
  DemoIapService({this.delay = const Duration(milliseconds: 900)});

  final _ctrl = StreamController<IapEvent>();

  @override
  Stream<IapEvent> get events => _ctrl.stream;

  @override
  Future<bool> isAvailable() async => true;

  /// Стор в демо ничего не знает — приложение берёт цены из статуса (`products[].price`), это и есть проверка запасного пути.
  @override
  Future<List<IapProduct>> loadProducts(Set<String> ids) async => const [];

  @override
  Future<void> buy(String productId) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (_ctrl.isClosed) return;
    _ctrl.add(IapPurchased(IapPurchase(productId: productId, platform: 'mock', token: 'demo-$productId')));
  }

  @override
  Future<List<IapPurchase>> restore() async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final raw = (await SharedPreferences.getInstance()).getString(kDemoSubPrefKey);
    final product = raw?.split('|').first;
    if (product == null || product.isEmpty) return const [];
    return [IapPurchase(productId: product, platform: 'mock', token: 'demo-$product', restored: true)];
  }

  @override
  Future<void> complete(IapPurchase purchase) async {}

  @override
  void dispose() {
    _ctrl.close();
  }
}
