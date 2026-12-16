import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orbitale/app.dart';
import 'package:orbitale/connection/connection_controller.dart';
import 'package:orbitale/gamepad/gamepad_screen.dart';
import 'package:orbitale/protocol/messages.dart';
import 'package:orbitale/screens/remote_screen.dart';
import 'package:orbitale/storage/known_pcs_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Contrôleur piloté par le test, qui capture les messages envoyés.
class ScriptedController extends ConnectionController {
  ScriptedController(this.initial);

  final ConnState initial;
  final List<Map<String, Object?>> sent = [];

  @override
  ConnState build() => initial;

  void set(ConnState s) => state = s;

  @override
  void send(ClientMessage m) => sent.add(m.toJson());

  @override
  Future<void> disconnect() async => state = const Idle();
}

Future<ScriptedController> pumpApp(
  WidgetTester tester,
  ConnState initial, {
  Map<String, Object> prefs = const {},
}) async {
  // Le guide des gestes a déjà été vu, sauf si le test dit le contraire.
  SharedPreferences.setMockInitialValues({
    'settings.gesturesSeen': true,
    ...prefs,
  });
  final controller = ScriptedController(initial);
  final wakelock = <bool>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        secureKvProvider.overrideWithValue(MemoryKv()),
        connectionProvider.overrideWith(() => controller),
        keepScreenOnProvider.overrideWithValue(wakelock.add),
      ],
      child: const OrbitaleApp(locale: Locale('fr')),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

/// Bouton de la barre des modes, sous le pavé.
Finder dockButton(String label) => find.descendant(
  of: find.byKey(const Key('mode-dock')),
  matching: find.text(label),
);

void main() {
  testWidgets('the modes sit under the touchpad, within thumb reach', (
    tester,
  ) async {
    final c = await pumpApp(tester, const Idle());
    c.set(const Connected('BUREAU-SALON'));
    await tester.pumpAndSettle();
    for (final label in ['Souris', 'Clavier', 'Manette']) {
      expect(dockButton(label), findsOneWidget);
    }
    expect(
      tester.getTopLeft(find.byKey(const Key('mode-dock'))).dy,
      greaterThanOrEqualTo(
        tester.getBottomLeft(find.byKey(const Key('touchpad'))).dy,
      ),
    );
    // Seuls les réglages et la déconnexion restent en haut : le nom tient.
    expect(find.byTooltip('Clavier'), findsNothing);
    expect(find.byTooltip('Manette'), findsNothing);
    final name = tester.renderObject<RenderParagraph>(
      find.text('BUREAU-SALON'),
    );
    expect(name.didExceedMaxLines, isFalse);
  });

  testWidgets('the first time, the touchpad shows its gestures', (
    tester,
  ) async {
    final c = await pumpApp(
      tester,
      const Idle(),
      prefs: {'settings.gesturesSeen': false},
    );
    c.set(const Connected('Bureau'));
    await tester.pumpAndSettle();
    final guide = find.byKey(const Key('gesture-guide'));
    expect(guide, findsOneWidget);
    expect(find.text('Les gestes du pavé'), findsOneWidget);
    expect(find.text('Glisser un doigt : le curseur suit'), findsOneWidget);
    expect(find.text('Toucher : clic gauche'), findsOneWidget);
    expect(
      find.text(
        'Deux doigts : toucher pour le clic droit, glisser pour défiler',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Toucher deux fois et garder le doigt : glisser-déposer'),
      findsOneWidget,
    );
    await tester.tap(find.text('Compris'));
    await tester.pumpAndSettle();
    expect(guide, findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('settings.gesturesSeen'), isTrue);
  });

  testWidgets('once seen, the gestures guide stays away', (tester) async {
    final c = await pumpApp(tester, const Idle());
    c.set(const Connected('Bureau'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('gesture-guide')), findsNothing);
  });

  testWidgets('Souris closes the keyboard', (tester) async {
    final c = await pumpApp(tester, const Idle());
    c.set(const Connected('Bureau'));
    await tester.pumpAndSettle();
    await tester.tap(dockButton('Clavier'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('keyboard-panel')), findsOneWidget);
    await tester.tap(dockButton('Souris'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('keyboard-panel')), findsNothing);
  });

  testWidgets('connecting opens the remote screen', (tester) async {
    final c = await pumpApp(tester, const Idle());
    c.set(const Connected('Bureau'));
    await tester.pumpAndSettle();
    expect(find.byType(RemoteScreen), findsOneWidget);
    expect(find.text('Bureau'), findsOneWidget);
    expect(find.bySemanticsLabel('Connecté à Bureau'), findsOneWidget);
  });

  testWidgets('tap_on_touchpad_sends_left_click', (tester) async {
    final c = await pumpApp(tester, const Idle());
    c.set(const Connected('Bureau'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('touchpad')));
    await tester.pumpAndSettle();
    expect(c.sent, contains(equals({'t': 'b', 'btn': 'left', 'a': 'click'})));
  });

  testWidgets('a finger on the touchpad shows a touch dot', (tester) async {
    final c = await pumpApp(tester, const Idle());
    c.set(const Connected('Bureau'));
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('touchpad'))),
    );
    await tester.pump();
    expect(find.byKey(const Key('touch-dot')), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('touch-dot')), findsNothing);
  });

  testWidgets('dragging on the touchpad sends moves', (tester) async {
    final c = await pumpApp(tester, const Idle());
    c.set(const Connected('Bureau'));
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('touchpad'))),
    );
    for (var i = 0; i < 5; i++) {
      await gesture.moveBy(
        const Offset(10, 0),
        timeStamp: Duration(milliseconds: 16 * (i + 1)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    final dx = c.sent
        .where((m) => m['t'] == 'm')
        .fold<double>(0, (s, m) => s + (m['dx']! as num));
    expect(dx, greaterThanOrEqualTo(50));
  });

  testWidgets('failed_state_pops_to_home', (tester) async {
    final c = await pumpApp(tester, const Idle());
    c.set(const Connected('Bureau'));
    await tester.pumpAndSettle();
    c.set(const Failed('unreachable'));
    await tester.pumpAndSettle();
    expect(find.byType(RemoteScreen), findsNothing);
    expect(find.text('PC introuvable : même Wi-Fi ?'), findsOneWidget);
  });

  testWidgets('disconnect button returns home', (tester) async {
    final c = await pumpApp(tester, const Idle());
    c.set(const Connected('Bureau'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Se déconnecter'));
    await tester.pumpAndSettle();
    expect(find.byType(RemoteScreen), findsNothing);
  });

  testWidgets('settings button opens settings', (tester) async {
    final c = await pumpApp(tester, const Idle());
    c.set(const Connected('Bureau'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Réglages'));
    await tester.pumpAndSettle();
    expect(find.text('Sensibilité'), findsOneWidget);
    expect(find.text('Défilement naturel'), findsOneWidget);
    expect(find.text('×1'), findsOneWidget);
  });

  testWidgets('keyboard button opens the keyboard panel', (tester) async {
    final c = await pumpApp(tester, const Idle());
    c.set(const Connected('Bureau'));
    await tester.pumpAndSettle();
    await tester.tap(dockButton('Clavier'));
    await tester.pumpAndSettle();
    tester.testTextInput.enterText(' x');
    await tester.pump();
    expect(c.sent.last, {'t': 'txt', 'v': 'x'});
  });

  testWidgets('the theme is sent once on connecting', (tester) async {
    final c = await pumpApp(tester, const Idle());
    c.set(const Connected('Bureau'));
    await tester.pumpAndSettle();
    expect(c.sent.where((m) => m['t'] == 'theme'), hasLength(1));
  });

  testWidgets('the one-hand bar is hidden by default', (tester) async {
    final c = await pumpApp(tester, const Idle());
    c.set(const Connected('Bureau'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Clic gauche'), findsNothing);
  });

  testWidgets('one-hand mode shows the bar and its shortcuts', (tester) async {
    final c = await pumpApp(
      tester,
      const Idle(),
      prefs: {'settings.oneHand': true},
    );
    c.set(const Connected('Bureau'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('touchpad')), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Clic droit'));
    await tester.tap(find.bySemanticsLabel('Copier'));
    expect(c.sent.where((m) => m['t'] != 'theme'), [
      {'t': 'b', 'btn': 'right', 'a': 'click'},
      {
        't': 'k',
        'key': 'c',
        'mods': ['ctrl'],
        'a': 'press',
      },
    ]);
  });

  testWidgets('the gamepad button opens the gamepad', (tester) async {
    final c = await pumpApp(tester, const Idle());
    c.set(const Connected('Bureau'));
    await tester.pumpAndSettle();
    await tester.tap(dockButton('Manette'));
    await tester.pumpAndSettle();
    expect(find.byType(GamepadScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.byType(RemoteScreen), findsOneWidget);
    expect(c.sent.last, {'t': 'padEnd'});
  });
}
