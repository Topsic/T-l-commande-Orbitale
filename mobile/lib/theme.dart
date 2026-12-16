import 'package:material_ui/material_ui.dart';

/// Thèmes proposés dans les réglages. Le nom sert d'identifiant dans le
/// protocole (`theme.id`) et dans les préférences : ne pas renommer.
enum ThemeId { orbit, night, light, nebula, aurora, solar }

ThemeId themeIdFrom(String? name) => ThemeId.values.firstWhere(
  (t) => t.name == name,
  orElse: () => ThemeId.orbit,
);

/// Couleurs d'un thème, partagées avec la fenêtre du PC
/// (`desktop/ui/src/themes.ts`).
@immutable
class OrbitalePalette extends ThemeExtension<OrbitalePalette> {
  const OrbitalePalette({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceHigh,
    required this.line,
    required this.outline,
    required this.text,
    required this.muted,
    required this.accent,
    required this.planet,
    required this.sun,
    required this.danger,
  });

  final Brightness brightness;
  final Color background;
  final Color surface;
  final Color surfaceHigh;
  final Color line;
  final Color outline;
  final Color text;
  final Color muted;
  final Color accent;

  /// Planète du logo.
  final Color planet;

  /// Lune du logo, avertissements.
  final Color sun;
  final Color danger;

  @override
  OrbitalePalette copyWith({Color? accent}) => OrbitalePalette(
    brightness: brightness,
    background: background,
    surface: surface,
    surfaceHigh: surfaceHigh,
    line: line,
    outline: outline,
    text: text,
    muted: muted,
    accent: accent ?? this.accent,
    planet: planet,
    sun: sun,
    danger: danger,
  );

  @override
  OrbitalePalette lerp(OrbitalePalette? other, double t) =>
      t < 0.5 || other == null ? this : other;
}

const _darkSun = Color(0xFFFFD36B);
const _darkDanger = Color(0xFFFF7A8C);

const Map<ThemeId, OrbitalePalette> _palettes = {
  ThemeId.orbit: OrbitalePalette(
    brightness: Brightness.dark,
    background: Color(0xFF070A1A),
    surface: Color(0xFF0D1330),
    surfaceHigh: Color(0xFF131A3E),
    line: Color(0xFF1C2550),
    outline: Color(0xFF3A4578),
    text: Color(0xFFE6EAFF),
    muted: Color(0xFF8F99C8),
    accent: Color(0xFF7CF0FF),
    planet: Color(0xFF4B6BFF),
    sun: _darkSun,
    danger: _darkDanger,
  ),
  ThemeId.night: OrbitalePalette(
    brightness: Brightness.dark,
    background: Color(0xFF000000),
    surface: Color(0xFF0C0C10),
    surfaceHigh: Color(0xFF17171E),
    line: Color(0xFF24242E),
    outline: Color(0xFF3C3C4A),
    text: Color(0xFFF2F2F5),
    muted: Color(0xFF9C9CAB),
    accent: Color(0xFF9CC4FF),
    planet: Color(0xFF5A6CFF),
    sun: _darkSun,
    danger: _darkDanger,
  ),
  ThemeId.light: OrbitalePalette(
    brightness: Brightness.light,
    background: Color(0xFFF5F6FA),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFEBEDF4),
    line: Color(0xFFD9DDE9),
    outline: Color(0xFFA3AAC2),
    text: Color(0xFF12142A),
    muted: Color(0xFF545A78),
    accent: Color(0xFF2F4FE8),
    planet: Color(0xFF2F4FE8),
    sun: Color(0xFF8A5A0F),
    danger: Color(0xFFC81E3A),
  ),
  ThemeId.nebula: OrbitalePalette(
    brightness: Brightness.dark,
    background: Color(0xFF0E0718),
    surface: Color(0xFF180E2A),
    surfaceHigh: Color(0xFF22153A),
    line: Color(0xFF33224F),
    outline: Color(0xFF55407A),
    text: Color(0xFFF1E9FF),
    muted: Color(0xFFAC9BCC),
    accent: Color(0xFFC79BFF),
    planet: Color(0xFF8A4BFF),
    sun: _darkSun,
    danger: _darkDanger,
  ),
  ThemeId.aurora: OrbitalePalette(
    brightness: Brightness.dark,
    background: Color(0xFF04110E),
    surface: Color(0xFF0A1D18),
    surfaceHigh: Color(0xFF102923),
    line: Color(0xFF1B3B32),
    outline: Color(0xFF305E50),
    text: Color(0xFFE3FFF5),
    muted: Color(0xFF8FC2B1),
    accent: Color(0xFF5EF2B5),
    planet: Color(0xFF1FA77A),
    sun: _darkSun,
    danger: _darkDanger,
  ),
  ThemeId.solar: OrbitalePalette(
    brightness: Brightness.dark,
    background: Color(0xFF140C04),
    surface: Color(0xFF22150A),
    surfaceHigh: Color(0xFF2E1D0E),
    line: Color(0xFF46301A),
    outline: Color(0xFF6E4E2C),
    text: Color(0xFFFFF1DE),
    muted: Color(0xFFCCAC8A),
    accent: Color(0xFFFFC15E),
    planet: Color(0xFFE0612F),
    sun: Color(0xFFFFE29A),
    danger: _darkDanger,
  ),
};

OrbitalePalette paletteOf(ThemeId id) => _palettes[id]!;

/// Couleurs d'accent proposées en plus de celle du thème.
const accentSwatches = <Color>[
  Color(0xFF7CF0FF),
  Color(0xFF6E8BFF),
  Color(0xFFC79BFF),
  Color(0xFFFF7AC6),
  Color(0xFFFF8A7A),
  Color(0xFFFFC15E),
  Color(0xFF5EF2B5),
  Color(0xFFE6EAFF),
];

/// Rapport de contraste WCAG entre deux couleurs opaques (1 à 21).
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// Accent réellement utilisé : celui choisi (ou celui du thème), assombri ou
/// éclairci juste assez pour rester visible sur le fond (contraste ≥ 3).
Color effectiveAccent(ThemeId id, Color? chosen) {
  final p = paletteOf(id);
  final base = chosen ?? p.accent;
  final toward = p.brightness == Brightness.light
      ? const Color(0xFF000000)
      : const Color(0xFFFFFFFF);
  var c = base;
  for (var t = 0.05; contrastRatio(c, p.background) < 3 && t <= 1; t += 0.05) {
    c = Color.lerp(base, toward, t)!;
  }
  return c;
}

/// Texte posé sur [c] : sombre ou blanc, le plus lisible des deux.
Color onColor(Color c) {
  const dark = Color(0xFF0A0E1F);
  const light = Color(0xFFFFFFFF);
  return contrastRatio(dark, c) >= contrastRatio(light, c) ? dark : light;
}

String hexOf(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// Palette du thème courant.
extension PaletteOf on BuildContext {
  OrbitalePalette get palette =>
      Theme.of(this).extension<OrbitalePalette>() ?? paletteOf(ThemeId.orbit);
}

/// Police des titres : large et ronde, comme une orbite.
const displayFont = 'Unbounded';

/// Police du texte courant.
const bodyFont = 'Onest';

/// Thème de l'app. Les couleurs sont posées une à une : une palette générée
/// depuis une graine donnait des surfaces lavande.
ThemeData orbitaleTheme({ThemeId id = ThemeId.orbit, Color? accent}) {
  final effective = effectiveAccent(id, accent);
  final p = paletteOf(id).copyWith(accent: effective);
  final onAccent = onColor(effective);
  final scheme = ColorScheme(
    brightness: p.brightness,
    primary: p.accent,
    onPrimary: onAccent,
    primaryContainer: p.planet,
    onPrimaryContainer: onColor(p.planet),
    secondary: p.sun,
    onSecondary: onColor(p.sun),
    secondaryContainer: p.line,
    onSecondaryContainer: p.text,
    error: p.danger,
    onError: onColor(p.danger),
    errorContainer: Color.lerp(p.surface, p.danger, 0.22)!,
    onErrorContainer: p.text,
    surface: p.background,
    onSurface: p.text,
    onSurfaceVariant: p.muted,
    surfaceContainerLowest: p.background,
    surfaceContainerLow: p.surface,
    surfaceContainer: p.surface,
    surfaceContainerHigh: p.surfaceHigh,
    surfaceContainerHighest: p.line,
    outline: p.outline,
    outlineVariant: p.line,
    inverseSurface: p.text,
    onInverseSurface: p.background,
    surfaceTint: Colors.transparent,
  );

  final base = ThemeData(
    colorScheme: scheme,
    fontFamily: bodyFont,
    scaffoldBackgroundColor: p.background,
    useMaterial3: true,
    extensions: [p],
  );
  final text = base.textTheme;
  TextStyle? display(TextStyle? s, {double? size}) => s?.copyWith(
    fontFamily: displayFont,
    fontWeight: FontWeight.w500,
    fontSize: size,
    letterSpacing: -0.2,
    height: 1.2,
  );

  return base.copyWith(
    textTheme: text.copyWith(
      displaySmall: display(text.displaySmall, size: 32),
      headlineMedium: display(text.headlineMedium, size: 26),
      headlineSmall: display(text.headlineSmall, size: 22),
      titleLarge: display(text.titleLarge, size: 19),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      titleSmall: text.titleSmall?.copyWith(
        color: p.muted,
        fontWeight: FontWeight.w600,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: p.background,
      foregroundColor: p.text,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      titleTextStyle: display(
        text.titleLarge,
        size: 17,
      )?.copyWith(color: p.text),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: Size.fromHeight(56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: Size.fromHeight(56),
        foregroundColor: p.text,
        side: BorderSide(color: p.outline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: 20),
      iconColor: p.muted,
    ),
    dividerTheme: DividerThemeData(color: p.line, thickness: 1, space: 1),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.surfaceHigh,
      contentTextStyle: TextStyle(color: p.text),
      actionTextColor: p.accent,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.accent,
      linearTrackColor: p.line,
    ),
    sliderTheme: SliderThemeData(
      inactiveTrackColor: p.line,
      showValueIndicator: ShowValueIndicator.never,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? onAccent : p.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? p.accent : p.surfaceHigh,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? p.accent : p.outline,
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: p.surfaceHigh,
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
      textStyle: TextStyle(color: p.text),
    ),
  );
}
