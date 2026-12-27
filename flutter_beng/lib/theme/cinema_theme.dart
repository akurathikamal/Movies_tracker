import 'package:flutter/material.dart';

class CinemaColors {
  static const Color gold = Color(0xFFF0B429);
  static const Color goldLight = Color(0xFFC28200);
  static const Color seen = Color(0xFF22C55E);
  static const Color seenLight = Color(0xFF15803D);
  static const Color danger = Color(0xFFF87171);

  // Dark Cinema Palette
  static const Color darkBg = Color(0xFF0E0F14);
  static const Color darkSurface = Color(0xFF161822);
  static const Color darkCard = Color(0xFF1A1D28);
  static const Color darkBorder = Color(0xFF282C3C);
  static const Color darkText = Color(0xFFF3F4F8);
  static const Color darkMuted = Color(0xFF9CA3B8);

  // Light Cinema Palette
  static const Color lightBg = Color(0xFFF6F4EF);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE0DBD0);
  static const Color lightText = Color(0xFF1B1D24);
  static const Color lightMuted = Color(0xFF5A6070);
}

ThemeData buildDarkCinemaTheme() {
  const colorScheme = ColorScheme.dark(
    primary: CinemaColors.gold,
    onPrimary: Color(0xFF14120C),
    secondary: CinemaColors.seen,
    onSecondary: Color(0xFF08140C),
    surface: CinemaColors.darkSurface,
    onSurface: CinemaColors.darkText,
    error: CinemaColors.danger,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: CinemaColors.darkBg,
    appBarTheme: const AppBarTheme(
      backgroundColor: CinemaColors.darkBg,
      foregroundColor: CinemaColors.darkText,
      elevation: 0,
      scrolledUnderElevation: 1,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: CinemaColors.darkCard,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: CinemaColors.darkBorder),
      ),
      margin: EdgeInsets.zero,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFF11131B),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: CinemaColors.darkBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: CinemaColors.darkBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: CinemaColors.gold, width: 1.4),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: CinemaColors.darkSurface,
      indicatorColor: CinemaColors.gold.withValues(alpha: 0.18),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: CinemaColors.gold);
        }
        return const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: CinemaColors.darkMuted);
      }),
    ),
    dividerColor: CinemaColors.darkBorder,
  );
}

ThemeData buildLightCinemaTheme() {
  const colorScheme = ColorScheme.light(
    primary: CinemaColors.goldLight,
    onPrimary: Colors.white,
    secondary: CinemaColors.seenLight,
    onSecondary: Colors.white,
    surface: CinemaColors.lightSurface,
    onSurface: CinemaColors.lightText,
    error: Color(0xFFDC2626),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: CinemaColors.lightBg,
    appBarTheme: const AppBarTheme(
      backgroundColor: CinemaColors.lightBg,
      foregroundColor: CinemaColors.lightText,
      elevation: 0,
      scrolledUnderElevation: 1,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: CinemaColors.lightSurface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: CinemaColors.lightBorder),
      ),
      margin: EdgeInsets.zero,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFEEEBE3),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: CinemaColors.lightBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: CinemaColors.lightBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: CinemaColors.goldLight, width: 1.4),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: CinemaColors.lightSurface,
      indicatorColor: CinemaColors.goldLight.withValues(alpha: 0.14),
    ),
    dividerColor: CinemaColors.lightBorder,
  );
}
