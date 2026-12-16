import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../protocol/messages.dart';
import 'gesture_interpreter.dart';
import 'motion_accumulator.dart';

/// Surface du pavé tactile. Les déplacements sont regroupés et envoyés une
/// fois par image, tant qu'un doigt est posé.
class TouchpadView extends StatefulWidget {
  const TouchpadView({
    super.key,
    required this.send,
    this.sensitivity = 1.0,
    this.naturalScroll = false,
    this.haptics = true,
    this.hint,
  });

  final void Function(ClientMessage) send;
  final double sensitivity;
  final bool naturalScroll;
  final bool haptics;
  final String? hint;

  @override
  State<TouchpadView> createState() => _TouchpadViewState();
}

class _TouchpadViewState extends State<TouchpadView>
    with SingleTickerProviderStateMixin {
  late MotionAccumulator _motion;
  late GestureInterpreter _gestures;
  late final Ticker _ticker = createTicker((_) => _flush());
  int _fingers = 0;

  @override
  void initState() {
    super.initState();
    _build();
  }

  @override
  void didUpdateWidget(TouchpadView old) {
    super.didUpdateWidget(old);
    if (old.sensitivity != widget.sensitivity ||
        old.naturalScroll != widget.naturalScroll) {
      _gestures.cancel();
      _build();
    }
  }

  void _build() {
    _motion = MotionAccumulator(sensitivity: widget.sensitivity);
    _gestures = GestureInterpreter(
      emit: _emit,
      motion: _motion,
      naturalScroll: widget.naturalScroll,
    );
  }

  void _emit(ClientMessage m) {
    _flush();
    if (widget.haptics && m is ButtonMsg && m.a != BtnAction.up) {
      HapticFeedback.lightImpact();
    }
    widget.send(m);
  }

  void _flush() {
    final move = _motion.flush();
    if (move != null) widget.send(move);
    if (_fingers == 0 && _ticker.isActive) _ticker.stop();
  }

  @override
  void dispose() {
    _gestures.cancel();
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Listener(
      key: const Key('touchpad'),
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        _fingers++;
        if (!_ticker.isActive) _ticker.start();
        _gestures.pointerDown(e.pointer, e.localPosition, e.timeStamp);
      },
      onPointerMove: (e) =>
          _gestures.pointerMove(e.pointer, e.localPosition, e.timeStamp),
      onPointerUp: (e) {
        _fingers = (_fingers - 1).clamp(0, 10);
        _gestures.pointerUp(e.pointer, e.localPosition, e.timeStamp);
        _flush();
      },
      onPointerCancel: (e) {
        _fingers = 0;
        _gestures.cancel();
        _flush();
      },
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: scheme.primary.withValues(alpha: 0.25)),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              widget.hint ?? '',
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurface.withValues(alpha: 0.45)),
            ),
          ),
        ),
      ),
    );
  }
}
