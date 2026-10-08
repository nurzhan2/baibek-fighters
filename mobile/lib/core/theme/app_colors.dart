import 'package:flutter/material.dart';

/// Токены «Dark Sport» (docs/STYLE_GUIDE.md §2). Все цвета приложения — только отсюда.
class AppColors {
  AppColors._();

  static const bg = Color(0xFF050505);
  static const bgTintTop = Color(0xFF0E1A0A);
  static const surface1 = Color(0xFF141414);
  static const surface2 = Color(0xFF1C1C1C);
  static const surface3 = Color(0xFF2A2A2A);
  static const stroke = Color(0x0FFFFFFF); // белый 6%

  static const lime = Color(0xFFC6F432);
  static const limeA = Color(0xFFB7EB34);
  static const limeB = Color(0xFF22C55E);
  static const limeStroke = Color(0xFF0F5F2A);
  static const onLime = Color(0xFF0A0A0A);
  static const limeGrad = LinearGradient(colors: [limeA, limeB]);

  static const hot = Color(0xFFE8492F);
  static const warm = Color(0xFFF39431);
  static const warmGrad = LinearGradient(colors: [warm, hot], begin: Alignment.topLeft, end: Alignment.bottomRight);

  static const text = Color(0xFFFFFFFF);
  static const text2 = Color(0xFFA3A3A3);
  static const text3 = Color(0xFF6B6B6B);

  // статусные цвета — смысловые, не декор
  static const success = Color(0xFF22C55E);
  static const danger = Color(0xFFEF4444);
  static const frozen = Color(0xFF38BDF8);

  // Старые имена оставлены псевдонимами, чтобы не ломать места, где цвет нужен по смыслу.
  static const primary = lime;
  static const gold = warm;
  static const flame = warm;
  static const warning = warm;
  static const card = surface2;
  static const cardHigh = surface3;
  static const border = stroke;
  static const textSecondary = text2;

  static const beltColors = <String, Color>{
    'white': Color(0xFFF2F2F2),
    'yellow': Color(0xFFFACC15),
    'orange': Color(0xFFFB923C),
    'green': Color(0xFF22C55E),
    'blue': Color(0xFF3B82F6),
    'brown': Color(0xFF92400E),
    'black': Color(0xFF3A3A42),
  };

  /// Цвет из «#RRGGBB» (нужен там, где сервер присылает цвет, например пояс).
  static Color parse(String? hex, [Color fallback = lime]) {
    if (hex == null || hex.isEmpty) return fallback;
    var h = hex.replaceAll('#', '');
    if (h.length == 6) h = 'FF$h';
    final v = int.tryParse(h, radix: 16);
    return v == null ? fallback : Color(v);
  }

  /// Раньше подменяла цвета из админки. По стайлгайду v2 акцент один (лайм) — вызов оставлен для совместимости.
  static void applyBrand({String? primaryHex, String? accentHex}) {}
}
