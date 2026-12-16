/// Traduit les événements de doigts du pavé en messages pour le PC.
library;

import 'dart:ui' show Offset;

import '../protocol/messages.dart';
import 'motion_accumulator.dart';

/// Durée maximale d'un appui pour qu'il compte comme un tap.
const tapMaxDuration = Duration(milliseconds: 200);

/// Distance maximale parcourue par un doigt pendant un tap.
const tapSlop = 10.0;

/// Délai, après un tap, pendant lequel un nouvel appui démarre un glisser.
const dragWindow = Duration(milliseconds: 300);

/// Pixels de doigt pour un cran de molette.
const scrollPixelsPerTick = 20.0;

class GestureInterpreter {
  GestureInterpreter({
    required this._emit,
    required this._motion,
    this.naturalScroll = false,
  });

  final void Function(ClientMessage) _emit;
  final MotionAccumulator _motion;
  final bool naturalScroll;

  final Map<int, _Finger> _fingers = {};
  Duration _gestureStart = Duration.zero;
  int _maxFingers = 0;
  bool _moved = false;
  bool _dragging = false;
  Duration? _lastTapAt;

  void pointerDown(int id, Offset p, Duration t) {
    if (_fingers.isEmpty) {
      _gestureStart = t;
      _maxFingers = 0;
      _moved = false;
      final lastTap = _lastTapAt;
      if (lastTap != null && t - lastTap <= dragWindow) {
        _dragging = true;
        _emit(const ButtonMsg(MouseBtn.left, BtnAction.down));
      }
      _lastTapAt = null;
    }
    _fingers[id] = _Finger(p, t);
    if (_fingers.length > _maxFingers) _maxFingers = _fingers.length;
  }

  void pointerMove(int id, Offset p, Duration t) {
    final f = _fingers[id];
    if (f == null) return;
    final delta = p - f.last;
    final dt = t - f.lastAt;
    f
      ..last = p
      ..lastAt = t;
    if ((p - f.start).distance > tapSlop) _moved = true;

    if (_fingers.length >= 2) {
      if (_dragging) return;
      // Chaque doigt contribue pour sa part : deux doigts qui descendent de
      // 40 px font défiler de 40 px.
      final share = 1 / _fingers.length;
      final sign = naturalScroll ? -1 : 1;
      final dx = delta.dx * share * sign / scrollPixelsPerTick;
      final dy = delta.dy * share * sign / scrollPixelsPerTick;
      if (dx != 0 || dy != 0) _emit(ScrollMsg(dx, dy));
    } else if (_maxFingers == 1) {
      _motion.add(delta.dx, delta.dy, dt);
    }
  }

  void pointerUp(int id, Offset p, Duration t) {
    if (_fingers.remove(id) == null || _fingers.isNotEmpty) return;
    if (_dragging) {
      _dragging = false;
      _emit(const ButtonMsg(MouseBtn.left, BtnAction.up));
      return;
    }
    final isTap = !_moved && t - _gestureStart <= tapMaxDuration;
    if (!isTap) return;
    if (_maxFingers == 1) {
      _emit(const ButtonMsg(MouseBtn.left, BtnAction.click));
      _lastTapAt = t;
    } else {
      _emit(const ButtonMsg(MouseBtn.right, BtnAction.click));
    }
  }

  /// Geste interrompu (écran quitté, appel entrant) : relâche le bouton.
  void cancel() {
    if (_dragging) _emit(const ButtonMsg(MouseBtn.left, BtnAction.up));
    _dragging = false;
    _fingers.clear();
    _lastTapAt = null;
    _maxFingers = 0;
    _moved = false;
  }
}

class _Finger {
  _Finger(this.start, Duration at) : last = start, lastAt = at;

  final Offset start;
  Offset last;
  Duration lastAt;
}
