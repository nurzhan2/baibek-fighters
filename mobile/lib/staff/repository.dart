import '../data/api_client.dart';
import '../models/client_features.dart';
import 'models.dart';

/// Всё, что нужно приложению сотрудника. Боевая реализация — [ApiStaffRepository] (/api/v1/staff/*),
/// демо — `DemoStaffRepository` (локальные данные, без бэкенда).
abstract class StaffRepository {
  Future<StaffUser?> restore();
  Future<StaffUser> login(String login, String password);
  Future<void> logout();

  /// [requestId] — один на попытку отметки: повтор после обрыва связи вернёт тот же результат, а не «уже отмечен».
  Future<ScanResult> scan(String token, {int? sectionId, required String requestId});
  Future<ScanResult> checkin(int profileId, {int? sectionId, required String requestId});

  Future<List<StaffClient>> searchClients(String q);
  Future<StaffClient> createClient({required String phone, required String name});
  Future<StaffClient> addChild(int parentId, {required String name});
  Future<ClientCard> client(int id);
  Future<StaffNote> addNote(int profileId, String text);

  Future<List<SalePlan>> plans();
  Future<Receipt> sell({required int profileId, required int planId, required String method, int? amount, String comment = '', required String requestId, String? promoCode});

  /// s18: проверка промокода до продажи — сумму со скидкой считает сервер.
  Future<PromoQuote> checkPromo({required int planId, required String code, int? profileId});

  Future<TodayData> today();
  Future<ClassesDay> classes();
  Future<Roster> roster(int slotId);
  Future<List<MarkResult>> markClass(int slotId, List<int> profileIds, {required String requestId});
}

class ApiStaffRepository implements StaffRepository {
  final ApiClient api;
  ApiStaffRepository(this.api);

  Map<String, dynamic> _m(dynamic v) => v as Map<String, dynamic>;

  @override
  Future<StaffUser?> restore() async {
    if (await api.tokens.access == null && await api.tokens.refresh == null) return null;
    try {
      return StaffUser.fromJson(_m(await api.get('/staff/me')));
    } on ApiException catch (e) {
      if (e.isUnauthorized || e.status == 403) {
        await api.tokens.clear();
        return null;
      }
      rethrow; // сеть — оставляем токены, экран покажет повтор
    }
  }

  @override
  Future<StaffUser> login(String login, String password) async {
    final res = _m(await api.post('/staff/auth/login', body: {'login': login.trim(), 'password': password}, auth: false));
    await api.tokens.save(res['access_token'] as String, res['refresh_token'] as String);
    return StaffUser.fromJson(_m(res['staff']));
  }

  @override
  Future<void> logout() async {
    try {
      await api.post('/staff/auth/logout');
    } catch (_) {
      // офлайн — токены всё равно стираем на устройстве
    }
    await api.tokens.clear();
  }

  @override
  Future<ScanResult> scan(String token, {int? sectionId, required String requestId}) async => ScanResult.fromJson(_m(await api.post('/staff/scan',
      body: {'token': token, 'section_id': ?sectionId, 'request_id': requestId}, timeout: const Duration(seconds: 12))));

  @override
  Future<ScanResult> checkin(int profileId, {int? sectionId, required String requestId}) async => ScanResult.fromJson(_m(await api.post('/staff/checkin',
      body: {'profile_id': profileId, 'section_id': ?sectionId, 'request_id': requestId}, timeout: const Duration(seconds: 12))));

  @override
  Future<List<StaffClient>> searchClients(String q) async =>
      ((_m(await api.get('/staff/clients', query: {'q': q}))['items'] as List?) ?? const []).cast<Map<String, dynamic>>().map(StaffClient.fromJson).toList();

  @override
  Future<StaffClient> createClient({required String phone, required String name}) async =>
      StaffClient.fromJson(_m(await api.post('/staff/clients', body: {'phone': phone, 'name': name})));

  @override
  Future<StaffClient> addChild(int parentId, {required String name}) async =>
      StaffClient.fromJson(_m(await api.post('/staff/clients/$parentId/children', body: {'name': name})));

  @override
  Future<ClientCard> client(int id) async => ClientCard.fromJson(_m(await api.get('/staff/clients/$id')));

  @override
  Future<StaffNote> addNote(int profileId, String text) async =>
      StaffNote.fromJson(_m(await api.post('/staff/clients/$profileId/notes', body: {'text': text})));

  @override
  Future<List<SalePlan>> plans() async =>
      ((_m(await api.get('/staff/plans'))['items'] as List?) ?? const []).cast<Map<String, dynamic>>().map(SalePlan.fromJson).toList();

  @override
  Future<Receipt> sell({required int profileId, required int planId, required String method, int? amount, String comment = '', required String requestId, String? promoCode}) async =>
      Receipt.fromJson(_m(await api.post('/staff/sales', body: {
        'profile_id': profileId,
        'plan_id': planId,
        'method': method,
        'amount': ?amount,
        'comment': comment,
        'request_id': requestId,
        if (promoCode != null && promoCode.isNotEmpty) 'promo_code': promoCode,
      })));

  @override
  Future<PromoQuote> checkPromo({required int planId, required String code, int? profileId}) async =>
      PromoQuote.fromJson(_m(await api.post('/staff/promo/check', body: {'code': code, 'plan_id': planId, 'profile_id': ?profileId})));

  @override
  Future<TodayData> today() async => TodayData.fromJson(_m(await api.get('/staff/today')));

  @override
  Future<ClassesDay> classes() async => ClassesDay.fromJson(_m(await api.get('/staff/classes')));

  @override
  Future<Roster> roster(int slotId) async => Roster.fromJson(_m(await api.get('/staff/classes/$slotId')));

  @override
  Future<List<MarkResult>> markClass(int slotId, List<int> profileIds, {required String requestId}) async {
    final res = _m(await api.post('/staff/classes/$slotId/mark', body: {'profile_ids': profileIds, 'request_id': requestId}));
    return ((res['results'] as List?) ?? const []).cast<Map<String, dynamic>>().map(MarkResult.fromJson).toList();
  }
}
