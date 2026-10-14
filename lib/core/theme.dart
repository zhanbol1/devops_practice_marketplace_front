import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design tokens lifted from `design/Barakholka App.dc.html` — layout
/// carries the original "pop-art flea market" bones (solid outlines,
/// pill-shaped buttons/inputs/chips, a two-font
/// system of Unbounded for display type and Work Sans for body text) but
/// the palette itself has been swapped for a muted, organic terracotta +
/// sage scheme over a warm cream base.
class AppColors {
  AppColors._();

  static const bg = Color(0xFFF7F4EE);
  static const surface = Color(0xFFF1EADC);
  static const text = Color(0xFF2B2621);
  static const divider = Color(0xFF2B2621);

  // Accent (primary, terracotta) ramp.
  static const accent100 = Color(0xFFF7E9DF);
  static const accent500 = Color(0xFFC97B54);
  static const accent600 = Color(0xFFB2643F);
  static const accent700 = Color(0xFF8F4F32);
  static const accent800 = Color(0xFF6E3D27);
  static const accent900 = Color(0xFF4A291A);

  // Accent-2 (secondary, sage) ramp.
  static const sage100 = Color(0xFFE8EDE3);
  static const sage200 = Color(0xFFD2DCC8);
  static const sage700 = Color(0xFF566B4F);
  static const sage800 = Color(0xFF435340);
  static const sage900 = Color(0xFF2E3A2A);

  // Dark-mode analogues (the source design is light-only; these keep the
  // same accent hues over an inverted, warm dark neutral base).
  static const darkBg = Color(0xFF1E1A16);
  static const darkSurface = Color(0xFF2A241F);
  static const darkText = Color(0xFFF3EEE4);
}

SystemUiOverlayStyle appSystemUiOverlayStyle(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final background = isDark ? AppColors.darkBg : Colors.white;
  return SystemUiOverlayStyle(
    statusBarColor: background,
    statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: background,
    systemNavigationBarIconBrightness: isDark
        ? Brightness.light
        : Brightness.dark,
    systemNavigationBarDividerColor: background,
    systemStatusBarContrastEnforced: false,
    systemNavigationBarContrastEnforced: false,
  );
}

ThemeData buildAppTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final bg = isDark ? AppColors.darkBg : AppColors.bg;
  final surface = isDark ? AppColors.darkSurface : AppColors.surface;
  final text = isDark ? AppColors.darkText : AppColors.text;
  final outline = isDark ? AppColors.darkText : AppColors.divider;

  final colorScheme = ColorScheme(
    brightness: brightness,
    primary: AppColors.accent500,
    onPrimary: Colors.white,
    primaryContainer: isDark ? AppColors.accent900 : AppColors.accent100,
    onPrimaryContainer: isDark ? AppColors.accent100 : AppColors.accent800,
    secondary: AppColors.sage700,
    onSecondary: Colors.white,
    secondaryContainer: isDark ? AppColors.sage900 : AppColors.sage100,
    onSecondaryContainer: isDark ? AppColors.sage200 : AppColors.sage800,
    tertiary: AppColors.sage700,
    onTertiary: Colors.white,
    error: AppColors.accent600,
    onError: Colors.white,
    surface: surface,
    onSurface: text,
    surfaceContainer: surface,
    surfaceContainerHigh: isDark
        ? const Color(0xFF352E27)
        : const Color(0xFFE9E1D0),
    surfaceContainerHighest: isDark
        ? const Color(0xFF3F372E)
        : const Color(0xFFE0D6C1),
    outline: outline,
    outlineVariant: outline.withValues(alpha: 0.3),
  );

  final baseText = GoogleFonts.workSansTextTheme(
    ThemeData(brightness: brightness).textTheme,
  ).apply(bodyColor: text, displayColor: text);

  TextStyle heading({required double size, double? letterSpacing}) =>
      GoogleFonts.unbounded(
        fontSize: size,
        fontWeight: FontWeight.w800,
        color: text,
        letterSpacing: letterSpacing,
      );

  final textTheme = baseText.copyWith(
    headlineLarge: heading(size: 30),
    headlineMedium: heading(size: 24),
    headlineSmall: heading(size: 20),
    titleLarge: heading(size: 18),
    titleMedium: heading(size: 16),
  );

  final pillShape = const StadiumBorder();

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    scaffoldBackgroundColor: bg,
    colorScheme: colorScheme,
    textTheme: textTheme,
    fontFamily: GoogleFonts.workSans().fontFamily,
    appBarTheme: AppBarTheme(
      centerTitle: false,
      elevation: 0,
      backgroundColor: bg,
      foregroundColor: text,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: heading(size: 20),
      iconTheme: IconThemeData(color: text),
      systemOverlayStyle: appSystemUiOverlayStyle(brightness),
    ),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      margin: EdgeInsets.zero,
    ),
    dividerTheme: DividerThemeData(color: outline.withValues(alpha: 0.25)),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent500,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppColors.accent500.withValues(alpha: 0.4),
        minimumSize: const Size(64, 48),
        shape: pillShape,
        textStyle: GoogleFonts.unbounded(
          fontSize: 15,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.accent700,
        side: BorderSide(color: outline),
        minimumSize: const Size(64, 44),
        shape: pillShape,
        textStyle: GoogleFonts.unbounded(
          fontSize: 13,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.accent600,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: text),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      isDense: true,
      fillColor: surface,
      hintStyle: TextStyle(color: text.withValues(alpha: 0.45)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: BorderSide(color: outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: BorderSide(color: outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: BorderSide(color: AppColors.accent500, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: BorderSide(color: AppColors.accent600, width: 1.5),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: isDark ? AppColors.sage900 : AppColors.sage100,
      selectedColor: AppColors.accent500,
      disabledColor: surface,
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: isDark ? AppColors.sage200 : AppColors.sage800,
      ),
      secondaryLabelStyle: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: Colors.white,
      ),
      shape: StadiumBorder(side: BorderSide(color: outline)),
      side: BorderSide(color: outline),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: bg,
      indicatorColor: AppColors.accent100,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: states.contains(WidgetState.selected)
              ? AppColors.accent500
              : text.withValues(alpha: 0.6),
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? AppColors.accent500
              : text.withValues(alpha: 0.6),
        ),
      ),
    ),
  );
}
