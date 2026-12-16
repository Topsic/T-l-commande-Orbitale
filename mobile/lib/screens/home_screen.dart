import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../connection/connection_controller.dart';
import '../l10n/gen/app_localizations.dart';
import '../storage/known_pcs_store.dart';
import 'error_text.dart';
import 'orbit_mark.dart';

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

    final connecting = conn is Connecting;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Row(
          children: [
            const OrbitMark(size: 26),
            const SizedBox(width: 12),
            Flexible(child: Text(l10n.homeTitle)),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(2),
          child: connecting
              ? const LinearProgressIndicator(minHeight: 2)
              : const SizedBox(height: 2),
        ),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (conn case Failed(:final code))
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: _Banner(text: connectionErrorText(l10n, code)),
              ),
            Expanded(
              child: pcs.isEmpty
                  ? const _EmptyState()
                  : _KnownPcList(pcs: pcs, enabled: !connecting),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: FilledButton.icon(
                onPressed: connecting
                    ? null
                    : () => Navigator.of(context).pushNamed('/scan'),
                icon: const Icon(Icons.qr_code_scanner),
                label: Text(l10n.scanButton),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const OrbitMark(size: 72),
          const SizedBox(height: 28),
          Text(
            l10n.emptyTitle,
            style: text.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Text(
              l10n.emptyHint,
              textAlign: TextAlign.center,
              style: text.bodyLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
          ),
          // Le bouton de scan est en bas : on remonte un peu le bloc.
          const SizedBox(height: 48),
        ],
      ),
    );
  }
}

class _KnownPcList extends ConsumerStatefulWidget {
  const _KnownPcList({required this.pcs, required this.enabled});

  final List<KnownPc> pcs;

  /// Faux pendant une connexion : un second appui ne relance rien.
  final bool enabled;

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
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.only(top: 12),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Text(
            l10n.knownPcsTitle,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        for (final pc in pcs)
          Dismissible(
            key: ValueKey(pc.pcId),
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 24),
              color: scheme.errorContainer,
              child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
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
            child: ListTile(
              enabled: widget.enabled,
              minTileHeight: 72,
              leading: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.desktop_windows_outlined,
                  color: scheme.primary,
                ),
              ),
              title: Text(
                pc.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              subtitle: Text(l10n.lastConnected(pc.lastConnected.toLocal())),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => ref.read(connectionProvider.notifier).reconnect(pc),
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
