import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';
import '../protocol/messages.dart';
import 'key_composer.dart';

/// Contenu du champ caché entre deux saisies : un espace, pour qu'un retour
/// arrière reste détectable même quand rien n'a été tapé.
const _sentinel = ' ';

/// Panneau clavier : un champ caché reçoit la saisie du clavier du téléphone,
/// et une barre offre les touches spéciales et les modificateurs collants.
class KeyboardPanel extends StatefulWidget {
  const KeyboardPanel({super.key, required this.send});

  final void Function(ClientMessage) send;

  @override
  State<KeyboardPanel> createState() => _KeyboardPanelState();
}

class _KeyboardPanelState extends State<KeyboardPanel> {
  late final KeyComposer _composer = KeyComposer((m) => widget.send(m));
  final _controller = TextEditingController.fromValue(
    const TextEditingValue(
      text: _sentinel,
      selection: TextSelection.collapsed(offset: _sentinel.length),
    ),
  );
  final _focus = FocusNode();
  String _last = _sentinel;

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _composer.onTextChanged(_last, text);
    if (_controller.value.composing.isValid &&
        !_controller.value.composing.isCollapsed) {
      // Mot en cours de composition (accents, saisie prédictive) : on ne
      // touche pas au champ, le clavier perdrait sa composition.
      _last = text;
    } else {
      _reset();
    }
    setState(() {});
  }

  void _reset() {
    _last = _sentinel;
    _controller.value = const TextEditingValue(
      text: _sentinel,
      selection: TextSelection.collapsed(offset: _sentinel.length),
    );
  }

  void _special(String key) {
    _composer.special(key);
    setState(() {});
    _focus.requestFocus();
  }

  void _toggle(Modifier m) {
    setState(() => _composer.toggleSticky(m));
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sticky = _composer.sticky;

    Widget keyButton(String key, String tooltip, Widget child) => Tooltip(
      message: tooltip,
      child: TextButton(
        onPressed: () => _special(key),
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 10),
        ),
        child: child,
      ),
    );

    Widget modChip(Modifier m, String label) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: FilterChip(
        label: Text(label),
        selected: sticky.contains(m),
        showCheckmark: false,
        onSelected: (_) => _toggle(m),
      ),
    );

    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Champ invisible qui garde le focus et reçoit la saisie.
          SizedBox(
            height: 1,
            child: Opacity(
              opacity: 0,
              child: TextField(
                controller: _controller,
                focusNode: _focus,
                autofocus: true,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.send,
                onChanged: _onChanged,
                onSubmitted: (_) => _special('enter'),
                onEditingComplete: () {},
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                modChip(Modifier.ctrl, 'Ctrl'),
                modChip(Modifier.alt, 'Alt'),
                modChip(Modifier.shift, l10n.keyShift),
                modChip(Modifier.meta, 'Win'),
                const SizedBox(width: 8),
                keyButton('escape', l10n.keyEscape, Text(l10n.keyEscape)),
                keyButton('tab', l10n.keyTab, Text(l10n.keyTab)),
                keyButton(
                  'enter',
                  l10n.keyEnter,
                  const Icon(Icons.keyboard_return),
                ),
                keyButton(
                  'backspace',
                  l10n.keyBackspace,
                  const Icon(Icons.backspace_outlined),
                ),
                keyButton('delete', l10n.keyDelete, Text(l10n.keyDelete)),
                keyButton('left', l10n.keyLeft, const Icon(Icons.arrow_back)),
                keyButton('up', l10n.keyUp, const Icon(Icons.arrow_upward)),
                keyButton(
                  'down',
                  l10n.keyDown,
                  const Icon(Icons.arrow_downward),
                ),
                keyButton(
                  'right',
                  l10n.keyRight,
                  const Icon(Icons.arrow_forward),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
