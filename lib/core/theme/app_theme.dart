import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Study identity: deep teal ink, warm paper, amber accent. Rounded cards,
/// big numerals, calm surfaces so long practice sessions stay readable.
class AppColors {
  static const Color teal = Color(0xFF0F4C46);
  static const Color tealSoft = Color(0xFF1E6F66);
  static const Color amber = Color(0xFFE3A33B);
  static const Color paper = Color(0xFFFBF7EF);
  static const Color sand = Color(0xFFF1E9DA);
  static const Color ink = Color(0xFF13211F);
  static const Color good = Color(0xFF2E7D52);
  static const Color bad = Color(0xFFB3402F);
}

class AppTheme {
  /// The system bar style that matches the page behind the transparent app bar.
  static SystemUiOverlayStyle overlayStyle(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: dark ? const Color(0xFF0B1E1C) : AppColors.paper,
      systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    );
  }

  static ThemeData build(Brightness brightness, {bool arabic = false}) {
    final dark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.teal,
      brightness: brightness,
    ).copyWith(
      surface: dark ? const Color(0xFF0B1E1C) : AppColors.paper,
      primary: dark ? AppColors.tealSoft : AppColors.teal,
      secondary: AppColors.amber,
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: arabic ? 'Almarai' : null,
      scaffoldBackgroundColor: dark ? const Color(0xFF0B1E1C) : AppColors.paper,
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: dark ? const Color(0xFF14302C) : AppColors.sand.withValues(alpha: 0.6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: Colors.transparent,
        foregroundColor: dark ? AppColors.paper : AppColors.ink,
        elevation: 0,
        // The bar is transparent over the page, so Flutter cannot infer the
        // surface it sits on and would draw light icons over the cream page,
        // which nearly hides the clock and battery. State the style explicitly
        // and follow the page colour in both themes.
        systemOverlayStyle: overlayStyle(brightness),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(60),
          backgroundColor: AppColors.teal,
          foregroundColor: Colors.white,
          textStyle: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            fontFamily: arabic ? 'Almarai' : null,
            fontFamilyFallback: const ['Almarai'],
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          side: BorderSide(color: AppColors.teal.withValues(alpha: 0.4)),
          textStyle: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            fontFamily: arabic ? 'Almarai' : null,
            fontFamilyFallback: const ['Almarai'],
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: dark ? const Color(0xFF14302C) : AppColors.sand,
        indicatorColor: AppColors.amber.withValues(alpha: 0.35),
        labelTextStyle: WidgetStatePropertyAll(TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          fontFamily: arabic ? 'Almarai' : null,
          fontFamilyFallback: const ['Almarai'],
        )),
      ),
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(fontFamilyFallback: const ['Almarai']),
      primaryTextTheme: base.primaryTextTheme.apply(fontFamilyFallback: const ['Almarai']),
    );
  }
}
