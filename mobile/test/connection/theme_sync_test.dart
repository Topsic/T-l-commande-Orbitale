import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Color;
import 'package:orbitale/connection/connection_controller.dart';
import 'package:orbitale/connection/theme_sync.dart';
import 'package:orbitale/protocol/pairing_uri.dart';
import 'package:orbitale/settings/settings.dart';
import 'package:orbitale/storage/known_pcs_store.dart';
import 'package:orbitale/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

final _uri = PairingUri(
  hosts: const ['192.168.1.20'],
  port: 47800,
  token: 'q3Z8xK2mN5pR7tV9wY1aBc',
  fingerprint: 'ab' * 32,
  pcName: 'Bureau',
);

/// Un conteneur où le thème est synchronisé, et le socket du PC.
Future<({ProviderContainer c, FakeSocket socket})> _connected() async {
  final connector = FakeConnector();
  final kv = MemoryKv();
  late FakeSocket socket;
  connector.willConnect(
    '192.168.1.20',
    () => socket = FakeSocket(reply: pairedReply),
  );
  final c = ProviderContainer(
    overrides: [
      socketConnectorProvider.overrideWithValue(connector.call),
      secureKvProvider.overrideWithValue(kv),
      knownPcsStoreProvider.overrideWithValue(KnownPcsStore(kv)),
      deviceNameProvider.overrideWithValue('Pixel 9'),
    ],
  );
  addTearDown(c.dispose);
  c.listen(themeSyncProvider, (_, _) {});
  await c.read(settingsProvider.future);
  await c.read(connectionProvider.notifier).pair(_uri);
  return (c: c, socket: socket);
}

List<Map<String, Object?>> _themes(FakeSocket s) =>
    s.sent.where((m) => m['t'] == 'theme').toList();

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the theme is sent once connected', () async {
    final t = await _connected();
    expect(_themes(t.socket), [
      {'t': 'theme', 'id': 'orbit'},
    ]);
  });

  test('a theme change is sent while connected', () async {
    final t = await _connected();
    await t.c
        .read(settingsProvider.notifier)
        .change(
          (s) => s.copyWith(
            themeId: ThemeId.nebula,
            accent: const Color(0xFFFF7AC6),
          ),
        );
    expect(_themes(t.socket).last, {
      't': 'theme',
      'id': 'nebula',
      'accent': '#ff7ac6',
    });
  });

  test('other settings do not resend the theme', () async {
    final t = await _connected();
    await t.c
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(sensitivity: 2));
    expect(_themes(t.socket), hasLength(1));
  });

  test('the accent sent is the one shown, adjusted for the theme', () async {
    final t = await _connected();
    const pale = Color(0xFF7CF0FF);
    await t.c
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(themeId: ThemeId.light, accent: pale));
    expect(
      _themes(t.socket).last['accent'],
      hexOf(effectiveAccent(ThemeId.light, pale)),
    );
  });
}
