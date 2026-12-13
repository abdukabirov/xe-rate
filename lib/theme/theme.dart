import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

final lightTheme = _theme(Brightness.light);
final darkTheme = _theme(Brightness.dark);

ThemeData _theme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xff4058be),
        brightness: brightness,
      ).copyWith(
        primary: dark ? const Color(0xffb6c4ff) : const Color(0xff354db1),
        onPrimary: dark ? const Color(0xff152352) : Colors.white,
        surface: dark ? const Color(0xff151922) : Colors.white,
        surfaceContainerLow: dark
            ? const Color(0xff10131b)
            : const Color(0xfff4f6fb),
        surfaceContainerHighest: dark
            ? const Color(0xff232a38)
            : const Color(0xffe9edf7),
        onSurface: dark ? const Color(0xffedf0fa) : const Color(0xff192238),
        onSurfaceVariant: dark
            ? const Color(0xffb6bfd1)
            : const Color(0xff526079),
        outlineVariant: dark
            ? const Color(0xff343d4e)
            : const Color(0xffdce2ef),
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
      indicatorColor: scheme.surfaceContainerHighest,
      surfaceTintColor: Colors.transparent,
      height: 70,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(48, 52)),
    ),
    textTheme: text.copyWith(
      headlineMedium: text.headlineMedium?.copyWith(
        fontSize: 32,
        fontWeight: FontWeight.w800,
      ),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      bodySmall: text.bodySmall?.copyWith(
        fontSize: 13,
        color: scheme.onSurfaceVariant,
      ),
    ),
  );
}
