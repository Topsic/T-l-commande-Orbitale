import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';
import '../protocol/messages.dart' show Modifier;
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
    final settings = ref.watch(settingsProvider).value ?? const Settings();
    final shown = settings.shortcuts;
    final customs = settings.customShortcuts;
    final hidden = <Shortcut>[
      for (final id in ShortcutId.values)
        if (!shown.contains(id)) id,
      for (final c in customs)
        if (!shown.contains(c)) c,
    ];
    final notifier = ref.read(settingsProvider.notifier);
    void save(List<Shortcut> next) =>
        notifier.change((s) => s.copyWith(shortcuts: next));

    Future<void> edit([CustomShortcut? existing]) async {
      final result = await showModalBottomSheet<_EditResult>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => _CustomEditor(existing: existing),
      );
      if (result == null) return;
      await notifier.change((s) {
        final saved = switch (result) {
          _Saved(:final shortcut) => shortcut,
          _Deleted() => null,
        };
        if (existing == null) {
          return saved == null
              ? s
              : s.copyWith(
                  customShortcuts: [...s.customShortcuts, saved],
                  shortcuts: [...s.shortcuts, saved],
                );
        }
        List<T> swap<T>(List<T> list) => [
          for (final x in list)
            if (x is CustomShortcut && x.id == existing.id)
              ?(saved as T?)
            else
              x,
        ];
        return s.copyWith(
          customShortcuts: swap(s.customShortcuts),
          shortcuts: swap(s.shortcuts),
        );
      });
    }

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
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextButton.icon(
                    onPressed: customs.length < maxCustomShortcuts
                        ? () => edit()
                        : null,
                    icon: const Icon(Icons.add),
                    label: Text(l10n.customNew),
                  ),
                  if (customs.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 4, 0, 0),
                      child: Text(
                        l10n.customLongPressHint,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: context.palette.muted),
                      ),
                    ),
                ],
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
                key: ValueKey(id.prefKey),
                id: id,
                checked: true,
                onToggle: () => save([...shown]..remove(id)),
                onEdit: id is CustomShortcut ? () => edit(id) : null,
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
                key: ValueKey(id.prefKey),
                id: id,
                checked: false,
                onToggle: () => save([...shown, id]),
                onEdit: id is CustomShortcut ? () => edit(id) : null,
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
    required this.checked,
    required this.onToggle,
    this.onEdit,
    this.trailing,
  });

  final Shortcut id;
  final bool checked;
  final VoidCallback onToggle;

  /// Appui long : modifier un raccourci personnel.
  final VoidCallback? onEdit;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final detail = switch (id) {
      CustomShortcut(:final text?) => text,
      final CustomShortcut c => comboLabel(l10n, c),
      ShortcutId() => null,
    };
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        onTap: onToggle,
        onLongPress: onEdit,
        leading: Checkbox(
          key: Key('check-${id.prefKey}'),
          value: checked,
          onChanged: (_) => onToggle(),
        ),
        title: Row(
          children: [
            Icon(shortcutIcon(id), size: 20, color: context.palette.muted),
            const SizedBox(width: 12),
            Flexible(child: Text(shortcutLabel(l10n, id))),
          ],
        ),
        subtitle: detail == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(left: 32),
                child: Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
        trailing: trailing,
      ),
    );
  }
}

sealed class _EditResult {
  const _EditResult();
}

final class _Saved extends _EditResult {
  const _Saved(this.shortcut);
  final CustomShortcut shortcut;
}

final class _Deleted extends _EditResult {
  const _Deleted();
}

/// Feuille de création ou de modification d'un raccourci personnel.
class _CustomEditor extends StatefulWidget {
  const _CustomEditor({this.existing});

  final CustomShortcut? existing;

  @override
  State<_CustomEditor> createState() => _CustomEditorState();
}

class _CustomEditorState extends State<_CustomEditor> {
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _text = TextEditingController(text: widget.existing?.text);
  late bool _isText = widget.existing?.text != null;
  late String? _key = widget.existing?.keyName;
  late final Set<Modifier> _mods = {...?widget.existing?.mods};

  @override
  void initState() {
    super.initState();
    _name.addListener(_refresh);
    _text.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _name.dispose();
    _text.dispose();
    super.dispose();
  }

  CustomShortcut? get _result {
    final name = _name.text.trim();
    if (!isValidCustomName(name)) return null;
    final id =
        widget.existing?.id ??
        DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    if (_isText) {
      if (!isValidCustomText(_text.text)) return null;
      return CustomShortcut(id: id, name: name, text: _text.text);
    }
    final key = _key;
    if (key == null) return null;
    return CustomShortcut(
      id: id,
      name: name,
      keyName: key,
      mods: [
        for (final m in Modifier.values)
          if (_mods.contains(m)) m,
      ],
    );
  }

  Future<void> _pickKey() async {
    final l10n = AppLocalizations.of(context);
    final picked = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.customKey),
        content: SingleChildScrollView(
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final k in customKeyChoices)
                ChoiceChip(
                  label: Text(keyLabel(l10n, k)),
                  selected: k == _key,
                  onSelected: (_) => Navigator.of(context).pop(k),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null) setState(() => _key = picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final result = _result;
    final key = _key;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.customEditTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('custom-name'),
              controller: _name,
              maxLength: maxCustomNameLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: l10n.customName),
            ),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(
                  value: false,
                  icon: const Icon(Icons.keyboard_outlined),
                  label: Text(l10n.customCombo),
                ),
                ButtonSegment(
                  value: true,
                  icon: const Icon(Icons.short_text),
                  label: Text(l10n.customText),
                ),
              ],
              selected: {_isText},
              onSelectionChanged: (v) => setState(() => _isText = v.first),
            ),
            const SizedBox(height: 16),
            if (_isText)
              TextField(
                key: const Key('custom-text'),
                controller: _text,
                maxLength: maxCustomTextLength,
                minLines: 2,
                maxLines: 5,
                decoration: InputDecoration(
                  labelText: l10n.customTextField,
                  border: const OutlineInputBorder(),
                ),
              )
            else ...[
              Wrap(
                spacing: 8,
                children: [
                  for (final m in Modifier.values)
                    FilterChip(
                      label: Text(modifierLabel(l10n, m)),
                      selected: _mods.contains(m),
                      onSelected: (on) =>
                          setState(() => on ? _mods.add(m) : _mods.remove(m)),
                    ),
                ],
              ),
              ListTile(
                key: const Key('custom-key'),
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.customKey),
                trailing: Text(
                  key == null ? '—' : keyLabel(l10n, key),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                onTap: _pickKey,
              ),
              if (result != null)
                Text(
                  comboLabel(l10n, result),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(color: Theme.of(context).colorScheme.primary),
                ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                if (widget.existing != null)
                  TextButton.icon(
                    onPressed: () =>
                        Navigator.of(context).pop(const _Deleted()),
                    icon: const Icon(Icons.delete_outline),
                    label: Text(l10n.customDelete),
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (widget.existing != null) const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: result == null
                        ? null
                        : () => Navigator.of(context).pop(_Saved(result)),
                    child: Text(l10n.customSave),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
