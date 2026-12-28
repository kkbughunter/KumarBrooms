import 'package:flutter/material.dart';

abstract final class AppTheme {
  static ThemeData get light {
    const seed = Color(0xFF286B3D);
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.light,
      surface: const Color(0xFFF7F8F3),
    );
    // Staff read the screens at a glance, so body text is larger than the
    // Material defaults. Sizes are minimums; the system text scale still applies.
    final base = ThemeData(useMaterial3: true, colorScheme: scheme).textTheme;
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      textTheme: base.copyWith(
        bodyLarge: base.bodyLarge?.copyWith(fontSize: 18),
        bodyMedium: base.bodyMedium?.copyWith(fontSize: 16),
        bodySmall: base.bodySmall?.copyWith(fontSize: 14),
        titleMedium: base.titleMedium?.copyWith(fontSize: 18),
        titleLarge: base.titleLarge?.copyWith(fontSize: 22),
        labelLarge: base.labelLarge?.copyWith(fontSize: 17),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .7)),
        ),
      ),
    );
  }
}
