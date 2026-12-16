import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';

/// Accueil : liste des PC connus et bouton de scan (complété dans
/// feature/mobile-connection).
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.homeTitle)),
      body: Center(
        child: FilledButton.icon(
          onPressed: null,
          icon: const Icon(Icons.qr_code_scanner),
          label: Text(l10n.scanButton),
        ),
      ),
    );
  }
}
