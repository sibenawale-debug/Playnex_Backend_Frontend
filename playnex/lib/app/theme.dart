import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';

/// Design tokens. Neutral colors switch with [dark]; accents stay constant.
/// [dark] is set by PlaynexApp before every build.
class PX {
  PX._();
  static bool dark = true;
  static Color _p(int d, int l) => Color(dark ? d : l);

  static Color get bg => _p(0xFF0B1020, 0xFFF3F5FB);
  static Color get surface => _p(0xFF151B2F, 0xFFFFFFFF);
  static Color get surface2 => _p(0xFF1E2640, 0xFFEAEEF7);
  static Color get text => _p(0xFFF8FAFC, 0xFF0F172A);
  static Color get muted => _p(0xFF94A3B8, 0xFF5B6B84);
  static Color get border => _p(0x14FFFFFF, 0x1F0F172A);
  static Color get line => _p(0xFF2A3354, 0xFFD5DBE8);
  static Color get secondary => _p(0xFF06B6D4, 0xFF0891B2);
  static Color get success => _p(0xFF22C55E, 0xFF16A34A);
  static Color get warning => _p(0xFFF59E0B, 0xFFD97706);

  static const primary = Color(0xFF7C3AED);
  static const error = Color(0xFFEF4444);
  static const gradMain = LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF7C3AED), Color(0xFF4F46E5), Color(0xFF06B6D4)]);
}

Color tint(Color c, [int alpha = 40]) => c.withAlpha(alpha);

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final base = ThemeData(brightness: brightness, useMaterial3: true);
  final scheme = ColorScheme.fromSeed(seedColor: PX.primary, brightness: brightness).copyWith(
    primary: PX.primary,
    onPrimary: Colors.white,
    secondary: PX.secondary,
    error: PX.error,
    surface: PX.surface,
    onSurface: PX.text,
    surfaceTint: Colors.transparent,
    surfaceContainerLowest: PX.bg,
    surfaceContainerLow: PX.surface,
    surfaceContainer: PX.surface,
    surfaceContainerHigh: PX.surface,
    surfaceContainerHighest: PX.surface2,
  );
  OutlineInputBorder border([Color? c]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c ?? PX.line));
  return base.copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: PX.bg,
    canvasColor: PX.surface,
    textTheme: base.textTheme.apply(bodyColor: PX.text, displayColor: PX.text),
    iconTheme: IconThemeData(color: PX.text),
    dividerTheme: DividerThemeData(color: PX.border, thickness: 1),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: CupertinoPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    }),
    appBarTheme: AppBarTheme(
      backgroundColor: PX.bg,
      foregroundColor: PX.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: PX.text),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: PX.surface,
      border: border(),
      enabledBorder: border(),
      focusedBorder: border(PX.secondary),
      errorBorder: border(PX.error),
      focusedErrorBorder: border(PX.error),
      labelStyle: TextStyle(color: PX.muted),
      hintStyle: TextStyle(color: PX.muted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: PX.primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: PX.surface2,
        disabledForegroundColor: PX.muted,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: PX.secondary,
        minimumSize: const Size.fromHeight(52),
        side: BorderSide(color: PX.secondary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: PX.surface,
      surfaceTintColor: Colors.transparent,
      height: 68,
      indicatorColor: tint(PX.primary, dark ? 110 : 60),
      labelTextStyle: WidgetStateProperty.resolveWith((st) => TextStyle(
          fontSize: 11,
          fontWeight: st.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w500,
          color: st.contains(WidgetState.selected) ? PX.text : PX.muted)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: PX.surface,
      selectedColor: tint(PX.primary, dark ? 130 : 70),
      side: BorderSide(color: PX.line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      labelStyle: TextStyle(fontWeight: FontWeight.w600, color: PX.text),
      showCheckmark: false,
    ),
    popupMenuTheme: PopupMenuThemeData(color: PX.surface, surfaceTintColor: Colors.transparent),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      contentTextStyle: TextStyle(color: Colors.white),
    ),
  );
}
