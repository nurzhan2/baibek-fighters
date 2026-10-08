import 'package:flutter/material.dart';

/// Все цвета приложения — только отсюда (ТЗ, раздел 2).
class AppColors {
  AppColors._();

  static const bg = Color(0xFF0B0B0D);
  static const card = Color(0xFF16161A);
  static const cardHigh = Color(0xFF1F1F25);
  static const border = Color(0xFF2A2A31);
  // фирменные цвета зала приходят из админки (`/config`) и подменяются на старте — см. applyBrand
  static Color primary = _defaultPrimary;
  static Color primaryDark = _defaultPrimaryDark;
  static Color gold = _defaultGold;
  static const _defaultPrimary = Color(0xFFE10600);
  static const _defaultPrimaryDark = Color(0xFF9E0400);
  static const _defaultGold = Color(0xFFF5B301);
  static const text = Color(0xFFFFFFFF);
  static const textSecondary = Color(0xFF9A9AA5);
  static const success = Color(0xFF22C55E);
  static const warning = Color(0xFFF59E0B);
  static const danger = Color(0xFFEF4444);
  static const frozen = Color(0xFF38BDF8);
  static const flame = Color(0xFFFF7A18);

  static const beltColors = <String, Color>{
    'white': Color(0xFFF2F2F2),
    'yellow': Color(0xFFFACC15),
    'orange': Color(0xFFFB923C),
    'green': Color(0xFF22C55E),
    'blue': Color(0xFF3B82F6),
    'brown': Color(0xFF92400E),
    'black': Color(0xFF3A3A42),
  };

  /// Цвет секции приходит с сервера в виде «#RRGGBB».
  static Color parse(String? hex, [Color? fallback]) {
    fallback ??= primary;
    if (hex == null || hex.isEmpty) return fallback;
    var h = hex.replaceAll('#', '');
    if (h.length == 6) h = 'FF$h';
    final v = int.tryParse(h, radix: 16);
    return v == null ? fallback : Color(v);
  }

  /// Подставляет цвета из настроек зала (#RRGGBB). Пустое/битое значение — цвета по ТЗ.
  /// Тёмный оттенок кнопок считаем сами, чтобы админу хватало одного поля.
  static void applyBrand({String? primaryHex, String? accentHex}) {
    primary = _valid(primaryHex) ? parse(primaryHex) : _defaultPrimary;
    gold = _valid(accentHex) ? parse(accentHex) : _defaultGold;
    final hsl = HSLColor.fromColor(primary);
    primaryDark = primary == _defaultPrimary
        ? _defaultPrimaryDark
        : hsl.withLightness((hsl.lightness * 0.62).clamp(0.0, 1.0)).toColor();
  }

  static bool _valid(String? hex) => hex != null && RegExp(r'^#?[0-9a-fA-F]{6}$').hasMatch(hex);
}
