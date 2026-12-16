import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../connection/connection_controller.dart';
import '../l10n/gen/app_localizations.dart';
import '../settings/settings.dart';
import '../theme.dart';
import 'pad_sender.dart';
import 'pad_state.dart';
import 'pad_status.dart';
import 'rumble.dart';

/// Manette Xbox plein écran, en paysage. Chaque commande suit ses propres
/// doigts : plusieurs appuis en même temps fonctionnent.
class GamepadScreen extends ConsumerStatefulWidget {
  const GamepadScreen({super.key});

  @override
  ConsumerState<GamepadScreen> createState() => _GamepadScreenState();
}

class _GamepadScreenState extends ConsumerState<GamepadScreen> {
  late final PadSender _sender;
  late final Rumbler _rumbler;
  late final RumbleNotifier _rumble;
  PadState _state = PadState.rest;
  bool _vibrating = false;

  @override
  void initState() {
    super.initState();
    _sender = PadSender(ref.read(connectionProvider.notifier).send);
    _rumbler = ref.read(rumblerProvider);
    _rumble = ref.read(rumbleProvider.notifier);
    // Nouvel essai : l'avis d'une visite précédente ne vaut plus.
    Future.microtask(() {
      if (mounted) ref.read(padStatusProvider.notifier).clear();
    });
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    _sender.end();
    _rumbler.stop();
    // Hors du démontage : Riverpod refuse une modification pendant celui-ci.
    final rumble = _rumble;
    Future.microtask(rumble.clear);
    SystemChrome.setPreferredOrientations(const []);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  /// Suit la dernière vibration demandée, tant que le réglage le permet et
  /// que le PC est joignable.
  void _applyRumble() {
    final intensity = ref.read(rumbleProvider);
    final allowed =
        (ref.read(settingsProvider).value?.padRumble ?? true) &&
        ref.read(connectionProvider) is Connected;
    if (allowed && intensity > 0) {
      _rumbler.start(intensity);
      _vibrating = true;
    } else if (_vibrating) {
      _rumbler.stop();
      _vibrating = false;
    }
  }

  void _change(PadState Function(PadState) edit, {bool pressed = false}) {
    final next = edit(_state);
    if (next == _state) return;
    if (pressed && (ref.read(settingsProvider).value?.haptics ?? true)) {
      HapticFeedback.selectionClick();
    }
    setState(() => _state = next);
    _sender.update(next);
  }

  Widget _button(String label, int bit, {double size = 64, String? text}) =>
      _PadButton(
        label: label,
        text: text ?? label,
        size: size,
        down: _state.buttons & bit != 0,
        onChanged: (down) =>
            _change((s) => s.withButton(bit, down: down), pressed: down),
      );

  Widget _trigger(String label, {required bool left}) => _PadButton(
    label: label,
    text: label,
    size: 56,
    wide: true,
    down: (left ? _state.lt : _state.rt) > 0,
    onChanged: (down) => _change(
      (s) => s.withTrigger(left: left, down: down),
      pressed: down,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(padStatusProvider);
    final deadzone = ref.watch(settingsProvider).value?.padDeadzone ?? 0.1;
    ref
      ..listen(rumbleProvider, (_, _) => _applyRumble())
      ..listen(connectionProvider, (_, _) => _applyRumble())
      ..listen(
        settingsProvider.select((s) => s.value?.padRumble),
        (_, _) => _applyRumble(),
      );

    final face = _Diamond(
      top: _button('Y', PadButton.y),
      left: _button('X', PadButton.x),
      right: _button('B', PadButton.b),
      bottom: _button('A', PadButton.a),
    );
    final dpad = _Diamond(
      top: _button(l10n.dpadUp, PadButton.up, size: 54, text: '▲'),
      left: _button(l10n.dpadLeft, PadButton.left, size: 54, text: '◀'),
      right: _button(l10n.dpadRight, PadButton.right, size: 54, text: '▶'),
      bottom: _button(l10n.dpadDown, PadButton.down, size: 54, text: '▼'),
    );

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            children: [
              Row(
                children: [
                  _trigger('LT', left: true),
                  const SizedBox(width: 8),
                  _button('LB', PadButton.lb, size: 56),
                  const Spacer(),
                  IconButton(
                    tooltip: l10n.gamepadClose,
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 8),
                  _button('Back', PadButton.back, size: 48, text: '⧉'),
                  const SizedBox(width: 12),
                  _button('Start', PadButton.start, size: 48, text: '☰'),
                  const Spacer(),
                  _button('RB', PadButton.rb, size: 56),
                  const SizedBox(width: 8),
                  _trigger('RT', left: false),
                ],
              ),
              if (status != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: _Notice(
                    status == 'no_driver' ? l10n.padNoDriver : l10n.padFailed,
                  ),
                ),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: _Half(
                        children: [
                          _Stick(
                            label: l10n.leftStick,
                            onMoved: (o) => _change(
                              (s) =>
                                  s.withLeftStick(applyDeadzone(o, deadzone)),
                            ),
                          ),
                          dpad,
                        ],
                      ),
                    ),
                    Expanded(
                      child: _Half(
                        children: [
                          face,
                          _Stick(
                            label: l10n.rightStick,
                            onMoved: (o) => _change(
                              (s) =>
                                  s.withRightStick(applyDeadzone(o, deadzone)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Une moitié de la manette, réduite d'un bloc sur les petits écrans.
class _Half extends StatelessWidget {
  const _Half({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Center(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [children[0], const SizedBox(width: 28), children[1]],
      ),
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: p.sun.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.sun.withValues(alpha: 0.5)),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: p.text),
      ),
    );
  }
}

/// Quatre commandes en croix.
class _Diamond extends StatelessWidget {
  const _Diamond({
    required this.top,
    required this.left,
    required this.right,
    required this.bottom,
  });

  final Widget top, left, right, bottom;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      top,
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [left, const SizedBox(width: 48), right],
      ),
      bottom,
    ],
  );
}

/// Bouton maintenu tant qu'un doigt au moins est posé dessus.
class _PadButton extends StatefulWidget {
  const _PadButton({
    required this.label,
    required this.text,
    required this.size,
    required this.down,
    required this.onChanged,
    this.wide = false,
  });

  final String label;
  final String text;
  final double size;
  final bool down;
  final bool wide;
  final ValueChanged<bool> onChanged;

  @override
  State<_PadButton> createState() => _PadButtonState();
}

class _PadButtonState extends State<_PadButton> {
  final _pointers = <int>{};

  void _down(PointerDownEvent e) {
    if (_pointers.add(e.pointer) && _pointers.length == 1) {
      widget.onChanged(true);
    }
  }

  void _up(PointerEvent e) {
    if (_pointers.remove(e.pointer) && _pointers.isEmpty) {
      widget.onChanged(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final down = widget.down;
    return Semantics(
      label: widget.label,
      button: true,
      excludeSemantics: true,
      onTap: () {
        widget.onChanged(true);
        widget.onChanged(false);
      },
      child: Listener(
        onPointerDown: _down,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 60),
          width: widget.wide ? widget.size * 1.5 : widget.size,
          height: widget.size,
          margin: const EdgeInsets.all(2),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: down ? p.accent : p.surfaceHigh,
            shape: widget.wide ? BoxShape.rectangle : BoxShape.circle,
            borderRadius: widget.wide ? BorderRadius.circular(14) : null,
            border: Border.all(color: down ? p.accent : p.line),
          ),
          child: Text(
            widget.text,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: down ? onColor(p.accent) : p.text,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// Stick analogique : suit le premier doigt posé, revient au centre au
/// relâchement. [onMoved] reçoit une position dans le disque unité, y vers
/// le bas.
class _Stick extends StatefulWidget {
  const _Stick({required this.label, required this.onMoved});

  final String label;
  final ValueChanged<Offset> onMoved;

  static const size = 150.0;

  @override
  State<_Stick> createState() => _StickState();
}

class _StickState extends State<_Stick> {
  int? _pointer;
  Offset _knob = Offset.zero;

  void _move(Offset local) {
    const radius = _Stick.size / 2;
    var v = (local - const Offset(radius, radius)) / radius;
    final d = v.distance;
    if (d > 1) v = v / d;
    setState(() => _knob = v);
    widget.onMoved(v);
  }

  void _release(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    setState(() => _knob = Offset.zero);
    widget.onMoved(Offset.zero);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const radius = _Stick.size / 2;
    const knob = 56.0;
    return Semantics(
      label: widget.label,
      excludeSemantics: true,
      child: Listener(
        onPointerDown: (e) {
          if (_pointer != null) return;
          _pointer = e.pointer;
          _move(e.localPosition);
        },
        onPointerMove: (e) {
          if (e.pointer == _pointer) _move(e.localPosition);
        },
        onPointerUp: _release,
        onPointerCancel: _release,
        child: Container(
          width: _Stick.size,
          height: _Stick.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: p.surface,
            border: Border.all(color: p.line),
          ),
          child: Stack(
            children: [
              Positioned(
                left: radius - knob / 2 + _knob.dx * (radius - knob / 2),
                top: radius - knob / 2 + _knob.dy * (radius - knob / 2),
                child: Container(
                  width: knob,
                  height: knob,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _pointer != null ? p.accent : p.surfaceHigh,
                    border: Border.all(color: p.outline),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.25),
                        blurRadius: 8,
                        offset: Offset(0, math.min(4, knob / 14)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
