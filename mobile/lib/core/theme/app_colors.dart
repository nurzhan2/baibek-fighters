import 'package:flutter/material.dart';

/// Токены «Dark Sport» (docs/STYLE_GUIDE.md §2). Все цвета приложения — только отсюда.
class AppColors {
  AppColors._();

  static const bg = Color(0xFF000000);
  static const bgTintTop = Color(0xFF1A4210); // heroGreen: шапка главной (пипетка по сверке s6: #1B4611 слева сверху → #0F2A0F)
  static const bgTintMid = Color(0xFF0C220C);
  static const surface1 = Color(0xFF151515); // шит онбординга, featured-обёртка (#1D1E19 — featuredWrap)
  static const surface2 = Color(0xFF1F1F1F); // card: строки списков, поля
  static const surface3 = Color(0xFF242424); // chip
  static const tabTile = Color(0xFF1A1A18);
  // плавающий таб-бар (s9): плотный тёмный остров ~78% + blur, подсветка активной вкладки, обводка белый 8%
  static const navIsland = Color(0xC7151515);
  static const navActive = Color(0xFF2A2A2A);
  static const navStroke = Color(0x14FFFFFF);
  static const navShadow = Color(0x66000000);
  static const secondaryBtn = Color(0xFF3D3D3B);
  static const featuredWrap = Color(0xFF1D1E19);
  static const stroke = Color(0x0DFFFFFF); // белый 5%

  static const lime = Color(0xFF51D33A); // середина ctaGrad
  static const limeA = Color(0xFF98DE1E);
  static const limeB = Color(0xFF05C754);
  static const limeStroke = Color(0xFF87A04D); // светлая оливковая внутренняя обводка CTA
  static const onLime = Color(0xFF001D00);
  static const limeGrad = LinearGradient(colors: [limeA, Color(0xFF51D33A), limeB]);

  static const heroPill = Color(0xFFE9B07F); // персиковая «фото-пилюля» в заголовке главной
  static const tileRed = Color(0xFFD43F28);
  static const tileOrange = Color(0xFFDA842D);
  static const badge = Color(0xFFD15031);
  static const hot = badge;
  static const warm = tileOrange;
  static const aiGrad = LinearGradient(colors: [Color(0xFFD35127), Color(0xFFA45227)], begin: Alignment.topCenter, end: Alignment.bottomCenter);
  static const warmGrad = aiGrad;

  static const text = Color(0xFFFFFFFF);
  static const text2 = Color(0xFFB9B9B9);
  static const text3 = Color(0xFF6A6A6A);
  static const hint = Color(0xFFACACAC);
  static const divider = Color(0xFF585956);

  // статусные цвета — смысловые, не декор
  static const success = Color(0xFF22C55E);
  static const danger = Color(0xFFEF4444);
  static const info = Color(0xFF38BDF8); // «изменилось расписание» и прочие нейтральные сообщения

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
