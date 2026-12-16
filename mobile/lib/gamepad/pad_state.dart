import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show Offset;

import '../protocol/messages.dart';

/// Boutons de la manette : les bits XInput (`docs/protocol.md`, §4).
abstract final class PadButton {
  static const up = 0x0001;
  static const down = 0x0002;
  static const left = 0x0004;
  static const right = 0x0008;
  static const start = 0x0010;
  static const back = 0x0020;
  static const leftThumb = 0x0040;
  static const rightThumb = 0x0080;
  static const lb = 0x0100;
  static const rb = 0x0200;
  static const a = 0x1000;
  static const b = 0x2000;
  static const x = 0x4000;
  static const y = 0x8000;
}

/// État complet de la manette. Sticks dans [-1, 1], haut positif ;
/// gâchettes dans [0, 1].
@immutable
class PadState {
  const PadState({
    this.buttons = 0,
    this.lx = 0,
    this.ly = 0,
    this.rx = 0,
    this.ry = 0,
    this.lt = 0,
    this.rt = 0,
  });

  static const rest = PadState();

  final int buttons;
  final double lx, ly, rx, ry, lt, rt;

  PadState _copy({
    int? buttons,
    double? lx,
    double? ly,
    double? rx,
    double? ry,
    double? lt,
    double? rt,
  }) => PadState(
    buttons: buttons ?? this.buttons,
    lx: lx ?? this.lx,
    ly: ly ?? this.ly,
    rx: rx ?? this.rx,
    ry: ry ?? this.ry,
    lt: lt ?? this.lt,
    rt: rt ?? this.rt,
  );

  PadState withButton(int bit, {required bool down}) =>
      _copy(buttons: down ? buttons | bit : buttons & ~bit);

  /// [screen] : position du stick à l'écran, y vers le bas, dans [-1, 1].
  PadState withLeftStick(Offset screen) =>
      _copy(lx: _unit(screen.dx), ly: _unit(-screen.dy));

  PadState withRightStick(Offset screen) =>
      _copy(rx: _unit(screen.dx), ry: _unit(-screen.dy));

  PadState withTrigger({required bool left, required bool down}) =>
      left ? _copy(lt: down ? 1 : 0) : _copy(rt: down ? 1 : 0);

  PadMsg toMessage() =>
      PadMsg(buttons: buttons, lx: lx, ly: ly, rx: rx, ry: ry, lt: lt, rt: rt);

  static double _unit(double v) => v.clamp(-1.0, 1.0) + 0.0;

  @override
  bool operator ==(Object other) =>
      other is PadState &&
      other.buttons == buttons &&
      other.lx == lx &&
      other.ly == ly &&
      other.rx == rx &&
      other.ry == ry &&
      other.lt == lt &&
      other.rt == rt;

  @override
  int get hashCode => Object.hash(buttons, lx, ly, rx, ry, lt, rt);
}

/// Zone morte d'un stick : sous [deadzone], le stick vaut 0 ; au-delà, la
/// course restante est remise à l'échelle de 0 à 1, sans saut.
Offset applyDeadzone(Offset v, double deadzone) {
  if (deadzone <= 0) return v;
  final d = v.distance;
  if (d <= deadzone) return Offset.zero;
  return v / d * ((d - deadzone) / (1 - deadzone));
}
