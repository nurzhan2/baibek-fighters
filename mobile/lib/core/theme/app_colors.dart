import 'package:flutter/material.dart';

/// Палитра от фирменного акцента зала. Считает сервер (`brand.palette` в /app/config) — приложение
/// формулу не дублирует; по умолчанию — утверждённый лайм из STYLE_GUIDE.
class BrandPalette {
  final Color accent, gradA, gradB, stroke, onAccent, heroTop, heroMid;
  const BrandPalette({required this.accent, required this.gradA, required this.gradB, required this.stroke, required this.onAccent, required this.heroTop, required this.heroMid});

  static const lime = BrandPalette(
    accent: Color(0xFF51D33A),
    gradA: Color(0xFF98DE1E),
    gradB: Color(0xFF05C754),
    stroke: Color(0xFF87A04D),
    onAccent: Color(0xFF001D00),
    heroTop: Color(0xFF1A4210), // heroGreen: пипетка по сверке s6 (#1B4611 слева сверху → #0F2A0F)
    heroMid: Color(0xFF0C220C),
  );

  /// Из `brand.palette`; битое значение — лайм для этого цвета.
  factory BrandPalette.fromJson(Map<String, dynamic>? j) {
    if (j == null) return lime;
    Color c(String k, Color d) => AppColors.parse(j[k] as String?, d);
    return BrandPalette(
      accent: c('accent', lime.accent),
      gradA: c('grad_a', lime.gradA),
      gradB: c('grad_b', lime.gradB),
      stroke: c('stroke', lime.stroke),
      onAccent: c('on_accent', lime.onAccent),
      heroTop: c('hero_top', lime.heroTop),
      heroMid: c('hero_mid', lime.heroMid),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BrandPalette && other.accent == accent && other.gradA == gradA && other.gradB == gradB && other.stroke == stroke && other.onAccent == onAccent && other.heroTop == heroTop && other.heroMid == heroMid;

  @override
  int get hashCode => Object.hash(accent, gradA, gradB, stroke, onAccent, heroTop, heroMid);
}

/// Токены «Dark Sport» (docs/STYLE_GUIDE.md §2). Все цвета приложения — только отсюда.
/// Акцентные (лайм, градиент CTA, зелёная шапка) — не const: их задаёт зал из админки ([applyBrand]).
class AppColors {
  AppColors._();

  static BrandPalette palette = BrandPalette.lime;

  static const bg = Color(0xFF000000);
  static Color get bgTintTop => palette.heroTop;
  static Color get bgTintMid => palette.heroMid;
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

  static Color get lime => palette.accent; // середина ctaGrad
  static Color get limeA => palette.gradA;
  static Color get limeB => palette.gradB;
  static Color get limeStroke => palette.stroke; // светлая внутренняя обводка CTA
  static Color get onLime => palette.onAccent;
  static LinearGradient get limeGrad => LinearGradient(colors: [palette.gradA, palette.accent, palette.gradB]);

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
  static Color get primary => lime;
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
  static Color parse(String? hex, [Color? fallback]) {
    if (hex == null || hex.isEmpty) return fallback ?? lime;
    var h = hex.replaceAll('#', '');
    if (h.length == 6) h = 'FF$h';
    final v = h.length == 8 ? int.tryParse(h, radix: 16) : null;
    return v == null ? (fallback ?? lime) : Color(v);
  }

  /// Акцент зала из админки. true — палитра поменялась (дерево виджетов надо перерисовать).
  static bool applyBrand(BrandPalette p) {
    if (p == palette) return false;
    palette = p;
    return true;
  }
}
