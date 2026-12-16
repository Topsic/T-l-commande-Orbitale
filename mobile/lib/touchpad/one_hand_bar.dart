import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';
import '../protocol/messages.dart';
import '../shortcuts/shortcuts.dart';
import '../theme.dart';
import 'gesture_interpreter.dart' show scrollPixelsPerTick;

/// Mode une main : une rangée de raccourcis, puis une barre de clics et de
/// défilement à portée du pouce. Gaucher : la barre est en miroir.
class OneHandBar extends StatelessWidget {
  const OneHandBar({
    super.key,
    required this.send,
    required this.leftHanded,
    required this.naturalScroll,
    required this.haptics,
    required this.shortcuts,
  });

  final void Function(ClientMessage) send;
  final bool leftHanded;
  final bool naturalScroll;
  final bool haptics;
  final List<ShortcutId> shortcuts;

  /// Hauteur de la barre : au moins 56 dp pour le pouce.
  static const barHeight = 64.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Droitier : du centre vers le bord droit, clic droit, clic gauche, puis
    // la bande de défilement là où le pouce repose. Gaucher : l'inverse.
    final bar = <Widget>[
      Expanded(
        flex: 2,
        child: _RightClick(
          label: l10n.oneHandRightClick,
          onTap: () {
            if (haptics) HapticFeedback.selectionClick();
            send(const ButtonMsg(MouseBtn.right, BtnAction.click));
          },
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        flex: 3,
        child: _LeftClick(
          label: l10n.oneHandLeftClick,
          send: send,
          haptics: haptics,
        ),
      ),
      const SizedBox(width: 8),
      _ScrollStrip(
        label: l10n.oneHandScroll,
        send: send,
        sign: naturalScroll ? -1 : 1,
      ),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (shortcuts.isNotEmpty)
          SizedBox(
            key: const Key('shortcut-row'),
            height: 48,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              reverse: leftHanded,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: shortcuts.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final id = shortcuts[i];
                return _ShortcutChip(
                  icon: shortcutIcon(id),
                  label: shortcutLabel(l10n, id),
                  onTap: () {
                    if (haptics) HapticFeedback.selectionClick();
                    send(shortcutMessage(id));
                  },
                );
              },
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SizedBox(
            height: barHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: leftHanded ? bar.reversed.toList() : bar,
            ),
          ),
        ),
      ],
    );
  }
}

/// Clic gauche : enfoncé tant que le doigt reste posé, pour glisser-déposer.
class _LeftClick extends StatefulWidget {
  const _LeftClick({
    required this.label,
    required this.send,
    required this.haptics,
  });

  final String label;
  final void Function(ClientMessage) send;
  final bool haptics;

  @override
  State<_LeftClick> createState() => _LeftClickState();
}

class _LeftClickState extends State<_LeftClick> {
  int? _pointer;

  void _down(PointerDownEvent e) {
    if (_pointer != null) return;
    if (widget.haptics) HapticFeedback.lightImpact();
    widget.send(const ButtonMsg(MouseBtn.left, BtnAction.down));
    setState(() => _pointer = e.pointer);
  }

  void _release(PointerEvent e) {
    if (e.pointer != _pointer) return;
    widget.send(const ButtonMsg(MouseBtn.left, BtnAction.up));
    setState(() => _pointer = null);
  }

  @override
  void dispose() {
    // Écran quitté le doigt posé : ne pas laisser le bouton enfoncé sur le PC.
    if (_pointer != null) {
      widget.send(const ButtonMsg(MouseBtn.left, BtnAction.up));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final pressed = _pointer != null;
    return Semantics(
      label: widget.label,
      button: true,
      excludeSemantics: true,
      onTap: () => widget.send(const ButtonMsg(MouseBtn.left, BtnAction.click)),
      child: Listener(
        onPointerDown: _down,
        onPointerUp: _release,
        onPointerCancel: _release,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          decoration: BoxDecoration(
            color: pressed
                ? Color.lerp(p.surfaceHigh, p.accent, 0.28)
                : p.surfaceHigh,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: pressed ? p.accent : p.line),
          ),
          alignment: Alignment.center,
          child: Text(
            widget.label,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(color: pressed ? p.text : p.muted),
          ),
        ),
      ),
    );
  }
}

class _RightClick extends StatelessWidget {
  const _RightClick({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      label: label,
      button: true,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: p.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Center(
            child: Text(
              label,
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(color: p.muted),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bande verticale : glisser fait défiler. Pas de seuil de départ, elle ne
/// sert qu'à ça.
class _ScrollStrip extends StatelessWidget {
  const _ScrollStrip({
    required this.label,
    required this.send,
    required this.sign,
  });

  final String label;
  final void Function(ClientMessage) send;
  final int sign;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      label: label,
      excludeSemantics: true,
      onScrollUp: () => send(ScrollMsg(0, -3.0 * sign)),
      onScrollDown: () => send(ScrollMsg(0, 3.0 * sign)),
      child: Listener(
        onPointerMove: (e) {
          final dy = e.delta.dy * sign / scrollPixelsPerTick;
          if (dy != 0) send(ScrollMsg(0, dy));
        },
        child: Container(
          width: 56,
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: p.line),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.keyboard_arrow_up, size: 18, color: p.muted),
              for (var i = 0; i < 3; i++)
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 1.5),
                  width: 18,
                  height: 2,
                  decoration: BoxDecoration(
                    color: p.outline,
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
              Icon(Icons.keyboard_arrow_down, size: 18, color: p.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShortcutChip extends StatelessWidget {
  const _ShortcutChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      label: label,
      button: true,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: p.surface,
        shape: StadiumBorder(side: BorderSide(color: p.line)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: p.accent),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(color: p.text),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
