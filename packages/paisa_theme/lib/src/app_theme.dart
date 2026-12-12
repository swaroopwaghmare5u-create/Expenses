import 'package:flutter/material.dart';

/// Theme variants tuned for Material 3 & Samsung Galaxy F15 5G sAMOLED displays.
enum AppThemeSurfaceMode {
  system,
  light,
  dark,
  amoledBlack,
}

class PaisaTheme {
  PaisaTheme._();

  static const Color defaultSeed = Color(0xFF006E1C);

  static ThemeData light({
    ColorScheme? dynamicScheme,
    Color seedColor = defaultSeed,
  }) {
    final ColorScheme scheme = dynamicScheme ??
        ColorScheme.fromSeed(
          seedColor: seedColor,
          brightness: Brightness.light,
        );
    return _baseTheme(scheme, isAmoled: false);
  }

  static ThemeData dark({
    ColorScheme? dynamicScheme,
    Color seedColor = defaultSeed,
    bool amoledBlack = true,
  }) {
    final ColorScheme base = dynamicScheme ??
        ColorScheme.fromSeed(
          seedColor: seedColor,
          brightness: Brightness.dark,
        );
    final ColorScheme scheme = amoledBlack
        ? base.copyWith(
            surface: Colors.black,
            surfaceContainerLowest: Colors.black,
            surfaceContainerLow: const Color(0xFF0B0B0E),
            surfaceContainer: const Color(0xFF121216),
            surfaceContainerHigh: const Color(0xFF1A1A20),
            surfaceContainerHighest: const Color(0xFF222229),
          )
        : base;
    return _baseTheme(scheme, isAmoled: amoledBlack);
  }

  static ThemeData _baseTheme(ColorScheme scheme, {required bool isAmoled}) {
    final RoundedRectangleBorder cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(24),
      side: isAmoled
          ? BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.28))
          : BorderSide.none,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      splashFactory: InkSparkle.splashFactory,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLow,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: cardShape,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isAmoled ? const Color(0xFF0A0A0D) : scheme.surfaceContainer,
        indicatorColor: scheme.secondaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        height: 70,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        elevation: 2,
      ),
    );
  }
}
