import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/theme/app_colors.dart';
import '../data/repositories.dart';
import '../models/models.dart';

enum SessionStatus { booting, loggedOut, onboarding, ready }

/// Сессия: вход, текущий пользователь и профили, выбранный профиль, язык, конфиг зала.
class SessionController extends ChangeNotifier {
  final AuthRepository auth;
  final GymRepository repo;

  SessionController(this.auth, this.repo);

  SessionStatus status = SessionStatus.booting;
  UserInfo? user;
  List<Profile> profiles = [];
  int? _profileId;
  AppConfig config = const AppConfig();
  int discountPercent = 0;
  String lang = 'ru';
  bool isNewUser = false;

  bool get isReady => status == SessionStatus.ready;
  Locale get locale => Locale(lang);

  int get profileId => _profileId ?? (profiles.isNotEmpty ? profiles.first.id : 0);

  Profile get profile => profiles.firstWhere((p) => p.id == profileId, orElse: () => profiles.first);

  Profile? get ownProfile => profiles.where((p) => !p.isChild).firstOrNull;

  bool get hasChildren => profiles.any((p) => p.isChild);

  /// Запуск приложения: язык, конфиг зала, восстановление сессии.
  Future<void> boot() async {
    final prefs = await SharedPreferences.getInstance();
    lang = prefs.getString('lang') ?? 'ru';
    try {
      config = await repo.config();
      AppColors.applyBrand(primaryHex: config.colorPrimary, accentHex: config.colorAccent);
    } catch (_) {
      // конфиг необязателен — работаем с брендом по умолчанию
    }
    if (await auth.restoreSession()) {
      try {
        await _loadMe();
        return;
      } catch (_) {
        // токены протухли или сервер недоступен — на экран входа
      }
    }
    status = SessionStatus.loggedOut;
    notifyListeners();
  }

  Future<void> _loadMe() async {
    final me = await repo.me();
    user = me.user;
    profiles = me.profiles;
    discountPercent = me.discountPercent;
    if (_profileId == null || !profiles.any((p) => p.id == _profileId)) _profileId = null;
    if (me.user.lang == 'ru' || me.user.lang == 'kk') {
      if (me.user.lang != lang) {
        lang = me.user.lang;
        (await SharedPreferences.getInstance()).setString('lang', lang);
      }
    }
    status = me.user.onboarded ? SessionStatus.ready : SessionStatus.onboarding;
    notifyListeners();
  }

  Future<void> refreshMe() async {
    final me = await repo.me();
    user = me.user;
    profiles = me.profiles;
    discountPercent = me.discountPercent;
    if (!profiles.any((p) => p.id == _profileId)) _profileId = null;
    notifyListeners();
  }

  Future<void> requestOtp(String phone) => auth.requestOtp(phone);

  Future<void> verify(String phone, String code, {String? referralCode}) async {
    final s = await auth.verifyOtp(phone, code, referralCode: referralCode);
    isNewUser = s.isNew;
    await _loadMe();
  }

  Future<void> completeOnboarding(Map<String, dynamic> data) async {
    await repo.onboarding(data);
    await _loadMe();
  }

  void selectProfile(int id) {
    if (id == _profileId) return;
    _profileId = id;
    notifyListeners();
  }

  Future<void> setLang(String value) async {
    lang = value;
    notifyListeners();
    (await SharedPreferences.getInstance()).setString('lang', value);
    if (user != null) {
      try {
        user = await repo.patchMe(lang: value);
      } catch (_) {
        // язык уже применён локально; на сервер уйдёт при следующем изменении
      }
    }
  }

  Future<void> setPush(bool value) async {
    user = await repo.patchMe(pushEnabled: value);
    notifyListeners();
  }

  Future<void> setHideFromLeaderboard(bool value) async {
    user = await repo.patchMe(hideFromLeaderboard: value);
    notifyListeners();
  }

  void replaceProfile(Profile p) {
    profiles = [for (final e in profiles) e.id == p.id ? p : e];
    notifyListeners();
  }

  Future<void> addChild(Map<String, dynamic> data) async {
    final child = await repo.addChild(data);
    profiles = [...profiles, child];
    notifyListeners();
  }

  Future<void> deleteChild(int id) async {
    await repo.deleteChild(id);
    profiles = profiles.where((p) => p.id != id).toList();
    if (_profileId == id) _profileId = null;
    notifyListeners();
  }

  Future<void> logout() async {
    await auth.logout();
    _reset();
  }

  Future<void> deleteAccount() async {
    await auth.deleteAccount();
    _reset();
  }

  /// Вызывается, когда refresh-токен не принят: молча уходим на экран входа.
  void sessionExpired() {
    if (status == SessionStatus.loggedOut) return;
    _reset();
  }

  void _reset() {
    user = null;
    profiles = [];
    _profileId = null;
    status = SessionStatus.loggedOut;
    notifyListeners();
  }
}
