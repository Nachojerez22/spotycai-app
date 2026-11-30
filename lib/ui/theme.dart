import 'package:flutter/material.dart';

/// Colores tomados del tema de la web.
const kPrimary = Color(0xFFFFC107);
const kBackground = Color(0xFF23232C);
const kBackgroundAlt = Color(0xFF1E1E26);
const kElevated = Color(0xFF121212);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: kPrimary,
    brightness: Brightness.dark,
    primary: kPrimary,
    onPrimary: Colors.black,
    surface: kBackground,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: kBackground,
    appBarTheme: const AppBarTheme(backgroundColor: kBackground, scrolledUnderElevation: 0),
    navigationBarTheme: const NavigationBarThemeData(backgroundColor: kBackgroundAlt),
    fontFamily: 'Roboto',
  );
}
