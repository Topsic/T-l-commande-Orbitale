/// Garde le Wi-Fi en mode basse latence pendant une session.
///
/// Android met la puce Wi-Fi en veille entre deux paquets pour économiser la
/// batterie ; le réveil ajoute des dizaines de millisecondes, ce qui fait
/// avancer le curseur par à-coups.
library;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connection_controller.dart';

abstract class WifiLock {
  Future<void> acquire();
  Future<void> release();
}

/// Verrou Android (`WifiManager.WifiLock`), sans effet ailleurs.
class PlatformWifiLock implements WifiLock {
  const PlatformWifiLock();

  static const _channel = MethodChannel('orbitale/wifi');

  @override
  Future<void> acquire() => _call('acquire');

  @override
  Future<void> release() => _call('release');

  Future<void> _call(String method) async {
    try {
      await _channel.invokeMethod<void>(method);
    } on MissingPluginException {
      // iOS, tests : pas de verrou, rien à faire.
    } on PlatformException {
      // Le verrou est une optimisation : la session continue sans.
    }
  }
}

/// Prend le verrou en entrant dans une session, le rend en la quittant.
void syncWifiLock(ConnState? previous, ConnState next, WifiLock lock) {
  final was = previous is Connected;
  final isNow = next is Connected;
  if (!was && isNow) lock.acquire();
  if (was && !isNow) lock.release();
}

final wifiLockProvider = Provider<WifiLock>((ref) => const PlatformWifiLock());

/// À écouter depuis la racine de l'appli.
final wifiLockKeeperProvider = Provider<void>((ref) {
  final lock = ref.watch(wifiLockProvider);
  ref.listen<ConnState>(
    connectionProvider,
    (previous, next) => syncWifiLock(previous, next, lock),
  );
  ref.onDispose(lock.release);
});
