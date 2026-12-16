import 'package:characters/characters.dart';

import '../protocol/messages.dart';
import 'text_diff.dart';

/// Transforme la saisie du clavier du téléphone en messages pour le PC.
class KeyComposer {
  KeyComposer(this._emit);

  final void Function(ClientMessage) _emit;
  final Set<Modifier> _sticky = {};

  /// Modificateurs collants actifs : appliqués à la prochaine touche.
  Set<Modifier> get sticky => Set.unmodifiable(_sticky);

  void toggleSticky(Modifier m) {
    if (!_sticky.remove(m)) _sticky.add(m);
  }

  /// Touche nommée (`enter`, `tab`…) avec les modificateurs collants.
  void special(String key) {
    _emit(KeyMsg(key, _takeMods(), KeyAction.press));
  }

  void onTextChanged(String before, String after) {
    final diff = TextDiff.compute(before, after);
    for (var i = 0; i < diff.deleted; i++) {
      _emit(const KeyMsg('backspace', [], KeyAction.press));
    }
    final text = diff.inserted;
    if (text.isEmpty) return;
    if (_sticky.isNotEmpty && text.characters.length == 1) {
      // Raccourci (Ctrl+C) : la lettre est envoyée en minuscule, la
      // majuscule automatique du clavier ne doit pas ajouter Maj.
      _emit(KeyMsg(text.toLowerCase(), _takeMods(), KeyAction.press));
      return;
    }
    _sticky.clear();
    for (final chunk in chunkText(text)) {
      _emit(TextMsg(chunk));
    }
  }

  List<Modifier> _takeMods() {
    final mods = _sticky.toList()..sort((a, b) => a.index - b.index);
    _sticky.clear();
    return mods;
  }

  /// Découpe [s] en morceaux d'au plus [max] unités UTF-16, sans couper un
  /// graphème (un emoji composé reste entier).
  static List<String> chunkText(String s, {int max = 1024}) {
    final chunks = <String>[];
    final current = StringBuffer();
    for (final g in s.characters) {
      if (current.length + g.length > max && current.isNotEmpty) {
        chunks.add(current.toString());
        current.clear();
      }
      current.write(g);
    }
    if (current.isNotEmpty) chunks.add(current.toString());
    return chunks;
  }
}
