import 'package:flutter/material.dart';

/// Galaxy Watch 4 Classic (450x450 / 340dpi ≈ 212dp) AMOLED One UI Watch theme.
class DaTheme {
  static const Color bg = Color(0xFF000000); // Pure AMOLED black
  static const Color surface = Color(0xFF171C19); // One UI Watch pill card surface
  static const Color surfaceAlt = Color(0xFF212824);
  static const Color border = Color(0xFF2C3630);
  static const Color green = Color(0xFF05CC47); // DeviantArt signature green
  static const Color greenBright = Color(0xFF00E59B);
  static const Color greenDim = Color(0xFF0D3A1F);
  static const Color textPrimary = Color(0xFFF5F7F6);
  static const Color textSecondary = Color(0xFF9AA69F);
  static const Color danger = Color(0xFFFF5A5F);

  static ThemeData amoled() {
    const scheme = ColorScheme.dark(
      primary: green,
      onPrimary: Colors.black,
      secondary: greenBright,
      onSecondary: Colors.black,
      surface: surface,
      onSurface: textPrimary,
      error: danger,
      outline: border,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      cardColor: surface,
      dividerColor: border,
      textTheme: const TextTheme(
        titleMedium: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.25,
          color: textPrimary,
        ),
        titleSmall: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
        bodyMedium: TextStyle(
          fontSize: 11.5,
          height: 1.25,
          color: textPrimary,
        ),
        bodySmall: TextStyle(
          fontSize: 10,
          height: 1.2,
          color: textSecondary,
        ),
        labelSmall: TextStyle(
          fontSize: 9.2,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.15,
          color: textSecondary,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: green,
          foregroundColor: Colors.black,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          minimumSize: const Size(0, 38),
          textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
          shape: const StadiumBorder(),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: surface,
          foregroundColor: textPrimary,
          side: const BorderSide(color: border, width: 0.8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          minimumSize: const Size(0, 36),
          textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          shape: const StadiumBorder(),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        hintStyle: const TextStyle(fontSize: 10.5, color: textSecondary),
        labelStyle: const TextStyle(fontSize: 10, color: textSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: const BorderSide(color: green, width: 1.4),
        ),
      ),
    );
  }
}

String formatCompactCount(int value) {
  if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(1)}M';
  if (value >= 1000) return '${(value / 1000).toStringAsFixed(1)}K';
  return value.toString();
}
