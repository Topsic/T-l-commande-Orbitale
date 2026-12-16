/// État de la connexion au PC : appairage, reconnexion, maintien en vie.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../gamepad/pad_status.dart';
import '../gamepad/rumble.dart';
import '../protocol/messages.dart';
import '../protocol/pairing_uri.dart';
import '../storage/device_identity.dart';
import '../storage/known_pcs_store.dart';
import 'pinned_socket.dart';

export 'pinned_socket.dart' show RemoteSocket, SocketConnector;

sealed class ConnState {
  const ConnState();
}

final class Idle extends ConnState {
  const Idle();

  @override
  bool operator ==(Object other) => other is Idle;

  @override
  int get hashCode => 0;
}

final class Connecting extends ConnState {
  const Connecting();

  @override
  bool operator ==(Object other) => other is Connecting;

  @override
  int get hashCode => 1;
}

final class Connected extends ConnState {
  const Connected(this.pcName);

  final String pcName;

  @override
  bool operator ==(Object other) =>
      other is Connected && other.pcName == pcName;

  @override
  int get hashCode => pcName.hashCode;

  @override
  String toString() => 'Connected($pcName)';
}

/// `code` : un code d'erreur du protocole, ou `unreachable`.
final class Failed extends ConnState {
  const Failed(this.code);

  final String code;

  @override
  bool operator ==(Object other) => other is Failed && other.code == code;

  @override
  int get hashCode => code.hashCode;

  @override
  String toString() => 'Failed($code)';
}

final socketConnectorProvider = Provider<SocketConnector>(
  (ref) => connectPinned,
);

final secureKvProvider = Provider<SecureKv>((ref) => FlutterSecureKv());

final knownPcsStoreProvider = Provider<KnownPcsStore>(
  (ref) => KnownPcsStore(ref.watch(secureKvProvider)),
);

/// Nom présenté au PC lors de l'appairage.
final deviceNameProvider = Provider<String>(
  (ref) => Platform.isIOS ? 'iPhone' : 'Téléphone Android',
);

final connectionProvider = NotifierProvider<ConnectionController, ConnState>(
  ConnectionController.new,
);

class ConnectionController extends Notifier<ConnState> {
  static const hostTimeout = Duration(seconds: 2);
  static const replyTimeout = Duration(seconds: 5);
  static const pingInterval = Duration(seconds: 5);

  /// Intervalles sans aucun message avant d'abandonner (3 × 5 s = 15 s).
  static const maxSilentPings = 3;

  RemoteSocket? _socket;
  StreamSubscription<String>? _sub;
  Timer? _keepalive;
  int _silentPings = 0;
  Completer<ServerMessage>? _awaiting;

  /// Change à chaque nouvelle tentative : les résultats périmés sont ignorés.
  int _generation = 0;

  /// Dernier PC joint, pour la reconnexion au retour au premier plan.
  KnownPc? _current;

  @override
  ConnState build() {
    ref.onDispose(_teardown);
    return const Idle();
  }

  Future<void> pair(PairingUri uri) async {
    final gen = _begin();
    final kv = ref.read(secureKvProvider);
    final deviceId = await DeviceIdentity.deviceId(kv);
    if (gen != _generation) return;
    final reply = await _open(
      gen,
      uri.hosts,
      uri.port,
      uri.fingerprint,
      PairMsg(
        token: uri.token,
        deviceId: deviceId,
        deviceName: ref.read(deviceNameProvider),
      ),
    );
    if (reply is! PairedMsg) return;
    final pc = KnownPc(
      pcId: reply.pcId,
      name: reply.pcName,
      hosts: uri.hosts,
      port: uri.port,
      fingerprint: uri.fingerprint,
      deviceKey: reply.deviceKey,
      lastConnected: DateTime.now().toUtc(),
    );
    await ref.read(knownPcsStoreProvider).upsert(pc);
    if (gen != _generation) return;
    _connected(pc);
  }

  Future<void> reconnect(KnownPc pc) async {
    final gen = _begin();
    final kv = ref.read(secureKvProvider);
    final deviceId = await DeviceIdentity.deviceId(kv);
    if (gen != _generation) return;
    final reply = await _open(
      gen,
      pc.hosts,
      pc.port,
      pc.fingerprint,
      HelloMsg(deviceId: deviceId, deviceKey: pc.deviceKey),
    );
    if (reply is! WelcomeMsg) return;
    final updated = pc.copyWith(lastConnected: DateTime.now().toUtc());
    await ref.read(knownPcsStoreProvider).upsert(updated);
    if (gen != _generation) return;
    _connected(updated);
  }

  /// Envoie un message ; ignoré s'il n'y a pas de PC connecté.
  void send(ClientMessage m) {
    if (state is Connected) _socket?.send(jsonEncode(m.toJson()));
  }

  Future<void> disconnect() async {
    _generation++;
    _current = null;
    state = const Idle();
    await _teardown();
  }

  void onAppPaused() {
    _generation++;
    unawaited(_teardown());
    state = const Idle();
  }

  Future<void> onAppResumed() async {
    final pc = _current;
    if (pc != null && state is! Connected && state is! Connecting) {
      await reconnect(pc);
    }
  }

  int _begin() {
    _generation++;
    unawaited(_teardown());
    state = const Connecting();
    return _generation;
  }

  /// Essaie chaque adresse dans l'ordre, envoie `hello` ou `pair` et rend la
  /// réponse. En cas d'échec, l'état passe à [Failed] et le résultat est null.
  Future<ServerMessage?> _open(
    int gen,
    List<String> hosts,
    int port,
    String fingerprint,
    ClientMessage first,
  ) async {
    final connect = ref.read(socketConnectorProvider);
    RemoteSocket? socket;
    for (final host in hosts) {
      try {
        socket = await connect(
          host,
          port,
          fingerprint,
          hostTimeout,
        ).timeout(hostTimeout);
        break;
      } on Object {
        if (gen != _generation) return null;
      }
    }
    if (gen != _generation) {
      unawaited(socket?.close());
      return null;
    }
    if (socket == null) {
      state = const Failed('unreachable');
      return null;
    }
    _attach(socket);
    final awaiting = _awaiting = Completer<ServerMessage>();
    socket.send(jsonEncode(first.toJson()));
    ServerMessage? reply;
    try {
      reply = await awaiting.future.timeout(replyTimeout);
    } on Object {
      reply = null;
    }
    if (gen != _generation) return null;
    switch (reply) {
      case PairedMsg() || WelcomeMsg():
        return reply;
      case ErrorMsg(:final code):
        await _fail(code);
      default:
        await _fail('unreachable');
    }
    return null;
  }

  void _attach(RemoteSocket socket) {
    _socket = socket;
    _silentPings = 0;
    _sub = socket.incoming.listen(
      _onText,
      onDone: _onClosed,
      onError: (Object _) => _onClosed(),
      cancelOnError: true,
    );
  }

  void _connected(KnownPc pc) {
    _current = pc;
    _silentPings = 0;
    _keepalive?.cancel();
    _keepalive = Timer.periodic(pingInterval, (_) => _tick());
    state = Connected(pc.name);
  }

  /// Le PC envoie lui-même un ping toutes les 5 s : sans aucun message
  /// pendant trois intervalles, on considère qu'il est injoignable.
  void _tick() {
    _silentPings++;
    if (_silentPings >= maxSilentPings) {
      unawaited(_fail('unreachable'));
      return;
    }
    _socket?.send(jsonEncode(const PingMsg().toJson()));
  }

  void _onText(String text) {
    _silentPings = 0;
    final ServerMessage msg;
    try {
      msg = ServerMessage.fromJson(jsonDecode(text) as Map<String, Object?>);
    } on Object {
      return;
    }
    final awaiting = _awaiting;
    if (awaiting != null && !awaiting.isCompleted) {
      _awaiting = null;
      awaiting.complete(msg);
      return;
    }
    switch (msg) {
      case ServerPing():
        _socket?.send(jsonEncode(const PongMsg().toJson()));
      case ErrorMsg(:final code):
        unawaited(_fail(code));
      case PadStatusMsg(:final state):
        ref.read(padStatusProvider.notifier).report(state);
      case RumbleMsg(:final l, :final r):
        ref.read(rumbleProvider.notifier).report(math.max(l, r));
      case PairedMsg() || WelcomeMsg() || ServerPong():
        break;
    }
  }

  void _onClosed() {
    final awaiting = _awaiting;
    if (awaiting != null && !awaiting.isCompleted) {
      _awaiting = null;
      awaiting.completeError(const SocketUnreachable('fermé'));
      return;
    }
    if (state is Connected) unawaited(_fail('unreachable'));
  }

  Future<void> _fail(String code) async {
    _generation++;
    state = Failed(code);
    await _teardown();
  }

  Future<void> _teardown() async {
    _keepalive?.cancel();
    _keepalive = null;
    final sub = _sub;
    final socket = _socket;
    _sub = null;
    _socket = null;
    _awaiting = null;
    // La fermeture n'est pas attendue : son futur peut ne jamais se terminer
    // une fois l'abonnement annulé, et le PC n'a pas besoin qu'on l'attende.
    socket?.close().ignore();
    await sub?.cancel();
  }
}
