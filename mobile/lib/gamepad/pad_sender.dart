import 'dart:async';

import '../protocol/messages.dart';
import 'pad_state.dart';

/// Envoie l'état de la manette à chaque changement, au plus une fois par
/// image (60 par seconde) : les changements d'une même image sont fusionnés
/// et seul le dernier part, à la fin de l'image.
class PadSender {
  PadSender(this._send);

  static const frame = Duration(microseconds: 16667);

  final void Function(ClientMessage) _send;
  PadState? _sent;
  PadState? _pending;
  Timer? _cooldown;
  bool _ended = false;

  void update(PadState state) {
    if (_ended) return;
    if (_cooldown != null) {
      _pending = state;
      return;
    }
    _emit(state);
  }

  void _emit(PadState state) {
    if (state == _sent) return;
    _sent = state;
    _send(state.toMessage());
    _cooldown = Timer(frame, _onFrame);
  }

  void _onFrame() {
    _cooldown = null;
    final pending = _pending;
    _pending = null;
    if (pending != null) _emit(pending);
  }

  /// L'écran manette se ferme : le PC débranche la manette.
  void end() {
    if (_ended) return;
    _ended = true;
    _cooldown?.cancel();
    _cooldown = null;
    _pending = null;
    _send(const PadEndMsg());
  }
}
