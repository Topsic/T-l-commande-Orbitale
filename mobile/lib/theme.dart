import 'package:material_ui/material_ui.dart';

/// Couleurs de la marque, partagées avec l'appli PC.
abstract final class OrbitaleColors {
  static const background = Color(0xFF070A1A);
  static const surface = Color(0xFF10173A);
  static const accent = Color(0xFF7CF0FF);
  static const accentDeep = Color(0xFF4B6BFF);
  static const sun = Color(0xFFFFD36B);
}

/// Thème sombre « orbital » de l'app.
ThemeData orbitaleTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: OrbitaleColors.accentDeep,
        brightness: Brightness.dark,
      ).copyWith(
        primary: OrbitaleColors.accent,
        secondary: OrbitaleColors.sun,
        surface: OrbitaleColors.surface,
      );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: OrbitaleColors.background,
    useMaterial3: true,
  );
}
