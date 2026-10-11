import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_version.dart';
import '../core/config.dart';
import '../core/theme/app_colors.dart';
import '../core/widgets/photo.dart';
import '../data/api_client.dart';
import '../data/repositories.dart';
import '../models/models.dart';

enum SessionStatus { booting, loggedOut, onboarding, ready }

/// Сессия: вход, текущий пользователь и профили, выбранный профиль, язык, конфиг зала.
/// Конфиг из админки (s9): сначала из кэша на устройстве (мгновенно и офлайн), затем с сервера по ETag —
/// при запуске, при возврате в приложение и раз в [AppConfig.refreshMinutes].
class SessionController extends ChangeNotifier {
  final AuthRepository auth;
  final GymRepository repo;

  SessionController(this.auth, this.repo);

  static const _kConfig = 'app_config_json';
  static const _kEtag = 'app_config_etag';
  String? _configEtag;
  Timer? _configTimer;
  bool _disposed = false;

  /// Палитра сменилась уже после запуска — перерисовать всё дерево (не-const виджеты читают AppColors заново).
  void Function()? onBrandChanged;

  SessionStatus status = SessionStatus.booting;
  UserInfo? user;
  List<Profile> profiles = [];
  int? _profileId;
  AppConfig config = const AppConfig();
  int discountPercent = 0;
  String lang = 'ru';
  bool isNewUser = false;

  /// Версия установленного приложения (1.0.0). null — не определена (демо, тесты) → обновление не требуем.
  String? appVersion;

  /// Актуальная версия документов из /me (если сервер прислал); запасной вариант — из конфига.
  String meLegalVersion = '';

  /// Шит «Обновились документы» показываем один раз за запуск.
  bool consentPrompted = false;

  String get legalVersion => meLegalVersion.isNotEmpty ? meLegalVersion : config.legalVersion;

  /// Версия ниже `app.min_version` из конфига — приложение закрывается экраном «Обновите приложение».
  /// Нет сети/поля/версии — false: из-за связи пользователя не блокируем.
  bool get updateRequired => !kDemoMode && isUpdateRequired(appVersion, config.minVersion);

  /// Нужно подтвердить обновлённые документы (после входа).
  bool get needsConsent => user != null && !user!.consentOk;

  String get updateUrl => updateStoreUrl(
        platform: defaultTargetPlatform,
        appId: 'kz.baibekfighters.app',
        android: config.updateUrlAndroid,
        ios: config.updateUrlIos,
      );

  bool get isReady => status == SessionStatus.ready;
  Locale get locale => Locale(lang);

  int get profileId => _profileId ?? (profiles.isNotEmpty ? profiles.first.id : 0);

  // пустой список возможен на миг при выходе (старый экран ещё достраивается) — не падаем
  Profile get profile => profiles.firstWhere((p) => p.id == profileId,
      orElse: () => profiles.isNotEmpty ? profiles.first : const Profile(id: 0));

  Profile? get ownProfile => profiles.where((p) => !p.isChild).firstOrNull;

  bool get hasChildren => profiles.any((p) => p.isChild);

  /// Запуск приложения: язык, конфиг зала, восстановление сессии.
  Future<void> boot() async {
    final prefs = await SharedPreferences.getInstance();
    lang = prefs.getString('lang') ?? 'ru';
    if (!kDemoMode) unawaited(_loadAppVersion());
    // есть кэш — стартуем сразу с ним, свежий конфиг подтянется в фоне; нет — ждём сервер (или бренд по умолчанию)
    if (_loadCachedConfig(prefs)) {
      unawaited(refreshConfig());
    } else {
      await refreshConfig();
    }
    _scheduleConfigRefresh();
    if (await auth.restoreSession()) {
      // на запуске сети может не быть секунду-другую — пробуем трижды, прежде чем отправлять на вход
      for (var attempt = 0; attempt < 3; attempt++) {
        try {
          await _loadMe();
          return;
        } on ApiException catch (e) {
          if (!e.isNetwork && e.status < 500) break; // токены не приняты — на экран входа
          if (attempt < 2) await Future<void>.delayed(const Duration(seconds: 2));
        } catch (_) {
          break;
        }
      }
    }
    status = SessionStatus.loggedOut;
    notifyListeners();
  }

  /// Версия приложения нужна только для проверки минимальной; не ждём её на старте (канал платформы может задержаться).
  Future<void> _loadAppVersion() async {
    try {
      appVersion = (await PackageInfo.fromPlatform()).version;
      if (!_disposed && updateRequired) notifyListeners(); // роутер уведёт на экран обновления
    } catch (_) {
      appVersion = null; // не смогли узнать версию — не блокируем
    }
  }

  Future<void> _loadMe() async {
    final me = await repo.me();
    user = me.user;
    profiles = me.profiles;
    discountPercent = me.discountPercent;
    if (me.legalVersion.isNotEmpty) meLegalVersion = me.legalVersion;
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

  Future<void> verify(String phone, String code, {String? referralCode, bool consent = false}) async {
    final s = await auth.verifyOtp(phone, code, referralCode: referralCode, consent: consent, consentVersion: legalVersion);
    isNewUser = s.isNew;
    // код уже погашен, токены сохранены: при сетевом сбое повторяем загрузку, а не просим новый код
    for (var attempt = 0;; attempt++) {
      try {
        await _loadMe();
        return;
      } on ApiException catch (e) {
        if (!e.isNetwork || attempt >= 2) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 800));
      }
    }
  }

  /// Подтверждение обновлённых документов (шит «Обновились документы»).
  Future<void> acceptConsent() async {
    await repo.acceptConsent(legalVersion);
    if (user != null) user = user!.copyWith(consentOk: true);
    notifyListeners();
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

  /// Отписка устройства от пушей: вызывается ДО сброса токенов, иначе запрос уйдёт без авторизации.
  Future<void> Function()? beforeLogout;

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

  Future<void> _unsubscribePush() async {
    try {
      await beforeLogout?.call().timeout(const Duration(seconds: 3));
    } catch (_) {} // выход важнее отписки
  }

  Future<void> logout() async {
    await _unsubscribePush();
    await auth.logout();
    _reset();
  }

  Future<void> deleteAccount() async {
    await _unsubscribePush();
    await auth.deleteAccount();
    _reset();
  }

  /// Вызывается, когда refresh-токен не принят: молча уходим на экран входа.
  void sessionExpired() {
    if (status == SessionStatus.loggedOut) return;
    auth.onSessionExpired();
    _reset();
  }

  // ---------- конфиг зала (CMS) ----------
  bool _loadCachedConfig(SharedPreferences prefs) {
    final raw = prefs.getString(_kConfig);
    if (raw == null) return false;
    try {
      _applyConfig(AppConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>), initial: true);
      _configEtag = prefs.getString(_kEtag);
      return true;
    } catch (_) {
      prefs.remove(_kConfig); // битый кэш — просто скачаем заново
      return false;
    }
  }

  /// Переспрашивает сервер; при 304 ничего не качает. true — конфиг изменился.
  Future<bool> refreshConfig() async {
    try {
      final res = await repo.appConfig(etag: _configEtag);
      if (_disposed || res.notModified) return false;
      final cfg = AppConfig.fromJson(res.json!);
      _configEtag = res.etag;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kConfig, jsonEncode(res.json));
      if (res.etag != null) await prefs.setString(_kEtag, res.etag!);
      _applyConfig(cfg, initial: status == SessionStatus.booting);
      notifyListeners();
      _scheduleConfigRefresh();
      return true;
    } catch (_) {
      return false;
    }
  }

  void _applyConfig(AppConfig cfg, {bool initial = false}) {
    config = cfg;
    PhotoSlots.update(cfg.slots);
    final changed = AppColors.applyBrand(BrandPalette.fromJson(cfg.palette));
    if (changed && !initial) onBrandChanged?.call();
  }

  void _scheduleConfigRefresh() {
    _configTimer?.cancel();
    if (_disposed) return;
    _configTimer = Timer.periodic(Duration(minutes: config.refreshMinutes), (_) => refreshConfig());
  }

  @override
  void dispose() {
    _disposed = true;
    _configTimer?.cancel();
    super.dispose();
  }

  void _reset() {
    user = null;
    profiles = [];
    _profileId = null;
    status = SessionStatus.loggedOut;
    notifyListeners();
  }
}
