import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';
import '../settings/settings.dart';
import '../theme.dart';

String themeName(AppLocalizations l10n, ThemeId id) => switch (id) {
  ThemeId.orbit => l10n.themeOrbit,
  ThemeId.night => l10n.themeNight,
  ThemeId.light => l10n.themeLight,
  ThemeId.nebula => l10n.themeNebula,
  ThemeId.aurora => l10n.themeAurora,
  ThemeId.solar => l10n.themeSolar,
};

/// Noms des pastilles, dans l'ordre de [accentSwatches].
List<String> _swatchNames(AppLocalizations l10n) => [
  l10n.accentCyan,
  l10n.accentBlue,
  l10n.accentViolet,
  l10n.accentPink,
  l10n.accentCoral,
  l10n.accentAmber,
  l10n.accentMint,
  l10n.accentMoon,
];

/// Choix du thème (vignettes qui montrent ses vraies couleurs) puis de la
/// couleur d'accent.
class AppearancePicker extends ConsumerWidget {
  const AppearancePicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final s = ref.watch(settingsProvider).value ?? const Settings();
    final notifier = ref.read(settingsProvider.notifier);
    final text = Theme.of(context).textTheme;
    final names = _swatchNames(l10n);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            itemCount: ThemeId.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final id = ThemeId.values[i];
              return _ThemeTile(
                id: id,
                accent: s.accent,
                label: themeName(l10n, id),
                selected: s.themeId == id,
                onTap: () => notifier.change((s) => s.copyWith(themeId: id)),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
          child: Text(l10n.accentColor, style: text.bodyLarge),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Wrap(
            spacing: 2,
            runSpacing: 2,
            children: [
              _Swatch(
                color: paletteOf(s.themeId).accent,
                label: l10n.accentAuto,
                selected: s.accent == null,
                auto: true,
                onTap: () =>
                    notifier.change((s) => s.copyWith(clearAccent: true)),
              ),
              for (var i = 0; i < accentSwatches.length; i++)
                _Swatch(
                  color: effectiveAccent(s.themeId, accentSwatches[i]),
                  label: names[i],
                  selected: s.accent == accentSwatches[i],
                  onTap: () => notifier.change(
                    (s) => s.copyWith(accent: accentSwatches[i]),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Text(
            l10n.accentHint,
            style: text.bodySmall?.copyWith(color: context.palette.muted),
          ),
        ),
      ],
    );
  }
}

/// Aperçu miniature d'un thème : fond, une carte, un bouton à l'accent.
class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.id,
    required this.accent,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final ThemeId id;
  final Color? accent;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(id);
    final shown = effectiveAccent(id, accent);
    final ring = context.palette.accent;
    return Semantics(
      label: label,
      button: true,
      selected: selected,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 72,
              height: 64,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: selected ? ring : context.palette.line,
                  width: selected ? 2 : 1,
                ),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: p.background,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 14,
                        decoration: BoxDecoration(
                          color: p.surfaceHigh,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        width: 26,
                        height: 10,
                        decoration: BoxDecoration(
                          color: shown,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: selected ? context.palette.text : context.palette.muted,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pastille de couleur, 48 dp de zone tactile.
class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
    this.auto = false,
  });

  final Color color;
  final String label;
  final bool selected;
  final bool auto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      label: label,
      button: true,
      selected: selected,
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: InkResponse(
          onTap: onTap,
          radius: 24,
          child: SizedBox.square(
            dimension: 48,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color,
                  border: Border.all(
                    color: selected ? p.text : Colors.transparent,
                    width: 2,
                    strokeAlign: BorderSide.strokeAlignOutside,
                  ),
                ),
                child: selected
                    ? Icon(Icons.check, size: 18, color: onColor(color))
                    : auto
                    ? Icon(Icons.auto_awesome, size: 16, color: onColor(color))
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
