import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/ai_repository.dart';
import '../data/api_client.dart';
import '../data/iap_service.dart';
import '../models/ai_models.dart';
import 'ai_controller.dart';

/// Итог покупки/восстановления для экрана (он показывает локализованное сообщение).
enum PurchaseOutcome { success, restored, nothingToRestore, canceled, pending, failed, storeUnavailable, serverError }

/// Вариант подписки на пейволле: цена из стора, а если стор молчит — из статуса сервера.
class PlanOption {
  final String id;
  final bool isYear;
  final String? storePrice;
  final int fallbackPrice; // тенге
  final int savePercent;
  const PlanOption({required this.id, required this.isYear, this.storePrice, this.fallbackPrice = 0, this.savePercent = 0});
}

/// «Выгода N %»: годовая против 12 месяцев. Считаем от цен стора (если обе в одной валюте), иначе берём серверное значение.
int computeSavePercent({double? monthly, double? yearly, String? monthlyCurrency, String? yearlyCurrency, int serverPercent = 0, int? fallbackMonthly, int? fallbackYearly}) {
  int calc(num m, num y) => m <= 0 || y <= 0 ? 0 : (((1 - y / (m * 12)) * 100).round()).clamp(0, 99);
  if (monthly != null && yearly != null && monthlyCurrency == yearlyCurrency) {
    final v = calc(monthly, yearly);
    if (v > 0) return v;
  }
  if (serverPercent > 0) return serverPercent;
  if (fallbackMonthly != null && fallbackYearly != null) return calc(fallbackMonthly, fallbackYearly);
  return 0;
}

/// Подписка ИИ через In-App Purchase.
/// Порядок (docs/API.md §9b): покупка → purchaseStream → POST /ai/subscription/verify → ТОЛЬКО после ответа сервера
/// `completePurchase` → обновление статуса. Если сервер не принял, покупку не закрываем: стор пришлёт её снова
/// (Google вернёт деньги через 3 дня, если подписку не подтвердили).
class SubscriptionController extends ChangeNotifier {
  final AiController ai;
  final AiRepository repo;
  final IapService iap;
  SubscriptionController(this.ai, this.repo, this.iap) {
    _sub = iap.events.listen(_onEvent);
  }

  StreamSubscription<IapEvent>? _sub;
  bool _disposed = false;

  Map<String, IapProduct> store = {};
  bool storeAvailable = true;
  bool productsLoaded = false;

  /// Идёт покупка/проверка/восстановление — кнопки блокируем, чтобы не списать дважды.
  bool busy = false;
  bool restoring = false;

  /// Пользователь сам начал действие: тихие фоновые доставки (старые транзакции) не должны выкидывать на него ошибки.
  bool _userInitiated = false;

  String selected = kIapYearly; // годовая выбрана заранее — она выгоднее

  PurchaseOutcome? outcome;
  int outcomeSeq = 0; // счётчик: экран реагирует на каждое новое событие, даже если итог тот же
  String outcomeDetail = '';

  void select(String id) {
    selected = id;
    notifyListeners();
  }

  /// Цены из стора. Ошибка стора не должна ломать экран — останутся цены сервера.
  Future<void> loadProducts() async {
    try {
      storeAvailable = await iap.isAvailable();
      if (storeAvailable) {
        store = {for (final p in await iap.loadProducts(kIapProducts)) p.id: p};
      }
    } catch (_) {
      store = {};
    }
    productsLoaded = true;
    notifyListeners();
  }

  /// Два варианта в стабильном порядке (месяц, год). Порядок и набор — от сервера, при его молчании — по умолчанию.
  List<PlanOption> get options {
    final products = ai.status.products;
    final m = products.where((p) => p.id == kIapMonthly).firstOrNull ?? const AiProduct(id: kIapMonthly, period: 'month');
    final y = products.where((p) => p.id == kIapYearly).firstOrNull ?? const AiProduct(id: kIapYearly, period: 'year');
    final sm = store[kIapMonthly];
    final sy = store[kIapYearly];
    final save = computeSavePercent(
      monthly: sm?.rawPrice,
      yearly: sy?.rawPrice,
      monthlyCurrency: sm?.currency,
      yearlyCurrency: sy?.currency,
      serverPercent: y.savePercent,
      fallbackMonthly: m.price,
      fallbackYearly: y.price,
    );
    return [
      PlanOption(id: m.id, isYear: false, storePrice: sm?.price, fallbackPrice: m.price),
      PlanOption(id: y.id, isYear: true, storePrice: sy?.price, fallbackPrice: y.price, savePercent: save),
    ];
  }

  void _emit(PurchaseOutcome o, [String detail = '']) {
    outcome = o;
    outcomeDetail = detail;
    outcomeSeq++;
    notifyListeners();
  }

  Future<void> buy() async {
    if (busy) return;
    if (!storeAvailable) return _emit(PurchaseOutcome.storeUnavailable);
    busy = true;
    _userInitiated = true;
    notifyListeners();
    try {
      await iap.buy(selected);
      // дальше ждём событие из потока: busy снимет _onEvent
    } catch (e) {
      busy = false;
      _userInitiated = false;
      _emit(PurchaseOutcome.failed, e.toString());
    }
  }

  Future<void> _onEvent(IapEvent e) async {
    switch (e) {
      case IapPending():
        busy = false; // оплата отложена — экран сообщит и разблокируется, статус придёт позже через восстановление/вебхук
        if (_userInitiated) _emit(PurchaseOutcome.pending);
      case IapCanceled():
        busy = false;
        if (_userInitiated) _emit(PurchaseOutcome.canceled);
        _userInitiated = false;
      case IapFailed(:final message):
        busy = false;
        if (_userInitiated) _emit(PurchaseOutcome.failed, message);
        _userInitiated = false;
      case IapPurchased(:final purchase):
        await _verify(purchase);
    }
  }

  Future<void> _verify(IapPurchase p) async {
    busy = true;
    notifyListeners();
    try {
      final res = await repo.verifySubscription(p);
      // сервер принял — теперь можно закрывать транзакцию в сторе
      await iap.complete(p);
      await ai.refreshStatus();
      if (_userInitiated) _emit(res.access ? (p.restored ? PurchaseOutcome.restored : PurchaseOutcome.success) : PurchaseOutcome.failed);
    } catch (err) {
      // покупку НЕ закрываем: пришлёт повторно, и мы снова попробуем подтвердить
      if (_userInitiated) _emit(PurchaseOutcome.serverError, err is ApiException ? err.code : '');
    } finally {
      busy = false;
      _userInitiated = false;
      notifyListeners();
    }
  }

  /// «Восстановить покупки»: ищем в сторе и отдаём серверу одним запросом.
  Future<void> restore() async {
    if (busy) return;
    busy = true;
    restoring = true;
    _userInitiated = true;
    notifyListeners();
    try {
      final found = await iap.restore();
      if (found.isEmpty) {
        _emit(PurchaseOutcome.nothingToRestore);
        return;
      }
      final res = await repo.restoreSubscription(found);
      for (final p in found) {
        await iap.complete(p);
      }
      await ai.refreshStatus();
      _emit(res.access ? PurchaseOutcome.restored : PurchaseOutcome.nothingToRestore);
    } on ApiException catch (e) {
      _emit(e.code == 'iap_nothing_to_restore' ? PurchaseOutcome.nothingToRestore : PurchaseOutcome.serverError, e.code);
    } catch (e) {
      _emit(PurchaseOutcome.failed, e.toString());
    } finally {
      busy = false;
      restoring = false;
      _userInitiated = false;
      notifyListeners();
    }
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel(); // иначе события стора придут в уже удалённый контроллер
    super.dispose();
  }
}
