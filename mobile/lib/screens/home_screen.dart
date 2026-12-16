import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../connection/connection_controller.dart';
import '../l10n/gen/app_localizations.dart';
import '../storage/known_pcs_store.dart';
import 'error_text.dart';

/// PC connus, le plus récent d'abord.
final knownPcsProvider = FutureProvider<List<KnownPc>>(
  (ref) => ref.watch(knownPcsStoreProvider).list(),
);

/// Accueil : PC connus, bouton de scan et état de la connexion.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final conn = ref.watch(connectionProvider);
    final pcs = ref.watch(knownPcsProvider).value ?? const <KnownPc>[];

    ref.listen(connectionProvider, (previous, next) {
      if (next is Connected && previous is! Connected) {
        ref.invalidate(knownPcsProvider);
        Navigator.of(context).pushNamed('/remote');
      }
    });

    return Scaffold(
      appBar: AppBar(title: Text(l10n.homeTitle)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (conn case Failed(:final code))
                _Banner(text: connectionErrorText(l10n, code)),
              if (conn is Connecting)
                const LinearProgressIndicator(minHeight: 3),
              const SizedBox(height: 8),
              Expanded(
                child: pcs.isEmpty
                    ? Center(
                        child: Text(
                          l10n.emptyHint,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                      )
                    : _KnownPcList(pcs: pcs),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(64),
                  textStyle: Theme.of(context).textTheme.titleMedium,
                ),
                onPressed: conn is Connecting
                    ? null
                    : () => Navigator.of(context).pushNamed('/scan'),
                icon: const Icon(Icons.qr_code_scanner),
                label: Text(l10n.scanButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KnownPcList extends ConsumerStatefulWidget {
  const _KnownPcList({required this.pcs});

  final List<KnownPc> pcs;

  @override
  ConsumerState<_KnownPcList> createState() => _KnownPcListState();
}

class _KnownPcListState extends ConsumerState<_KnownPcList> {
  /// PC glissés hors de la liste : retirés tout de suite de l'affichage, sans
  /// attendre la relecture du stockage (un Dismissible ne doit pas revenir).
  final Set<String> _removed = {};

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pcs = widget.pcs.where((p) => !_removed.contains(p.pcId)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.knownPcsTitle, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Expanded(
          child: ListView.separated(
            itemCount: pcs.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final pc = pcs[i];
              return Dismissible(
                key: ValueKey(pc.pcId),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 24),
                  color: Theme.of(context).colorScheme.errorContainer,
                  child: const Icon(Icons.delete_outline),
                ),
                onDismissed: (_) async {
                  setState(() => _removed.add(pc.pcId));
                  final messenger = ScaffoldMessenger.of(context);
                  await ref.read(knownPcsStoreProvider).remove(pc.pcId);
                  ref.invalidate(knownPcsProvider);
                  messenger.showSnackBar(
                    SnackBar(content: Text(l10n.pcRemoved(pc.name))),
                  );
                },
                child: Card(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    leading: const Icon(Icons.computer),
                    title: Text(pc.name),
                    subtitle: Text(l10n.tapToConnect),
                    onTap: () =>
                        ref.read(connectionProvider.notifier).reconnect(pc),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.errorContainer,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: scheme.onErrorContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: TextStyle(color: scheme.onErrorContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
