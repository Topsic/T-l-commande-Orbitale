import 'dart:math' as math;

import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../protocol/messages.dart';
import '../screens/star_field.dart';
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

  /// Position de chaque doigt posé, pour le retour visuel.
  final Map<int, Offset> _touches = {};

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
        setState(() => _touches[e.pointer] = e.localPosition);
        _fingers++;
        if (!_ticker.isActive) _ticker.start();
        _gestures.pointerDown(e.pointer, e.localPosition, e.timeStamp);
      },
      onPointerMove: (e) {
        setState(() => _touches[e.pointer] = e.localPosition);
        _gestures.pointerMove(e.pointer, e.localPosition, e.timeStamp);
      },
      onPointerUp: (e) {
        setState(() => _touches.remove(e.pointer));
        _fingers = (_fingers - 1).clamp(0, 10);
        _gestures.pointerUp(e.pointer, e.localPosition, e.timeStamp);
        _flush();
      },
      onPointerCancel: (e) {
        setState(_touches.clear);
        _fingers = 0;
        _gestures.cancel();
        _flush();
      },
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ClipRRect(
              borderRadius: BorderRadius.all(Radius.circular(24)),
              child: StarField(intensity: 0.55),
            ),
            Center(
              child: AnimatedOpacity(
                opacity: _touches.isEmpty ? 1 : 0,
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    widget.hint ?? '',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
                      height: 1.6,
                    ),
                  ),
                ),
              ),
            ),
            for (final p in _touches.values)
              Positioned(
                left: p.dx - _dotRadius,
                top: p.dy - _dotRadius,
                child: IgnorePointer(
                  child: SizedBox.square(
                    key: const Key('touch-dot'),
                    dimension: _dotRadius * 2,
                    child: CustomPaint(
                      painter: _TouchOrbitPainter(scheme.primary),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Rayon du repère affiché sous un doigt, à peu près la taille d'un pouce.
const _dotRadius = 26.0;

/// Repère sous le doigt : une planète et son orbite inclinée, comme le logo.
class _TouchOrbitPainter extends CustomPainter {
  const _TouchOrbitPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas
      ..drawCircle(c, r * 0.62, Paint()..color = color.withValues(alpha: 0.1))
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(-24 * math.pi / 180)
      ..drawOval(
        Rect.fromCenter(center: Offset.zero, width: r * 2, height: r * 0.9),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = color.withValues(alpha: 0.6),
      )
      ..restore()
      ..drawCircle(c, r * 0.22, Paint()..color = color.withValues(alpha: 0.9));
  }

  @override
  bool shouldRepaint(_TouchOrbitPainter old) => old.color != color;
}
