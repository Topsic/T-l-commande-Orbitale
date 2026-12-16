import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';

/// Guide des gestes, posé sur le pavé la première fois.
class GestureGuide extends StatelessWidget {
  const GestureGuide({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final rows = [
      (Icons.swipe_outlined, l10n.gestureMove),
      (Icons.touch_app_outlined, l10n.gestureTap),
      (Icons.pan_tool_outlined, l10n.gestureTwoFingers),
      (Icons.open_with, l10n.gestureDrag),
    ];
    return ColoredBox(
      // Le pavé reste visible derrière, assombri.
      color: scheme.surface.withValues(alpha: 0.72),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Material(
            color: scheme.surfaceContainerHigh,
            elevation: 8,
            shadowColor: Colors.black.withValues(alpha: 0.5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: scheme.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.gesturesTitle, style: text.titleLarge),
                  const SizedBox(height: 20),
                  for (final (icon, label) in rows)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(icon, color: scheme.primary, size: 22),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              label,
                              style: text.bodyLarge?.copyWith(height: 1.35),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 4),
                  FilledButton(
                    onPressed: onDone,
                    child: Text(l10n.gesturesDone),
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
