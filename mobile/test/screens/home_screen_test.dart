import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orbitale/app.dart';
import 'package:orbitale/connection/connection_controller.dart';
import 'package:orbitale/storage/known_pcs_store.dart';

/// Contrôleur figé dans un état donné, qui note les reconnexions demandées.
class FixedController extends ConnectionController {
  FixedController(this.initial);

  final ConnState initial;
  final List<String> reconnected = [];

  @override
  ConnState build() => initial;

  @override
  Future<void> reconnect(KnownPc pc) async => reconnected.add(pc.pcId);
}

KnownPc pc(String id, String name) => KnownPc(
  pcId: id,
  name: name,
  hosts: const ['192.168.1.20'],
  port: 47800,
  fingerprint: 'ab' * 32,
  deviceKey: 'k',
  lastConnected: DateTime.utc(2026, 12, 16),
);

Future<FixedController> pumpHome(
  WidgetTester tester, {
  List<KnownPc> pcs = const [],
  ConnState state = const Idle(),
  Locale locale = const Locale('fr'),
}) async {
  final kv = MemoryKv();
  final store = KnownPcsStore(kv);
  for (final p in pcs) {
    await store.upsert(p);
  }
  final controller = FixedController(state);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        secureKvProvider.overrideWithValue(kv),
        connectionProvider.overrideWith(() => controller),
      ],
      child: OrbitaleApp(locale: locale),
    ),
  );
  // Pendant une connexion, la barre de progression ne s'arrête jamais.
  if (state is Connecting) {
    await tester.pump(const Duration(milliseconds: 100));
  } else {
    await tester.pumpAndSettle();
  }
  return controller;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('shows_known_pcs', (tester) async {
    await pumpHome(tester, pcs: [pc('a', 'Bureau'), pc('b', 'Salon')]);
    expect(find.text('Bureau'), findsOneWidget);
    expect(find.text('Salon'), findsOneWidget);
    expect(find.text('Scanner le QR code'), findsOneWidget);
  });

  testWidgets('tapping a known pc reconnects to it', (tester) async {
    final controller = await pumpHome(tester, pcs: [pc('a', 'Bureau')]);
    await tester.tap(find.text('Bureau'));
    await tester.pump();
    expect(controller.reconnected, ['a']);
  });

  testWidgets('known pc shows when it was last used', (tester) async {
    await pumpHome(tester, pcs: [pc('a', 'Bureau')]);
    expect(find.text('Dernière connexion le 16 déc. 2026'), findsOneWidget);
  });

  testWidgets('known pcs cannot be tapped while connecting', (tester) async {
    final controller = await pumpHome(
      tester,
      pcs: [pc('a', 'Bureau')],
      state: const Connecting(),
    );
    await tester.tap(find.text('Bureau'), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 100));
    expect(controller.reconnected, isEmpty);
  });

  testWidgets('swiping a known pc removes it', (tester) async {
    await pumpHome(tester, pcs: [pc('a', 'Bureau')]);
    await tester.drag(find.text('Bureau'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('Bureau'), findsNothing);
  });

  testWidgets('empty_state_shows_scan_hint', (tester) async {
    await pumpHome(tester);
    expect(find.text("Aucun PC pour l'instant"), findsOneWidget);
    expect(find.textContaining('scannez le QR code'), findsOneWidget);
  });

  testWidgets('failed_state_shows_translated_error (fr)', (tester) async {
    await pumpHome(tester, state: const Failed('bad_token'));
    expect(
      find.text('Code expiré, affichez un nouveau QR sur le PC'),
      findsOneWidget,
    );
  });

  testWidgets('failed_state_shows_translated_error (en)', (tester) async {
    await pumpHome(
      tester,
      state: const Failed('unreachable'),
      locale: const Locale('en'),
    );
    expect(find.text('PC not found: same Wi-Fi?'), findsOneWidget);
  });

  testWidgets('unknown error code falls back to a generic message', (
    tester,
  ) async {
    await pumpHome(tester, state: const Failed('weird'));
    expect(find.textContaining('weird'), findsOneWidget);
  });
}
