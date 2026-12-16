/// Cumule les déplacements du doigt entre deux images et les convertit en
/// déplacement du curseur, avec sensibilité et accélération.
library;

import 'dart:math' as math;

import '../protocol/messages.dart';

class MotionAccumulator {
  MotionAccumulator({this.sensitivity = 1.0});

  /// Multiplicateur réglé par l'utilisateur.
  final double sensitivity;

  /// Sous cette vitesse (px/ms), le mouvement est reproduit tel quel : la
  /// précision prime pour viser un petit bouton.
  static const accelThreshold = 0.3;

  /// Gain supplémentaire par px/ms au-delà du seuil.
  static const accelSlope = 1.2;

  /// Gain maximal, pour qu'un geste vif reste contrôlable.
  static const maxGain = 3.5;

  double _dx = 0;
  double _dy = 0;

  /// Ajoute un déplacement du doigt de ([dx], [dy]) pixels effectué en [dt].
  void add(double dx, double dy, Duration dt) {
    final ms = math.max(dt.inMicroseconds / 1000, 1.0);
    final speed = math.sqrt(dx * dx + dy * dy) / ms;
    final gain = sensitivity * _accel(speed);
    _dx += dx * gain;
    _dy += dy * gain;
  }

  /// Courbe monotone : 1 jusqu'au seuil, puis linéaire, plafonnée.
  static double _accel(double speed) {
    if (speed <= accelThreshold) return 1;
    return math.min(1 + (speed - accelThreshold) * accelSlope, maxGain);
  }

  /// Déplacement cumulé depuis le dernier appel, ou null s'il n'y en a pas.
  MoveMsg? flush() {
    if (_dx == 0 && _dy == 0) return null;
    final msg = MoveMsg(_dx, _dy);
    _dx = 0;
    _dy = 0;
    return msg;
  }
}
