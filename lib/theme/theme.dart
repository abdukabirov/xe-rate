import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

final lightTheme = _theme(Brightness.light);
final darkTheme = _theme(Brightness.dark);

ThemeData _theme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xff4841ba),
        brightness: brightness,
      ).copyWith(
        primary: dark ? const Color(0xffbcb7ff) : const Color(0xff3931a3),
        onPrimary: dark ? const Color(0xff211873) : Colors.white,
        surface: dark ? const Color(0xff20212a) : Colors.white,
        surfaceContainerLow: dark
            ? const Color(0xff15161e)
            : const Color(0xfff6f5f9),
        surfaceContainerHighest: dark
            ? const Color(0xff283934)
            : const Color(0xffe5eee8),
        onSurface: dark ? const Color(0xffecf5ef) : const Color(0xff162821),
        onSurfaceVariant: dark
            ? const Color(0xffb2c7bd)
            : const Color(0xff486157),
        outlineVariant: dark
            ? const Color(0xff364b42)
            : const Color(0xffd2e0d7),
        tertiary: dark ? const Color(0xff7bdcb2) : const Color(0xff176345),
      );
  final base = ThemeData(colorScheme: scheme, fontFamily: 'SFPro');
  final text = base.textTheme;
  return base.copyWith(
    scaffoldBackgroundColor: scheme.surfaceContainerLow,
    cardColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surfaceContainerLow,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle:
          (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
              .copyWith(
                statusBarColor: Colors.transparent,
                systemStatusBarContrastEnforced: false,
                systemNavigationBarColor: scheme.surface,
                systemNavigationBarIconBrightness: dark
                    ? Brightness.light
                    : Brightness.dark,
              ),
      titleTextStyle: text.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
        color: scheme.onSurface,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: scheme.primaryContainer,
      surfaceTintColor: Colors.transparent,
      height: 64,
      labelTextStyle: WidgetStatePropertyAll(
        text.labelMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.outline),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    textTheme: text.copyWith(
      headlineMedium: text.headlineMedium?.copyWith(
        fontSize: 34,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.15,
      ),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      bodySmall: text.bodySmall?.copyWith(
        fontSize: 13,
        color: scheme.onSurfaceVariant,
      ),
    ),
  );
}
