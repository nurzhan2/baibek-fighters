import 'package:flutter/foundation.dart';

/// Разбор «1.2.3», «1.2.3+45», «v1.2», «1.2.3-beta» в [major, minor, patch]; суффикс +build и пре-релиз отбрасываем.
/// Непонятная строка → null (ограничений нет: не блокируем пользователя из-за кривого конфига).
List<int>? parseVersion(String? v) {
  if (v == null) return null;
  var t = v.trim();
  if (t.isEmpty) return null;
  if (t.startsWith('v') || t.startsWith('V')) t = t.substring(1);
  t = t.split('+').first.split('-').first;
  final parts = t.split('.');
  if (parts.isEmpty || parts.length > 3) return null;
  final out = <int>[];
  for (final p in parts) {
    final n = int.tryParse(p.trim());
    if (n == null || n < 0) return null;
    out.add(n);
  }
  while (out.length < 3) {
    out.add(0);
  }
  return out;
}

/// -1 / 0 / 1 — как compareTo. Если любую из версий не разобрать, считаем их равными.
int compareVersions(String a, String b) {
  final x = parseVersion(a), y = parseVersion(b);
  if (x == null || y == null) return 0;
  for (var i = 0; i < 3; i++) {
    if (x[i] != y[i]) return x[i] < y[i] ? -1 : 1;
  }
  return 0;
}

/// Нужно ли принудительное обновление: текущая версия строго ниже минимальной.
/// Пустые/неизвестные значения — ограничений нет.
bool isUpdateRequired(String? current, String? minVersion) {
  if (current == null || minVersion == null) return false;
  if (parseVersion(current) == null || parseVersion(minVersion) == null) return false;
  return compareVersions(current, minVersion) < 0;
}

/// Куда вести кнопку «Обновить»: ссылка из конфига для платформы, иначе страница в сторе по applicationId.
String updateStoreUrl({required TargetPlatform platform, required String appId, String android = '', String ios = ''}) {
  if (platform == TargetPlatform.iOS) {
    if (ios.trim().isNotEmpty) return ios.trim();
    return 'https://apps.apple.com/kz/search?term=Baibek%20Fighters';
  }
  if (android.trim().isNotEmpty) return android.trim();
  return 'https://play.google.com/store/apps/details?id=$appId';
}
