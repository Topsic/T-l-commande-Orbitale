import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orbitale/theme.dart';

void main() {
  group('palettes', () {
    for (final id in ThemeId.values) {
      final p = paletteOf(id);
      test('${id.name}: text is easy to read on every surface', () {
        for (final bg in [p.background, p.surface, p.surfaceHigh]) {
          expect(contrastRatio(p.text, bg), greaterThanOrEqualTo(7));
          expect(contrastRatio(p.muted, bg), greaterThanOrEqualTo(4.5));
        }
      });

      test('${id.name}: warning and error colors are readable', () {
        expect(contrastRatio(p.sun, p.background), greaterThanOrEqualTo(4.5));
        expect(
          contrastRatio(p.danger, p.background),
          greaterThanOrEqualTo(4.5),
        );
      });

      test('${id.name}: every accent swatch stays visible', () {
        for (final swatch in [null, ...accentSwatches]) {
          final accent = effectiveAccent(id, swatch);
          expect(
            contrastRatio(accent, p.background),
            greaterThanOrEqualTo(3),
            reason: 'swatch $swatch',
          );
          expect(
            contrastRatio(onColor(accent), accent),
            greaterThanOrEqualTo(4.5),
          );
        }
      });
    }
  });

  test('an accent that is already readable is kept as is', () {
    const violet = Color(0xFFC79BFF);
    expect(effectiveAccent(ThemeId.orbit, violet), violet);
  });

  test('a pale accent is darkened on the light theme', () {
    const cyan = Color(0xFF7CF0FF);
    final adjusted = effectiveAccent(ThemeId.light, cyan);
    expect(adjusted, isNot(cyan));
    expect(adjusted.computeLuminance(), lessThan(cyan.computeLuminance()));
  });

  test('hexOf gives #rrggbb', () {
    expect(hexOf(const Color(0xFF7CF0FF)), '#7cf0ff');
  });

  test('the theme follows the chosen palette and accent', () {
    final light = orbitaleTheme(id: ThemeId.light);
    expect(light.brightness, Brightness.light);
    expect(light.scaffoldBackgroundColor, paletteOf(ThemeId.light).background);

    const pink = Color(0xFFFF7AC6);
    final night = orbitaleTheme(id: ThemeId.night, accent: pink);
    expect(night.colorScheme.primary, pink);
    expect(night.extension<OrbitalePalette>()!.accent, pink);
  });

  test('themeIdFrom falls back to orbit', () {
    expect(themeIdFrom('aurora'), ThemeId.aurora);
    expect(themeIdFrom('nope'), ThemeId.orbit);
    expect(themeIdFrom(null), ThemeId.orbit);
  });

  test(
    'text uses the bundled faces: Unbounded for titles, Onest elsewhere',
    () {
      final t = orbitaleTheme().textTheme;
      expect(t.bodyLarge!.fontFamily, 'Onest');
      expect(t.labelLarge!.fontFamily, 'Onest');
      expect(t.titleMedium!.fontFamily, 'Onest');
      expect(t.headlineSmall!.fontFamily, 'Unbounded');
      expect(t.titleLarge!.fontFamily, 'Unbounded');
      expect(
        orbitaleTheme().appBarTheme.titleTextStyle!.fontFamily,
        'Unbounded',
      );
    },
  );
}
