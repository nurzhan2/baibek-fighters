import 'dart:typed_data';

import '../models/models.dart';

/// Ответ /app/config: новый JSON или «не изменилось» (304 по ETag — трафик не тратится).
class ConfigFetch {
  final Map<String, dynamic>? json;
  final String? etag;
  const ConfigFetch({this.json, this.etag});
  bool get notModified => json == null;
}

/// Вход, сессия, выход. Реализации: [ApiAuthRepository], [DemoAuthRepository].
abstract class AuthRepository {
  /// Есть ли сохранённая сессия (токены или демо).
  Future<bool> restoreSession();
  Future<void> requestOtp(String phone);
  Future<AuthSession> verifyOtp(String phone, String code, {String? referralCode, bool consent = false, String? consentVersion});
  Future<void> logout();
  Future<void> deleteAccount();
}

/// Все данные клиента. Реализации: [ApiGymRepository] (по docs/API.md) и [DemoGymRepository] (моки).
abstract class GymRepository {
  bool get isDemo => false;

  // профиль
  /// Конфиг из админки. [etag] — версия из кэша; если не менялась, сервер отвечает 304.
  Future<ConfigFetch> appConfig({String? etag});
  Future<MeData> me();

  /// Подтверждение новой версии документов (POST /me/consent). В демо — ничего не делает.
  Future<void> acceptConsent(String version) async {}

  /// «Скачать мои данные» (GET /me/export) → JSON-текст. null — недоступно (демо).
  Future<String?> exportMyData() async => null;
  Future<UserInfo> patchMe({String? lang, bool? pushEnabled, bool? hideFromLeaderboard});
  Future<Profile> onboarding(Map<String, dynamic> data);
  Future<Profile> updateProfile(Profile profile, Map<String, dynamic> data);
  Future<Profile> uploadAvatar(int profileId, Uint8List bytes, String filename);
  Future<Profile> addChild(Map<String, dynamic> data);
  Future<void> deleteChild(int id);

  // главная и QR
  Future<HomeData> home(int profileId);
  Future<QrToken> qr(int profileId);

  // каталог
  Future<List<Section>> sections();
  Future<List<Trainer>> trainers();
  Future<List<ScheduleItem>> schedule({required String from, required String to, int? sectionId, int? trainerId, int? profileId});
  Future<List<Plan>> plans({int? sectionId});

  // абонементы и оплата
  Future<List<Membership>> memberships(int profileId);
  Future<Membership> membership(int id);
  Future<PaymentResult> pay(int planId, int profileId);
  Future<List<Payment>> payments(int profileId);

  // посещения, стрик, геймификация
  Future<AttendancePage> attendances(int profileId, {int limit = 50, int offset = 0});
  Future<void> rate(int attendanceId, int stars, String comment);
  Future<List<Achievement>> achievements(int profileId);
  Future<Leaderboard> leaderboard({int? sectionId, String? month, int? profileId});

  // запись
  Future<Booking> book(int slotId, String date, int profileId);
  Future<List<Booking>> bookings(int profileId);
  Future<void> cancelBooking(int id);

  // новости, уведомления, устройства
  Future<List<NewsItem>> news();
  Future<({int unread, List<AppNotification> items})> notifications({int limit = 50, int offset = 0});
  Future<void> markRead(int id);
  Future<void> readAll();
  Future<void> registerDevice(String token, String platform);
  Future<void> unregisterDevice(String token);

  // рефералы, пробное, прогресс
  Future<ReferralInfo> referral();
  Future<int> applyReferral(String code);
  Future<void> trialRequest({required String name, String? phone, int? sectionId, String? comment});
  Future<WeightData> weight(int profileId);
  Future<void> addWeight(int profileId, {required double weightKg, String? date, Map<String, double>? measurements, String? note});
  Future<void> deleteWeight(int id);
  Future<TargetResult> setTarget(int profileId, {double? targetWeightKg, String? targetDate, String? weightClass});

  /// Только демо: имитация скана администратором. В боевом режиме отметку ставит сканер зала.
  Future<void> simulateScan(int profileId) async {}
}
