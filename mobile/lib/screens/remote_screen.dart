import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../connection/connection_controller.dart';
import '../l10n/gen/app_localizations.dart';

/// Télécommande (le pavé tactile arrive avec feature/touchpad).
class RemoteScreen extends ConsumerWidget {
  const RemoteScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final conn = ref.watch(connectionProvider);

    // Connexion perdue : retour à l'accueil, qui affiche l'erreur.
    ref.listen(connectionProvider, (_, next) {
      if (next is! Connected && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: Text(conn is Connected ? l10n.connectedTo(conn.pcName) : ''),
        actions: [
          IconButton(
            tooltip: l10n.disconnect,
            icon: const Icon(Icons.link_off),
            onPressed: () => ref.read(connectionProvider.notifier).disconnect(),
          ),
        ],
      ),
      body: const SizedBox.expand(),
    );
  }
}
