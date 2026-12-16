import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';
import '../settings/settings.dart';
import '../shortcuts/shortcuts.dart';
import '../theme.dart';

/// Choix et ordre des raccourcis du mode une main. Les raccourcis affichés
/// sont en haut, dans leur ordre, et se rangent en les faisant glisser.
class ShortcutsScreen extends ConsumerWidget {
  const ShortcutsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final shown =
        (ref.watch(settingsProvider).value ?? const Settings()).shortcuts;
    final hidden = [
      for (final id in ShortcutId.values)
        if (!shown.contains(id)) id,
    ];
    final notifier = ref.read(settingsProvider.notifier);
    void save(List<ShortcutId> next) =>
        notifier.change((s) => s.copyWith(shortcuts: next));

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.shortcutsTitle),
        actions: [
          TextButton(
            onPressed: () => save(defaultShortcuts),
            child: Text(l10n.shortcutsReset),
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Text(
                l10n.shortcutsHint,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: context.palette.muted),
              ),
            ),
          ),
          SliverReorderableList(
            itemCount: shown.length,
            onReorderItem: (from, to) {
              final next = [...shown];
              next.insert(to, next.removeAt(from));
              save(next);
            },
            itemBuilder: (context, i) {
              final id = shown[i];
              return _Row(
                key: ValueKey(id),
                id: id,
                label: shortcutLabel(l10n, id),
                checked: true,
                onToggle: () => save([...shown]..remove(id)),
                trailing: ReorderableDragStartListener(
                  index: i,
                  child: const Padding(
                    padding: EdgeInsets.all(12),
                    child: Icon(Icons.drag_handle),
                  ),
                ),
              );
            },
          ),
          if (shown.isNotEmpty && hidden.isNotEmpty)
            const SliverToBoxAdapter(child: Divider(height: 24)),
          SliverList.builder(
            itemCount: hidden.length,
            itemBuilder: (context, i) {
              final id = hidden[i];
              return _Row(
                key: ValueKey(id),
                id: id,
                label: shortcutLabel(l10n, id),
                checked: false,
                onToggle: () => save([...shown, id]),
              );
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    super.key,
    required this.id,
    required this.label,
    required this.checked,
    required this.onToggle,
    this.trailing,
  });

  final ShortcutId id;
  final String label;
  final bool checked;
  final VoidCallback onToggle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: ListTile(
      onTap: onToggle,
      leading: Checkbox(
        key: Key('check-${id.name}'),
        value: checked,
        onChanged: (_) => onToggle(),
      ),
      title: Row(
        children: [
          Icon(shortcutIcon(id), size: 20, color: context.palette.muted),
          const SizedBox(width: 12),
          Flexible(child: Text(label)),
        ],
      ),
      trailing: trailing,
    ),
  );
}
