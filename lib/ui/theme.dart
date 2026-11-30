import 'package:flutter/material.dart';

/// Paleta "noche de Carnaval en Cádiz":
/// fondo violeta de noche, dorado de la cúpula de la Catedral, rojo del
/// ladrillo del Gran Teatro Falla y turquesa del mar de La Caleta.
const kNight = Color(0xFF1A1530);
const kNightSurface = Color(0xFF241D3D);
const kNightElevated = Color(0xFF2E2650);
const kGold = Color(0xFFF2B33D);
const kGoldLight = Color(0xFFFFD66B);
const kFalla = Color(0xFFD6453A);
const kFallaDark = Color(0xFFA8243F);
const kCaleta = Color(0xFF2BB3B1);
const kConfetti = Color(0xFFE8508A);
const kCream = Color(0xFFFFF4E0);

// Nombres anteriores, usados en algunas pantallas.
const kPrimary = kGold;
const kBackground = kNight;
const kBackgroundAlt = kNightSurface;
const kElevated = kNightElevated;

/// Tipografía de cartel para títulos.
const kDisplayFont = 'LilitaOne';

/// Degradado del logo (rojo Falla → violeta de noche).
const kCarnavalGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFE0483B), kFallaDark, Color(0xFF3A1A4F)],
  stops: [0, 0.55, 1],
);

/// Color de cada modalidad del Concurso.
Color modalidadColor(String name) {
  final n = name.toLowerCase();
  if (n.contains('comparsa')) return kFalla;
  if (n.contains('chirigota')) return const Color(0xFFF08A24);
  if (n.contains('coro')) return kCaleta;
  if (n.contains('cuarteto')) return kConfetti;
  if (n.contains('callejer')) return const Color(0xFF6CC24A);
  if (n.contains('romancero')) return const Color(0xFF9B6BDB);
  if (n.contains('infantil') || n.contains('juvenil')) return const Color(0xFF4A90E2);
  return kGold;
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: kGold,
    brightness: Brightness.dark,
    primary: kGold,
    onPrimary: const Color(0xFF2A1A00),
    secondary: kFalla,
    onSecondary: Colors.white,
    tertiary: kCaleta,
    surface: kNight,
    onSurface: kCream,
    surfaceContainerLowest: kNight,
    surfaceContainerLow: kNightSurface,
    surfaceContainer: kNightSurface,
    surfaceContainerHigh: kNightElevated,
    surfaceContainerHighest: const Color(0xFF3A3160),
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: Brightness.dark);
  final text = base.textTheme.apply(bodyColor: kCream, displayColor: kCream);
  TextStyle? display(TextStyle? s) => s?.copyWith(fontFamily: kDisplayFont, fontWeight: FontWeight.w400);

  return base.copyWith(
    scaffoldBackgroundColor: kNight,
    textTheme: text.copyWith(
      displayLarge: display(text.displayLarge),
      displayMedium: display(text.displayMedium),
      displaySmall: display(text.displaySmall),
      headlineLarge: display(text.headlineLarge),
      headlineMedium: display(text.headlineMedium),
      headlineSmall: display(text.headlineSmall),
      titleLarge: display(text.titleLarge)?.copyWith(letterSpacing: 0.3),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: kNight,
      foregroundColor: kCream,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: display(text.titleLarge)?.copyWith(color: kCream, fontSize: 22),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: kNightSurface,
      indicatorColor: kGold.withValues(alpha: 0.22),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? kGold : kCream.withValues(alpha: 0.7)),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? kGold : kCream.withValues(alpha: 0.7),
        ),
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: kGold,
      unselectedLabelColor: kCream.withValues(alpha: 0.7),
      indicatorColor: kGold,
      dividerColor: Colors.transparent,
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: kNightElevated,
      side: BorderSide.none,
      shape: const StadiumBorder(),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(backgroundColor: kGold, foregroundColor: const Color(0xFF2A1A00)),
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: kGold,
      thumbColor: kGold,
      inactiveTrackColor: Color(0x33FFF4E0),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: kGold),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: kNightElevated,
      contentTextStyle: TextStyle(color: kCream),
    ),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: kNightSurface, showDragHandle: true),
    dialogTheme: const DialogThemeData(backgroundColor: kNightSurface),
    listTileTheme: const ListTileThemeData(iconColor: kCream),
    dividerTheme: DividerThemeData(color: kCream.withValues(alpha: 0.1)),
  );
}
