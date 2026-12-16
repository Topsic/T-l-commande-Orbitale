import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbitale/connection/connection_controller.dart';
import 'package:orbitale/gamepad/pad_status.dart';
import 'package:orbitale/gamepad/rumble.dart';
import 'package:orbitale/protocol/messages.dart';
import 'package:orbitale/protocol/pairing_uri.dart';
import 'package:orbitale/storage/known_pcs_store.dart';

import 'fakes.dart';

final uri = PairingUri(
  hosts: const ['192.168.1.20', '10.0.0.5'],
  port: 47800,
  token: 'q3Z8xK2mN5pR7tV9wY1aBc',
  fingerprint: 'ab' * 32,
  pcName: 'Bureau',
);

KnownPc savedPc() => KnownPc(
  pcId: 'pc-1',
  name: 'Bureau',
  hosts: const ['192.168.1.20'],
  port: 47800,
  fingerprint: 'ab' * 32,
  deviceKey: 'saved-key',
  lastConnected: DateTime.utc(2026, 12, 1),
);

({ProviderContainer container, FakeConnector connector, KnownPcsStore store})
setUpContainer() {
  final connector = FakeConnector();
  final kv = MemoryKv();
  final store = KnownPcsStore(kv);
  final container = ProviderContainer(
    overrides: [
      socketConnectorProvider.overrideWithValue(connector.call),
      secureKvProvider.overrideWithValue(kv),
      knownPcsStoreProvider.overrideWithValue(store),
      deviceNameProvider.overrideWithValue('Pixel 9'),
    ],
  );
  addTearDown(container.dispose);
  return (container: container, connector: connector, store: store);
}

void main() {
  test('tries_hosts_in_order', () async {
    final t = setUpContainer();
    t.connector.willConnect('10.0.0.5', () => FakeSocket(reply: pairedReply));
    await t.container.read(connectionProvider.notifier).pair(uri);
    expect(t.connector.attempts, ['192.168.1.20', '10.0.0.5']);
    expect(t.container.read(connectionProvider), const Connected('Bureau'));
  });

  test('pair_success_stores_known_pc', () async {
    final t = setUpContainer();
    late FakeSocket socket;
    t.connector.willConnect(
      '192.168.1.20',
      () => socket = FakeSocket(reply: pairedReply),
    );
    await t.container.read(connectionProvider.notifier).pair(uri);
    expect(socket.sent.first['t'], 'pair');
    expect(socket.sent.first['token'], uri.token);
    expect((socket.sent.first['device']! as Map)['name'], 'Pixel 9');
    final pcs = await t.store.list();
    expect(pcs.single.pcId, 'pc-1');
    expect(pcs.single.deviceKey, 'key-from-pc');
    expect(pcs.single.hosts, uri.hosts);
    expect(pcs.single.fingerprint, uri.fingerprint);
  });

  test('bad_token_sets_failed_bad_token', () async {
    final t = setUpContainer();
    late FakeSocket socket;
    t.connector.willConnect(
      '192.168.1.20',
      () => socket = FakeSocket(
        reply: (_) => {'t': 'error', 'code': 'bad_token'},
      ),
    );
    await t.container.read(connectionProvider.notifier).pair(uri);
    expect(t.container.read(connectionProvider), const Failed('bad_token'));
    expect(socket.closed, isTrue);
    expect(await t.store.list(), isEmpty);
  });

  test('all hosts unreachable sets failed unreachable', () async {
    final t = setUpContainer();
    await t.container.read(connectionProvider.notifier).pair(uri);
    expect(t.container.read(connectionProvider), const Failed('unreachable'));
  });

  test('reconnect_sends_hello_with_saved_key', () async {
    final t = setUpContainer();
    late FakeSocket socket;
    t.connector.willConnect(
      '192.168.1.20',
      () => socket = FakeSocket(reply: welcomeReply),
    );
    await t.container.read(connectionProvider.notifier).reconnect(savedPc());
    expect(socket.sent.first['t'], 'hello');
    expect(socket.sent.first['deviceKey'], 'saved-key');
    expect(t.container.read(connectionProvider), const Connected('Bureau'));
    final pcs = await t.store.list();
    expect(pcs.single.lastConnected.isAfter(DateTime.utc(2026, 12, 1)), isTrue);
  });

  test('revoked device sets failed revoked', () async {
    final t = setUpContainer();
    t.connector.willConnect(
      '192.168.1.20',
      () => FakeSocket(reply: (_) => {'t': 'error', 'code': 'revoked'}),
    );
    await t.container.read(connectionProvider.notifier).reconnect(savedPc());
    expect(t.container.read(connectionProvider), const Failed('revoked'));
  });

  test('send is forwarded only when connected', () async {
    final t = setUpContainer();
    late FakeSocket socket;
    t.connector.willConnect(
      '192.168.1.20',
      () => socket = FakeSocket(reply: pairedReply),
    );
    final controller = t.container.read(connectionProvider.notifier);
    controller.send(const MoveMsg(1, 1));
    await controller.pair(uri);
    controller.send(const MoveMsg(2, 3));
    expect(socket.sent.last, {'t': 'm', 'dx': 2.0, 'dy': 3.0});
    expect(socket.sent.where((m) => m['t'] == 'm'), hasLength(1));
  });

  test('server ping is answered with pong', () async {
    final t = setUpContainer();
    late FakeSocket socket;
    t.connector.willConnect(
      '192.168.1.20',
      () => socket = FakeSocket(reply: pairedReply),
    );
    await t.container.read(connectionProvider.notifier).pair(uri);
    socket.push({'t': 'ping'});
    await Future<void>.delayed(Duration.zero);
    expect(socket.sent.last, {'t': 'pong'});
  });

  test('a padStatus from the PC is kept for the gamepad screen', () async {
    final t = setUpContainer();
    late FakeSocket socket;
    t.connector.willConnect(
      '192.168.1.20',
      () => socket = FakeSocket(reply: pairedReply),
    );
    await t.container.read(connectionProvider.notifier).pair(uri);
    expect(t.container.read(padStatusProvider), isNull);
    socket.push({'t': 'padStatus', 'state': 'no_driver'});
    await Future<void>.delayed(Duration.zero);
    expect(t.container.read(padStatusProvider), 'no_driver');
    t.container.read(padStatusProvider.notifier).clear();
    expect(t.container.read(padStatusProvider), isNull);
  });

  test(
    'a rumble from the PC reaches the gamepad at its strongest motor',
    () async {
      final t = setUpContainer();
      late FakeSocket socket;
      t.connector.willConnect(
        '192.168.1.20',
        () => socket = FakeSocket(reply: pairedReply),
      );
      await t.container.read(connectionProvider.notifier).pair(uri);
      expect(t.container.read(rumbleProvider), 0);
      socket.push({'t': 'rumble', 'l': 0.25, 'r': 0.75});
      await Future<void>.delayed(Duration.zero);
      expect(t.container.read(rumbleProvider), 0.75);
    },
  );

  test('reconnects_on_resume', () async {
    final t = setUpContainer();
    late FakeSocket first;
    late FakeSocket second;
    t.connector
      ..willConnect(
        '192.168.1.20',
        () => first = FakeSocket(reply: pairedReply),
      )
      ..willConnect(
        '192.168.1.20',
        () => second = FakeSocket(reply: welcomeReply),
      );
    final controller = t.container.read(connectionProvider.notifier);
    await controller.pair(uri);

    controller.onAppPaused();
    expect(first.closed, isTrue);
    expect(t.container.read(connectionProvider), const Idle());

    await controller.onAppResumed();
    expect(second.sent.first['t'], 'hello');
    expect(second.sent.first['deviceKey'], 'key-from-pc');
    expect(t.container.read(connectionProvider), const Connected('Bureau'));
  });

  test('disconnect does not reconnect on resume', () async {
    final t = setUpContainer();
    t.connector.willConnect(
      '192.168.1.20',
      () => FakeSocket(reply: pairedReply),
    );
    final controller = t.container.read(connectionProvider.notifier);
    await controller.pair(uri);
    await controller.disconnect();
    await controller.onAppResumed();
    expect(t.container.read(connectionProvider), const Idle());
    expect(t.connector.attempts, hasLength(1));
  });

  test('server closing the socket sets failed unreachable', () async {
    final t = setUpContainer();
    late FakeSocket socket;
    t.connector.willConnect(
      '192.168.1.20',
      () => socket = FakeSocket(reply: pairedReply),
    );
    await t.container.read(connectionProvider.notifier).pair(uri);
    await socket.dropFromServer();
    await Future<void>.delayed(Duration.zero);
    expect(t.container.read(connectionProvider), const Failed('unreachable'));
  });

  test('keepalive_timeout_sets_unreachable', () {
    fakeAsync((async) {
      final t = setUpContainer();
      late FakeSocket socket;
      t.connector.willConnect(
        '192.168.1.20',
        () => socket = FakeSocket(reply: pairedReply),
      );
      t.container.read(connectionProvider.notifier).pair(uri);
      async.flushMicrotasks();
      expect(t.container.read(connectionProvider), const Connected('Bureau'));

      async.elapse(const Duration(seconds: 10));
      expect(socket.sent.where((m) => m['t'] == 'ping'), hasLength(2));
      expect(t.container.read(connectionProvider), const Connected('Bureau'));

      async.elapse(const Duration(seconds: 6));
      expect(t.container.read(connectionProvider), const Failed('unreachable'));
      expect(socket.closed, isTrue);
    });
  });

  test('traffic keeps the session alive', () {
    fakeAsync((async) {
      final t = setUpContainer();
      late FakeSocket socket;
      t.connector.willConnect(
        '192.168.1.20',
        () => socket = FakeSocket(reply: pairedReply),
      );
      t.container.read(connectionProvider.notifier).pair(uri);
      async.flushMicrotasks();
      for (var i = 0; i < 6; i++) {
        async.elapse(const Duration(seconds: 5));
        socket.push({'t': 'pong'});
        async.flushMicrotasks();
      }
      expect(t.container.read(connectionProvider), const Connected('Bureau'));
    });
  });
}
