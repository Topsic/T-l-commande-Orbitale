import 'package:material_ui/material_ui.dart';

/// Couleurs de la marque, partagées avec l'appli PC.
abstract final class OrbitaleColors {
  static const background = Color(0xFF070A1A);
  static const surface = Color(0xFF0D1330);
  static const surfaceHigh = Color(0xFF131A3E);
  static const line = Color(0xFF1C2550);
  static const text = Color(0xFFE6EAFF);
  static const muted = Color(0xFF8F99C8);
  static const accent = Color(0xFF7CF0FF);
  static const accentDeep = Color(0xFF4B6BFF);
  static const sun = Color(0xFFFFD36B);
  static const danger = Color(0xFFFF7A8C);
}

/// Thème sombre « orbital » de l'app. Les couleurs sont posées une à une :
/// une palette générée depuis une graine donnait des surfaces lavande.
ThemeData orbitaleTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.dark,
    primary: OrbitaleColors.accent,
    onPrimary: Color(0xFF06102A),
    primaryContainer: OrbitaleColors.accentDeep,
    onPrimaryContainer: Colors.white,
    secondary: OrbitaleColors.sun,
    onSecondary: Color(0xFF2A1E00),
    secondaryContainer: OrbitaleColors.line,
    onSecondaryContainer: OrbitaleColors.text,
    error: OrbitaleColors.danger,
    onError: Color(0xFF2A0008),
    errorContainer: Color(0xFF3A1420),
    onErrorContainer: Color(0xFFFFD9DE),
    surface: OrbitaleColors.background,
    onSurface: OrbitaleColors.text,
    onSurfaceVariant: OrbitaleColors.muted,
    surfaceContainerLowest: OrbitaleColors.background,
    surfaceContainerLow: OrbitaleColors.surface,
    surfaceContainer: OrbitaleColors.surface,
    surfaceContainerHigh: OrbitaleColors.surfaceHigh,
    surfaceContainerHighest: OrbitaleColors.line,
    outline: Color(0xFF3A4578),
    outlineVariant: OrbitaleColors.line,
    inverseSurface: OrbitaleColors.text,
    onInverseSurface: OrbitaleColors.background,
    surfaceTint: Colors.transparent,
  );

  final base = ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: OrbitaleColors.background,
    useMaterial3: true,
  );
  final text = base.textTheme;

  return base.copyWith(
    textTheme: text.copyWith(
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w600),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      titleSmall: text.titleSmall?.copyWith(
        color: OrbitaleColors.muted,
        fontWeight: FontWeight.w600,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: OrbitaleColors.background,
      foregroundColor: OrbitaleColors.text,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      titleTextStyle: text.titleLarge?.copyWith(
        fontSize: 19,
        fontWeight: FontWeight.w600,
        color: OrbitaleColors.text,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
    ),
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: 20),
      iconColor: OrbitaleColors.muted,
    ),
    dividerTheme: const DividerThemeData(
      color: OrbitaleColors.line,
      thickness: 1,
      space: 1,
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: OrbitaleColors.surfaceHigh,
      contentTextStyle: TextStyle(color: OrbitaleColors.text),
      actionTextColor: OrbitaleColors.accent,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: OrbitaleColors.accent,
      linearTrackColor: OrbitaleColors.line,
    ),
    sliderTheme: const SliderThemeData(
      inactiveTrackColor: OrbitaleColors.line,
      showValueIndicator: ShowValueIndicator.never,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? const Color(0xFF06102A)
            : OrbitaleColors.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? OrbitaleColors.accent
            : OrbitaleColors.surfaceHigh,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? OrbitaleColors.accent
            : const Color(0xFF3A4578),
      ),
    ),
    tooltipTheme: const TooltipThemeData(
      decoration: BoxDecoration(
        color: OrbitaleColors.surfaceHigh,
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
      textStyle: TextStyle(color: OrbitaleColors.text),
    ),
  );
}
