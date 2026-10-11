import 'dart:convert';
import 'dart:typed_data';

import '../models/client_features.dart';
import '../models/models.dart';
import 'api_client.dart';
import 'repositories.dart';

List<Map<String, dynamic>> _items(dynamic res) => ((res['items'] as List?) ?? const []).cast<Map<String, dynamic>>();

class ApiAuthRepository implements AuthRepository {
  final ApiClient api;
  ApiAuthRepository(this.api);

  @override
  Future<bool> restoreSession() async => (await api.tokens.refresh) != null;

  @override
  Future<void> requestOtp(String phone) async {
    await api.post('/auth/otp/request', body: {'phone': phone}, auth: false);
  }

  @override
  Future<AuthSession> verifyOtp(String phone, String code, {String? referralCode, bool consent = false, String? consentVersion}) async {
    final res = await api.post('/auth/otp/verify',
        body: {
          'phone': phone,
          'code': code,
          if (referralCode != null && referralCode.isNotEmpty) 'referral_code': referralCode,
          // согласие с документами; версию берём из конфига (пусто — не шлём, бэкенд подставит текущую)
          if (consent) 'consent': true,
          if (consent && consentVersion != null && consentVersion.isNotEmpty) 'consent_version': consentVersion,
        },
        auth: false);
    await api.tokens.save(res['access_token'] as String, res['refresh_token'] as String);
    await api.clearCache(); // вошли (возможно, другим номером) — офлайн-кэш прошлого пользователя не показываем
    return AuthSession(res['is_new'] == true, UserInfo.fromJson(res['user'] as Map<String, dynamic>));
  }

  @override
  Future<void> logout() async {
    try {
      await api.post('/auth/logout');
    } catch (_) {
      // токен мог уже протухнуть — всё равно выходим локально
    }
    await api.tokens.clear();
    await api.clearCache();
  }

  @override
  Future<void> deleteAccount() async {
    await api.delete('/me');
    await api.tokens.clear();
    await api.clearCache();
  }

  @override
  Future<void> onSessionExpired() => api.clearCache();
}

class ApiGymRepository extends GymRepository {
  final ApiClient api;
  ApiGymRepository(this.api);

  Map<String, dynamic> _pid(int? id) => {'profile_id': id};

  @override
  Future<ConfigFetch> appConfig({String? etag}) async {
    final (json, tag) = await api.getIfChanged('/app/config', etag);
    return ConfigFetch(json: json, etag: tag);
  }

  @override
  Future<MeData> me() async => MeData.fromJson(await api.get('/me') as Map<String, dynamic>);

  @override
  Future<void> acceptConsent(String version) async {
    await api.post('/me/consent', body: {'version': version});
  }

  @override
  Future<String?> exportMyData() async => const JsonEncoder.withIndent('  ').convert(await api.get('/me/export'));

  @override
  Future<UserInfo> patchMe({String? lang, bool? pushEnabled, bool? hideFromLeaderboard}) async {
    final res = await api.patch('/me', body: {
      'lang': ?lang,
      'push_enabled': ?pushEnabled,
      'hide_from_leaderboard': ?hideFromLeaderboard,
    });
    return UserInfo.fromJson(res as Map<String, dynamic>);
  }

  @override
  Future<Profile> onboarding(Map<String, dynamic> data) async {
    final res = await api.post('/me/onboarding', body: data);
    return Profile.fromJson(res['profile'] as Map<String, dynamic>);
  }

  @override
  Future<Profile> updateProfile(Profile profile, Map<String, dynamic> data) async {
    final res = profile.isChild
        ? await api.patch('/profiles/${profile.id}', body: data)
        : await api.patch('/me/profile', body: data, query: _pid(profile.id));
    return Profile.fromJson(res as Map<String, dynamic>);
  }

  @override
  Future<Profile> uploadAvatar(int profileId, Uint8List bytes, String filename) async =>
      Profile.fromJson(await api.upload('/me/avatar', bytes, filename, query: _pid(profileId)) as Map<String, dynamic>);

  @override
  Future<Profile> addChild(Map<String, dynamic> data) async => Profile.fromJson(await api.post('/profiles', body: data) as Map<String, dynamic>);

  @override
  Future<void> deleteChild(int id) async {
    await api.delete('/profiles/$id');
  }

  @override
  Future<HomeData> home(int profileId) async => HomeData.fromJson(await api.get('/home', query: _pid(profileId)) as Map<String, dynamic>);

  @override
  Future<QrToken> qr(int profileId) async => QrToken.fromJson(await api.get('/me/qr', query: _pid(profileId)) as Map<String, dynamic>);

  @override
  Future<List<Section>> sections() async => _items(await api.get('/sections')).map(Section.fromJson).toList();

  @override
  Future<List<Trainer>> trainers() async {
    final res = await api.get('/trainers');
    final list = res is List ? res.cast<Map<String, dynamic>>() : _items(res);
    return list.map(Trainer.fromJson).toList();
  }

  @override
  Future<List<ScheduleItem>> schedule({required String from, required String to, int? sectionId, int? trainerId, int? profileId}) async {
    final res = await api.get('/schedule', query: {'from': from, 'to': to, 'section_id': sectionId, 'trainer_id': trainerId, 'profile_id': profileId});
    return _items(res).map(ScheduleItem.fromJson).toList();
  }

  @override
  Future<List<Plan>> plans({int? sectionId}) async => _items(await api.get('/plans', query: {'section_id': sectionId})).map(Plan.fromJson).toList();

  @override
  Future<List<Membership>> memberships(int profileId) async =>
      _items(await api.get('/memberships', query: _pid(profileId))).map(Membership.fromJson).toList();

  @override
  Future<Membership> membership(int id) async => Membership.fromJson(await api.get('/memberships/$id') as Map<String, dynamic>);

  @override
  Future<PaymentResult> pay(int planId, int profileId, {String? promoCode}) async {
    final res = await api.post('/payments', body: {
      'plan_id': planId,
      'profile_id': profileId,
      if (promoCode != null && promoCode.isNotEmpty) 'promo_code': promoCode,
    });
    return PaymentResult(
      Payment.fromJson(res['payment'] as Map<String, dynamic>),
      res['redirect_url'] as String?,
      res['membership'] == null ? null : Membership.fromJson(res['membership'] as Map<String, dynamic>),
    );
  }

  @override
  Future<List<Payment>> payments(int profileId) async => _items(await api.get('/payments', query: _pid(profileId))).map(Payment.fromJson).toList();

  @override
  Future<AttendancePage> attendances(int profileId, {int limit = 50, int offset = 0}) async {
    final res = await api.get('/attendances', query: {'profile_id': profileId, 'limit': limit, 'offset': offset});
    return AttendancePage((res['total'] as num?)?.toInt() ?? 0, _items(res).map(Attendance.fromJson).toList());
  }

  @override
  Future<void> rate(int attendanceId, int stars, String comment) async {
    await api.post('/attendances/$attendanceId/rating', body: {'stars': stars, 'comment': comment});
  }

  @override
  Future<void> dismissRating(int attendanceId) async {
    await api.post('/attendances/$attendanceId/rating/dismiss');
  }

  @override
  Future<PromoQuote> promoCheck(int planId, String code) async =>
      PromoQuote.fromJson(await api.post('/promo/check', body: {'code': code, 'plan_id': planId}) as Map<String, dynamic>);

  @override
  Future<Gift> buyGift({required int planId, required String recipientName, required String recipientPhone, String message = '', String? promoCode}) async {
    final res = await api.post('/gifts', body: {
      'plan_id': planId,
      'recipient_name': recipientName,
      'recipient_phone': recipientPhone,
      'message': message,
      if (promoCode != null && promoCode.isNotEmpty) 'promo_code': promoCode,
    });
    return Gift.fromJson(res['gift'] as Map<String, dynamic>);
  }

  @override
  Future<GiftsData> gifts() async => GiftsData.fromJson(await api.get('/gifts') as Map<String, dynamic>);

  @override
  Future<Gift> giftPreview(String code) async => Gift.fromJson(await api.get('/gifts/${Uri.encodeComponent(code.trim())}') as Map<String, dynamic>);

  @override
  Future<Membership> redeemGift(String code, int profileId) async {
    final res = await api.post('/gifts/redeem', body: {'code': code.trim(), 'profile_id': profileId});
    return Membership.fromJson(res['membership'] as Map<String, dynamic>);
  }

  @override
  Future<TournamentList> tournaments() async => TournamentList.fromJson(await api.get('/tournaments') as Map<String, dynamic>);

  @override
  Future<Tournament> tournament(int id) async => Tournament.fromJson(await api.get('/tournaments/$id') as Map<String, dynamic>);

  @override
  Future<void> applyTournament(int id, int profileId, {String weightClass = '', String note = ''}) async {
    await api.post('/tournaments/$id/apply', body: {'profile_id': profileId, 'weight_class': weightClass, 'note': note});
  }

  @override
  Future<void> withdrawTournament(int id, int profileId) async {
    await api.delete('/tournaments/$id/apply', query: {'profile_id': profileId});
  }

  @override
  Future<ResultsBoard> results() async => ResultsBoard.fromJson(await api.get('/results') as Map<String, dynamic>);

  @override
  Future<Medals> medals(int profileId) async => Medals.fromJson(await api.get('/medals', query: _pid(profileId)) as Map<String, dynamic>);

  @override
  Future<List<FamilyMember>> family() async => _items(await api.get('/family')).map(FamilyMember.fromJson).toList();

  @override
  Future<List<Achievement>> achievements(int profileId) async =>
      _items(await api.get('/achievements', query: _pid(profileId))).map(Achievement.fromJson).toList();


  @override
  Future<Leaderboard> leaderboard({int? sectionId, String? month, int? profileId}) async => Leaderboard.fromJson(
      await api.get('/leaderboard', query: {'section_id': sectionId, 'month': month, 'profile_id': profileId}) as Map<String, dynamic>);

  @override
  Future<Booking> book(int slotId, String date, int profileId) async =>
      Booking.fromJson(await api.post('/bookings', body: {'slot_id': slotId, 'date': date, 'profile_id': profileId}) as Map<String, dynamic>);

  @override
  Future<List<Booking>> bookings(int profileId) async => _items(await api.get('/bookings', query: _pid(profileId))).map(Booking.fromJson).toList();

  @override
  Future<void> cancelBooking(int id) async {
    await api.delete('/bookings/$id');
  }

  @override
  Future<List<NewsItem>> news() async => _items(await api.get('/news')).map(NewsItem.fromJson).toList();

  @override
  Future<({int unread, List<AppNotification> items})> notifications({int limit = 50, int offset = 0}) async {
    final res = await api.get('/notifications', query: {'limit': limit, 'offset': offset});
    return (unread: (res['unread'] as num?)?.toInt() ?? 0, items: _items(res).map(AppNotification.fromJson).toList());
  }

  @override
  Future<void> markRead(int id) async {
    await api.post('/notifications/$id/read');
  }

  @override
  Future<void> readAll() async {
    await api.post('/notifications/read-all');
  }

  @override
  Future<void> registerDevice(String token, String platform) async {
    await api.post('/devices', body: {'token': token, 'platform': platform});
  }

  @override
  Future<void> unregisterDevice(String token) async {
    await api.delete('/devices/${Uri.encodeComponent(token)}');
  }

  @override
  Future<ReferralInfo> referral() async => ReferralInfo.fromJson(await api.get('/referral') as Map<String, dynamic>);

  @override
  Future<int> applyReferral(String code) async {
    final res = await api.post('/referral/apply', body: {'code': code});
    return (res['discount_percent'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<void> trialRequest({required String name, String? phone, int? sectionId, String? comment}) async {
    await api.post('/trial-requests', body: {
      'name': name,
      if (phone != null && phone.isNotEmpty) 'phone': phone,
      'section_id': ?sectionId,
      'comment': comment ?? '',
    });
  }

  @override
  Future<WeightData> weight(int profileId) async => WeightData.fromJson(await api.get('/progress/weight', query: _pid(profileId)) as Map<String, dynamic>);

  @override
  Future<void> addWeight(int profileId, {required double weightKg, String? date, Map<String, double>? measurements, String? note}) async {
    await api.post('/progress/weight', body: {
      'weight_kg': weightKg,
      'date': ?date,
      'measurements': measurements ?? const {},
      'note': note ?? '',
      'profile_id': profileId,
    });
  }

  @override
  Future<void> deleteWeight(int id) async {
    await api.delete('/progress/weight/$id');
  }

  @override
  Future<TargetResult> setTarget(int profileId, {double? targetWeightKg, String? targetDate, String? weightClass}) async {
    final res = await api.put('/progress/target', body: {
      'target_weight_kg': targetWeightKg,
      'target_date': targetDate,
      'weight_class': weightClass,
      'profile_id': profileId,
    });
    return TargetResult.fromJson(res as Map<String, dynamic>);
  }
}
