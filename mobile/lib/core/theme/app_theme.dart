import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_sizes.dart';

class AppTheme {
  AppTheme._();

  /// Display — Oswald (узкий жирный гротеск; есть кириллица, казахские буквы и ₸). Только КАПС в заголовках.
  static const displayFont = 'Oswald';
  static const bodyFont = 'Inter';

  /// Герой-заголовки и большие числа.
  static TextStyle display(double size, {Color color = AppColors.text, double height = 0.95, double letter = 0.4}) => TextStyle(
        fontFamily: displayFont,
        fontSize: size,
        fontWeight: FontWeight.w700,
        fontVariations: const [FontVariation('wght', 700)],
        color: color,
        height: height,
        letterSpacing: letter,
      );

  static TextStyle title(double size, {Color color = AppColors.text, FontWeight w = FontWeight.w400}) =>
      TextStyle(fontFamily: bodyFont, fontSize: size, fontWeight: w, color: color, height: 1.25);

  /// Совместимость со старым кодом: заголовок-текст Inter SemiBold (капс и узкий гротеск — только у display()).
  static TextStyle head(double size, {Color color = AppColors.text, FontWeight w = FontWeight.w500}) => TextStyle(
      fontFamily: bodyFont,
      fontSize: size,
      fontWeight: (w.value >= 600) ? FontWeight.w500 : w,
      color: color,
      height: 1.2);

  static const caption = TextStyle(fontFamily: bodyFont, fontSize: 14, fontWeight: FontWeight.w400, color: AppColors.text2, height: 1.3);

  static ThemeData dark() {
    final base = ThemeData.dark(useMaterial3: true);
    const scheme = ColorScheme.dark(
      primary: AppColors.lime,
      onPrimary: AppColors.onLime,
      secondary: AppColors.warm,
      surface: AppColors.surface2,
      onSurface: AppColors.text,
      error: AppColors.danger,
    );
    OutlineInputBorder ob(Color c, [double w = 1]) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(AppSizes.rField), borderSide: BorderSide(color: c, width: w));
    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.bg,
      canvasColor: AppColors.bg,
      splashFactory: NoSplash.splashFactory,
      textTheme: base.textTheme.apply(fontFamily: bodyFont, bodyColor: AppColors.text, displayColor: AppColors.text).copyWith(
            headlineLarge: display(40),
            headlineMedium: display(32),
            headlineSmall: title(20),
            titleLarge: title(18, w: FontWeight.w500),
            titleMedium: title(16),
          ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: title(20),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface2,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSizes.rCard)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface2,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle: const TextStyle(color: AppColors.hint, fontSize: 15, fontWeight: FontWeight.w400),
        prefixIconColor: AppColors.hint,
        suffixIconColor: AppColors.hint,
        border: ob(AppColors.stroke),
        enabledBorder: ob(AppColors.stroke),
        focusedBorder: ob(AppColors.lime, 1.5),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface1,
        modalBackgroundColor: AppColors.surface1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppSizes.rSheet))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSizes.rPhoto)),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surface3,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSizes.rField)),
        contentTextStyle: const TextStyle(fontFamily: bodyFont, color: AppColors.text),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.onLime : AppColors.text2),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.lime : AppColors.surface3),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.lime),
      dividerColor: AppColors.stroke,
      dividerTheme: const DividerThemeData(color: AppColors.stroke, thickness: 1, space: 1),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      }),
    );
  }
}
