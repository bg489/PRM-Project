import 'package:flutter/material.dart';

class AppTheme {
  static const Color primary = Color(0xFF4F46E5);
  static const Color primaryDark = Color(0xFF4338CA);
  static const Color accent = Color(0xFF2563EB);
  static const Color lightBackground = Color(0xFFF5F7FB);
  static const Color darkBackground = Color(0xFF0B1120);

  static ThemeData get light => _build(Brightness.light);

  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final generatedScheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
    );
    final colorScheme = generatedScheme.copyWith(
      surface: isDark ? generatedScheme.surface : Colors.white,
      surfaceContainerLowest: isDark
          ? generatedScheme.surfaceContainerLowest
          : Colors.white,
      surfaceContainerLow: isDark
          ? generatedScheme.surfaceContainerLow
          : Colors.white,
      surfaceContainer: isDark
          ? generatedScheme.surfaceContainer
          : Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Roboto',
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: isDark ? darkBackground : lightBackground,
      canvasColor: isDark ? const Color(0xFF111827) : Colors.white,
      cardColor: isDark ? const Color(0xFF172033) : Colors.white,
      dividerColor: isDark ? const Color(0xFF334155) : const Color(0xFFE5E7EB),
      appBarTheme: AppBarTheme(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF3F4F6),
        labelStyle: TextStyle(color: colorScheme.onSurfaceVariant),
        hintStyle: TextStyle(color: colorScheme.onSurfaceVariant),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide.none,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark ? const Color(0xFF111827) : Colors.white,
        indicatorColor: isDark
            ? const Color(0xFF3730A3)
            : const Color(0xFFE0E7FF),
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(color: colorScheme.onSurface, fontSize: 11),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: isDark ? const Color(0xFF111827) : Colors.white,
        selectedItemColor: primary,
        unselectedItemColor: colorScheme.onSurfaceVariant,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark
            ? const Color(0xFF334155)
            : const Color(0xFF111827),
        contentTextStyle: const TextStyle(color: Colors.white),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: primary),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? primary
              : colorScheme.outline;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? primary.withValues(alpha: 0.35)
              : colorScheme.surfaceContainerHighest;
        }),
      ),
    );
  }
}

extension AppThemeContext on BuildContext {
  Color get appBackground => Theme.of(this).scaffoldBackgroundColor;

  Color get appSurface => Theme.of(this).cardColor;

  Color get appSurfaceContainer {
    final theme = Theme.of(this);
    return theme.brightness == Brightness.dark
        ? theme.colorScheme.surfaceContainerLow
        : Colors.white;
  }

  Color get appTextColor => Theme.of(this).colorScheme.onSurface;

  Color get appMutedTextColor => Theme.of(this).colorScheme.onSurfaceVariant;

  Color get appBorderColor => Theme.of(this).dividerColor;

  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;
}
