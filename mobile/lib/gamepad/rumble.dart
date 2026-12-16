/// Vibrations demandées par les jeux (protocole v3).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vibration/vibration.dart';

/// Fait vibrer le téléphone.
abstract interface class Rumbler {
  /// Vibration continue, [intensity] de 0 à 1.
  void start(double intensity);

  void stop();
}

/// Vibreur du téléphone. Une vibration dure au plus [maxDuration] : si le PC
/// ne dit plus rien, elle s'arrête d'elle-même.
class DeviceRumbler implements Rumbler {
  static const maxDuration = Duration(seconds: 5);

  @override
  void start(double intensity) {
    Vibration.vibrate(
      duration: maxDuration.inMilliseconds,
      amplitude: (intensity * 255).round().clamp(1, 255),
    );
  }

  @override
  void stop() {
    Vibration.cancel();
  }
}

final rumblerProvider = Provider<Rumbler>((ref) => DeviceRumbler());

/// Dernière intensité demandée par le PC : le plus fort des deux moteurs.
final rumbleProvider = NotifierProvider<RumbleNotifier, double>(
  RumbleNotifier.new,
);

class RumbleNotifier extends Notifier<double> {
  @override
  double build() => 0;

  void report(double intensity) => state = intensity;

  void clear() => state = 0;
}
