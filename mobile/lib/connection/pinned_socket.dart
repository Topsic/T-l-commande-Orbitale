/// Connexion WSS au PC, avec épinglage du certificat lu dans le QR code.
library;

import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// Canal texte vers le PC.
abstract class RemoteSocket {
  Stream<String> get incoming;
  void send(String text);
  Future<void> close();
}

typedef SocketConnector = Future<RemoteSocket> Function(
  String host,
  int port,
  String fingerprint,
  Duration timeout,
);

/// Le PC n'a pas pu être joint à cette adresse.
class SocketUnreachable implements Exception {
  const SocketUnreachable(this.reason);

  final String reason;

  @override
  String toString() => 'SocketUnreachable: $reason';
}

/// Connecteur de production.
///
/// Le certificat du PC est auto-signé : la validation standard échoue
/// toujours, et `badCertificateCallback` n'accepte alors que le certificat
/// dont l'empreinte SHA-256 est celle du QR code.
Future<RemoteSocket> connectPinned(
  String host,
  int port,
  String fingerprint,
  Duration timeout,
) async {
  final client = HttpClient()
    ..connectionTimeout = timeout
    ..badCertificateCallback = (cert, _, _) =>
        sha256.convert(cert.der).toString() == fingerprint.toLowerCase();
  try {
    final ws = await WebSocket.connect(
      'wss://$host:$port/',
      customClient: client,
    ).timeout(timeout);
    return _IoSocket(ws);
  } on Object catch (e) {
    client.close(force: true);
    throw SocketUnreachable('$host:$port — $e');
  }
}

class _IoSocket implements RemoteSocket {
  _IoSocket(this._ws);

  final WebSocket _ws;

  @override
  Stream<String> get incoming =>
      _ws.where((event) => event is String).cast<String>();

  @override
  void send(String text) {
    if (_ws.readyState == WebSocket.open) _ws.add(text);
  }

  @override
  Future<void> close() => _ws.close();
}
