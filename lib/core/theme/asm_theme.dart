import 'package:flutter/material.dart';

enum AsmThemePreset {
  purple,
  blue,
  green,
  gold,
  orange,
  red,
  black,
  accounting,
}

class AsmTheme {
  static Color seedColor(AsmThemePreset preset) {
    switch (preset) {
      case AsmThemePreset.purple:
        return const Color(0xFF6D28D9);
      case AsmThemePreset.blue:
        return const Color(0xFF1D4ED8);
      case AsmThemePreset.green:
        return const Color(0xFF059669);
      case AsmThemePreset.gold:
        return const Color(0xFFD97706);
      case AsmThemePreset.orange:
        return const Color(0xFFEA580C);
      case AsmThemePreset.red:
        return const Color(0xFFDC2626);
      case AsmThemePreset.black:
        return const Color(0xFF1E293B);
      case AsmThemePreset.accounting:
        return const Color(0xFF0F766E);
    }
  }

  static String presetLabel(AsmThemePreset preset, bool isAr) {
    switch (preset) {
      case AsmThemePreset.purple:
        return isAr ? 'بنفسجي ASM' : 'ASM Purple';
      case AsmThemePreset.blue:
        return isAr ? 'أزرق مؤسسي' : 'Corporate Blue';
      case AsmThemePreset.green:
        return isAr ? 'أخضر مالي' : 'Finance Green';
      case AsmThemePreset.gold:
        return isAr ? 'ذهبي فاخر' : 'Royal Gold';
      case AsmThemePreset.orange:
        return isAr ? 'برتقالي تجاري' : 'Commerce Orange';
      case AsmThemePreset.red:
        return isAr ? 'أحمر قيادي' : 'Executive Red';
      case AsmThemePreset.black:
        return isAr ? 'أسود احترافي' : 'Pro Slate';
      case AsmThemePreset.accounting:
        return isAr ? 'ثيم المحاسبة' : 'Accounting Theme';
    }
  }

  static ThemeData build({
    required Brightness brightness,
    required AsmThemePreset preset,
    double cornerRadius = 14.0,
    bool compactDensity = false,
  }) {
    final seed = seedColor(preset);
    final isDark = brightness == Brightness.dark;
    final colorScheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
      surface: isDark
          ? (preset == AsmThemePreset.black
              ? const Color(0xFF0B0F17)
              : const Color(0xFF111827))
          : const Color(0xFFF8FAFC),
    );

    final cardColor = isDark
        ? (preset == AsmThemePreset.black
            ? const Color(0xFF131924)
            : const Color(0xFF1E293B))
        : Colors.white;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      visualDensity:
          compactDensity ? VisualDensity.compact : VisualDensity.standard,
      cardTheme: CardTheme(
        color: cardColor,
        elevation: isDark ? 0 : 1,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cornerRadius),
          side: BorderSide(
            color: isDark
                ? Colors.white.withOpacity(0.08)
                : Colors.black.withOpacity(0.06),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark
            ? Colors.white.withOpacity(0.05)
            : Colors.black.withOpacity(0.03),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(cornerRadius * 0.8),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(cornerRadius * 0.8),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        contentPadding: EdgeInsets.symmetric(
          horizontal: 14,
          vertical: compactDensity ? 10 : 14,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(cornerRadius * 0.8),
          ),
          padding: EdgeInsets.symmetric(
            horizontal: 18,
            vertical: compactDensity ? 10 : 14,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(cornerRadius * 0.8),
          ),
          padding: EdgeInsets.symmetric(
            horizontal: 18,
            vertical: compactDensity ? 10 : 14,
          ),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: cardColor,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
      ),
      dividerTheme: DividerThemeData(
        color: isDark
            ? Colors.white.withOpacity(0.08)
            : Colors.black.withOpacity(0.08),
      ),
    );
  }
}
