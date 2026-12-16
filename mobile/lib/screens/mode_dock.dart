import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';

/// Ce que montre la télécommande sous le pavé.
enum RemoteMode { mouse, keyboard }

/// Barre des modes, en bas de l'écran, à portée du pouce : souris (pavé
/// seul), clavier, manette.
class ModeDock extends StatelessWidget {
  const ModeDock({
    super.key,
    required this.mode,
    required this.onMode,
    required this.onGamepad,
  });

  final RemoteMode mode;
  final ValueChanged<RemoteMode> onMode;
  final VoidCallback onGamepad;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Row(
            children: [
              _DockButton(
                icon: Icons.mouse_outlined,
                label: l10n.modeMouse,
                selected: mode == RemoteMode.mouse,
                onTap: () => onMode(RemoteMode.mouse),
              ),
              _DockButton(
                icon: Icons.keyboard_outlined,
                label: l10n.keyboard,
                selected: mode == RemoteMode.keyboard,
                onTap: () => onMode(
                  mode == RemoteMode.keyboard
                      ? RemoteMode.mouse
                      : RemoteMode.keyboard,
                ),
              ),
              _DockButton(
                icon: Icons.sports_esports_outlined,
                label: l10n.gamepad,
                selected: false,
                onTap: onGamepad,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DockButton extends StatelessWidget {
  const _DockButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? scheme.primary : scheme.onSurfaceVariant;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected
              ? scheme.primary.withValues(alpha: 0.14)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: SizedBox(
              height: 48,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 20, color: fg),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fg,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
