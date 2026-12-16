import 'dart:async';
import 'dart:convert';

import 'package:orbitale/connection/pinned_socket.dart';

/// Socket scriptable : `reply` reçoit chaque message envoyé et peut répondre.
class FakeSocket implements RemoteSocket {
  FakeSocket({this.reply});

  final Map<String, Object?>? Function(Map<String, Object?> sent)? reply;
  final _incoming = StreamController<String>();
  final List<Map<String, Object?>> sent = [];
  bool closed = false;

  @override
  Stream<String> get incoming => _incoming.stream;

  @override
  void send(String text) {
    final msg = jsonDecode(text) as Map<String, Object?>;
    sent.add(msg);
    final answer = reply?.call(msg);
    if (answer != null) push(answer);
  }

  void push(Map<String, Object?> msg) {
    if (!closed) _incoming.add(jsonEncode(msg));
  }

  /// Le PC coupe la connexion.
  Future<void> dropFromServer() async {
    closed = true;
    await _incoming.close();
  }

  @override
  Future<void> close() async {
    if (closed) return;
    closed = true;
    await _incoming.close();
  }
}

/// Connecteur qui rend, pour chaque hôte, le prochain socket prévu.
class FakeConnector {
  final Map<String, List<FakeSocket Function()>> plans = {};
  final List<String> attempts = [];

  void willConnect(String host, FakeSocket Function() make) =>
      plans.putIfAbsent(host, () => []).add(make);

  Future<RemoteSocket> call(
    String host,
    int port,
    String fingerprint,
    Duration timeout,
  ) async {
    attempts.add(host);
    final queue = plans[host];
    if (queue == null || queue.isEmpty) {
      throw const SocketUnreachable('injoignable');
    }
    return queue.removeAt(0)();
  }
}

Map<String, Object?>? pairedReply(Map<String, Object?> sent) =>
    sent['t'] == 'pair'
    ? {
        't': 'paired',
        'deviceKey': 'key-from-pc',
        'pc': {'id': 'pc-1', 'name': 'Bureau'},
      }
    : null;

Map<String, Object?>? welcomeReply(Map<String, Object?> sent) =>
    sent['t'] == 'hello' ? {'t': 'welcome'} : null;
