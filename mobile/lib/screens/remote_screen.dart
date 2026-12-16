import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../connection/connection_controller.dart';
import '../gamepad/gamepad_screen.dart';
import '../keyboard/keyboard_panel.dart';
import '../l10n/gen/app_localizations.dart';
import '../settings/settings.dart';
import '../touchpad/one_hand_bar.dart';
import '../touchpad/touchpad_view.dart';
import 'gesture_guide.dart';
import 'mode_dock.dart';

/// Garde l'écran allumé (true) ou rend la main au système (false).
final keepScreenOnProvider = Provider<void Function(bool)>(
  (ref) =>
      (on) => WakelockPlus.toggle(enable: on).ignore(),
);

/// Télécommande : pavé tactile plein écran.
class RemoteScreen extends ConsumerStatefulWidget {
  const RemoteScreen({super.key});

  @override
  ConsumerState<RemoteScreen> createState() => _RemoteScreenState();
}

class _RemoteScreenState extends ConsumerState<RemoteScreen> {
  late final void Function(bool) _keepScreenOn;
  bool _keyboardOpen = false;

  @override
  void initState() {
    super.initState();
    _keepScreenOn = ref.read(keepScreenOnProvider);
    _keepScreenOn(true);
  }

  @override
  void dispose() {
    _keepScreenOn(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final conn = ref.watch(connectionProvider);
    final settings = ref.watch(settingsProvider).value ?? const Settings();

    // Connexion perdue ou fermée : retour à l'accueil, qui affiche l'erreur.
    ref.listen(connectionProvider, (_, next) {
      if (next is! Connected && Navigator.of(context).canPop()) {
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: conn is Connected
            ? Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Le nom seul tient dans la barre ; la phrase complète
                  // reste pour les lecteurs d'écran.
                  Flexible(
                    child: Semantics(
                      label: l10n.connectedTo(conn.pcName),
                      excludeSemantics: true,
                      child: Text(conn.pcName, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
              )
            : null,
        actions: [
          IconButton(
            tooltip: l10n.settingsTitle,
            icon: const Icon(Icons.tune),
            onPressed: () => Navigator.of(context).pushNamed('/settings'),
          ),
          IconButton(
            tooltip: l10n.disconnect,
            icon: const Icon(Icons.link_off),
            onPressed: () => ref.read(connectionProvider.notifier).disconnect(),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    TouchpadView(
                      send: ref.read(connectionProvider.notifier).send,
                      sensitivity: settings.sensitivity,
                      naturalScroll: settings.naturalScroll,
                      haptics: settings.haptics,
                    ),
                    if (ref.watch(settingsProvider).hasValue &&
                        !settings.gesturesSeen)
                      GestureGuide(
                        key: const Key('gesture-guide'),
                        onDone: () => ref
                            .read(settingsProvider.notifier)
                            .change((s) => s.copyWith(gesturesSeen: true)),
                      ),
                  ],
                ),
              ),
            ),
            if (settings.oneHand && !_keyboardOpen)
              OneHandBar(
                send: ref.read(connectionProvider.notifier).send,
                leftHanded: settings.leftHanded,
                naturalScroll: settings.naturalScroll,
                haptics: settings.haptics,
                shortcuts: settings.shortcuts,
              ),
            if (_keyboardOpen)
              KeyboardPanel(
                key: const Key('keyboard-panel'),
                send: ref.read(connectionProvider.notifier).send,
              ),
            ModeDock(
              key: const Key('mode-dock'),
              mode: _keyboardOpen ? RemoteMode.keyboard : RemoteMode.mouse,
              onMode: (m) =>
                  setState(() => _keyboardOpen = m == RemoteMode.keyboard),
              onGamepad: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const GamepadScreen()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
