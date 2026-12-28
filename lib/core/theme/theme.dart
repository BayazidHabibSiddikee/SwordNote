import 'package:flutter/material.dart';

/// Design v1 tokens shared by the student shell. Keep existing drawing-paper
/// colors intact until the canvas-specific branch can verify pen contrast.
abstract class AppTheme {
  static const String fontFamily = 'SwordNoteSans';
  static const List<String> fontFallback = [
    'SwordNoteMath',
    'SwordNoteBengali',
    'SwordNoteTamil',
  ];
  static const Color canvasBackground = Color(0xFF0D0D0D);
  static const Color canvasGrid = Color(0xFF2A2A2A);
  static const Color primary = Color(0xFF38BDF8);
  static const Color surface = Color(0xFF0B1220);
  static const Color surfaceVariant = Color(0xFF111D2F);
  static const Color elevated = Color(0xFF19283C);
  static const Color onSurface = Color(0xFFF3F7FA);
  static const Color muted = Color(0xFFA6B7CA);
  static const Color border = Color(0xFF2A3B52);
  static const Color accentText = Color(0xFF87DCFF);
  static const Color success = Color(0xFF7DE1B5);
  static const Color mathColor = Color(0xFFA78BFA);
  static const Color chemColor = Color(0xFF34D399);
  static const Color cadColor = Color(0xFFFBBF24);
  static const double touchTarget = 48;
  static const double space = 16;
  static const double cardRadius = 18;

  static final colorScheme = ColorScheme.fromSeed(
    seedColor: primary,
    brightness: Brightness.dark,
    primary: primary,
    onPrimary: const Color(0xFF091C2C),
    surface: surface,
    onSurface: onSurface,
    onSurfaceVariant: muted,
    surfaceContainer: surfaceVariant,
    surfaceContainerHigh: elevated,
    outline: border,
    outlineVariant: border,
    secondaryContainer: const Color(0xFF17364C),
    onSecondaryContainer: accentText,
  );

  /// Use platform typography rather than downloading fonts at runtime.
  static ThemeData studentTheme() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFallback,
    );
    final rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(13),
    );
    final button = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(touchTarget, touchTarget)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      shape: WidgetStatePropertyAll(rounded),
      textStyle: const WidgetStatePropertyAll(
        TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fontFallback,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    return base.copyWith(
      scaffoldBackgroundColor: surface,
      textTheme: base.textTheme.copyWith(
        headlineMedium: base.textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -.5,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        titleMedium: base.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: surface,
        foregroundColor: onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: button.copyWith(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.disabled) ? elevated : primary,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? muted
                : const Color(0xFF091C2C),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: button.copyWith(
          side: const WidgetStatePropertyAll(BorderSide(color: border)),
          foregroundColor: const WidgetStatePropertyAll(accentText),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: button.copyWith(
          foregroundColor: const WidgetStatePropertyAll(accentText),
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceVariant,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: const BorderSide(color: border),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surfaceVariant,
        height: 72,
        indicatorColor: const Color(0xFF17364C),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            color: states.contains(WidgetState.selected) ? accentText : muted,
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? accentText : muted,
            size: 24,
          ),
        ),
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: surfaceVariant,
        indicatorColor: Color(0xFF17364C),
        selectedIconTheme: IconThemeData(color: accentText),
        unselectedIconTheme: IconThemeData(color: muted),
        selectedLabelTextStyle: TextStyle(
          color: accentText,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelTextStyle: TextStyle(color: muted),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceVariant,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primary, width: 2),
        ),
        contentPadding: const EdgeInsets.all(14),
      ),
      dividerColor: border,
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: surfaceVariant,
        selectedColor: const Color(0xFF17364C),
        side: const BorderSide(color: border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
      ),
    );
  }
}
