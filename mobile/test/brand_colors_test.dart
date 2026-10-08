import 'package:baibek_fighters/core/theme/app_colors.dart';
import 'package:baibek_fighters/models/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => AppColors.applyBrand());

  test('цвета зала из настроек подменяют основной и золотой', () {
    AppColors.applyBrand(primaryHex: '#1E88E5', accentHex: '00C853');
    expect(AppColors.primary, const Color(0xFF1E88E5));
    expect(AppColors.gold, const Color(0xFF00C853));
    expect(AppColors.primaryDark, isNot(const Color(0xFF9E0400)));
  });

  test('пустое или битое значение возвращает цвета по ТЗ', () {
    AppColors.applyBrand(primaryHex: '#1E88E5');
    AppColors.applyBrand(primaryHex: 'красный', accentHex: '');
    expect(AppColors.primary, const Color(0xFFE10600));
    expect(AppColors.gold, const Color(0xFFF5B301));
    expect(AppColors.primaryDark, const Color(0xFF9E0400));
  });

  test('AppConfig читает цвета и логотип из /config', () {
    final c = AppConfig.fromJson({'color_primary': '#112233', 'color_accent': '#445566', 'logo_url': '/uploads/branding/a.png'});
    expect((c.colorPrimary, c.colorAccent, c.logoUrl), ('#112233', '#445566', '/uploads/branding/a.png'));
  });
}
