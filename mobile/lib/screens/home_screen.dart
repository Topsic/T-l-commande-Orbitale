import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../connection/connection_controller.dart';
import '../l10n/gen/app_localizations.dart';
import '../storage/known_pcs_store.dart';
import '../theme.dart';
import 'error_text.dart';
import 'orbit_mark.dart';
import 'star_field.dart';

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
    final VoidCallback? scan = connecting
        ? null
        : () => Navigator.of(context).pushNamed('/scan');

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
      body: StarField(
        child: SafeArea(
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
                // Sans PC, scanner est l'action principale ; ensuite, c'est
                // la reconnexion, et scanner passe au second plan.
                child: pcs.isEmpty
                    ? FilledButton.icon(
                        onPressed: scan,
                        icon: const Icon(Icons.qr_code_scanner),
                        label: Text(l10n.scanButton),
                      )
                    : OutlinedButton.icon(
                        onPressed: scan,
                        icon: const Icon(Icons.qr_code_scanner),
                        label: Text(l10n.scanButton),
                      ),
              ),
            ],
          ),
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
    final steps = [
      l10n.firstStepInstall,
      l10n.firstStepWifi,
      l10n.firstStepScan,
    ];
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const OrbitMark(size: 64),
              const SizedBox(height: 28),
              Text(l10n.emptyTitle, style: text.headlineSmall),
              const SizedBox(height: 28),
              for (var i = 0; i < steps.length; i++)
                _Step(
                  number: i + 1,
                  text: steps[i],
                  last: i == steps.length - 1,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Une étape du premier lancement : son numéro dans un anneau, relié au
/// suivant par une trajectoire.
class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text, required this.last});

  final int number;
  final String text;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: scheme.primary, width: 1.5),
                ),
                child: Text(
                  '$number',
                  style: TextStyle(
                    fontFamily: displayFont,
                    fontWeight: FontWeight.w500,
                    color: scheme.primary,
                  ),
                ),
              ),
              if (!last)
                Expanded(
                  child: Container(
                    width: 1.5,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: scheme.outlineVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 6, bottom: last ? 0 : 24),
              child: Text(text, style: style.bodyLarge?.copyWith(height: 1.4)),
            ),
          ),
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

  /// PC touché en dernier : c'est lui qui affiche la connexion en cours.
  String? _pending;

  void _connect(KnownPc pc) {
    setState(() => _pending = pc.pcId);
    ref.read(connectionProvider.notifier).reconnect(pc);
  }

  Widget _dismissible(KnownPc pc, Widget child) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Dismissible(
      key: ValueKey(pc.pcId),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: BorderRadius.circular(20),
        ),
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
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final connecting = ref.watch(connectionProvider) is Connecting;
    final pcs = widget.pcs.where((p) => !_removed.contains(p.pcId)).toList();
    if (pcs.isEmpty) return const _EmptyState();
    final last = pcs.first;
    final others = pcs.skip(1).toList();
    bool busy(KnownPc pc) => connecting && _pending == pc.pcId;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      children: [
        _dismissible(
          last,
          _LastPcCard(
            key: const Key('last-pc'),
            pc: last,
            enabled: widget.enabled,
            busy: busy(last),
            onConnect: () => _connect(last),
          ),
        ),
        if (others.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 28, 4, 8),
            child: Text(
              l10n.otherPcs,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          for (final pc in others)
            _dismissible(
              pc,
              ListTile(
                enabled: widget.enabled,
                minTileHeight: 68,
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: const _PcPlanet(size: 44),
                title: Text(
                  pc.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                subtitle: busy(pc)
                    ? const _Connecting()
                    : Text(l10n.lastConnected(pc.lastConnected.toLocal())),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _connect(pc),
              ),
            ),
        ],
      ],
    );
  }
}

/// Le dernier PC utilisé, en grand, avec son bouton de reconnexion.
class _LastPcCard extends StatelessWidget {
  const _LastPcCard({
    super.key,
    required this.pc,
    required this.enabled,
    required this.busy,
    required this.onConnect,
  });

  final KnownPc pc;
  final bool enabled;
  final bool busy;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Material(
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onConnect : null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const _PcPlanet(size: 60),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pc.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.headlineSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.lastConnected(pc.lastConnected.toLocal()),
                          style: text.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: enabled ? onConnect : null,
                icon: busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.link),
                label: Text(busy ? l10n.connecting : l10n.reconnect),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Connexion en cours, sous le nom d'un PC.
class _Connecting extends StatelessWidget {
  const _Connecting();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        const SizedBox.square(
          dimension: 12,
          child: CircularProgressIndicator(strokeWidth: 1.5),
        ),
        const SizedBox(width: 8),
        Text(
          AppLocalizations.of(context).connecting,
          style: TextStyle(color: scheme.primary),
        ),
      ],
    );
  }
}

/// Un PC dessiné en planète : l'écran au centre, l'orbite autour.
class _PcPlanet extends StatelessWidget {
  const _PcPlanet({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _PlanetPainter(p),
        child: Icon(
          Icons.desktop_windows_outlined,
          size: size * 0.36,
          color: onColor(p.planet),
        ),
      ),
    );
  }
}

class _PlanetPainter extends CustomPainter {
  const _PlanetPainter(this.p);

  final OrbitalePalette p;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas
      ..drawCircle(c, r * 0.62, Paint()..color = p.planet)
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(-24 * math.pi / 180)
      ..drawOval(
        Rect.fromCenter(center: Offset.zero, width: r * 2, height: r * 0.8),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = p.accent.withValues(alpha: 0.55),
      )
      ..restore()
      ..drawCircle(
        c + Offset(r * 0.86, -r * 0.42),
        r * 0.1,
        Paint()..color = p.sun,
      );
  }

  @override
  bool shouldRepaint(_PlanetPainter old) => old.p != p;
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
