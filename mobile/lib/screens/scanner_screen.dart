import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../connection/connection_controller.dart';
import '../l10n/gen/app_localizations.dart';
import '../protocol/pairing_uri.dart';
import '../theme.dart';

/// Lit le premier QR code `orbitale://`, lance l'appairage et revient à
/// l'accueil, qui ouvre la télécommande une fois connecté.
class ScannerScreen extends ConsumerStatefulWidget {
  const ScannerScreen({super.key});

  @override
  ConsumerState<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends ConsumerState<ScannerScreen> {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  bool _done = false;
  String? _lastInvalid;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    for (final code in capture.barcodes) {
      final raw = code.rawValue;
      if (raw == null) continue;
      try {
        final uri = PairingUri.parse(raw);
        _done = true;
        Navigator.of(context).pop();
        ref.read(connectionProvider.notifier).pair(uri);
        return;
      } on FormatException {
        if (raw == _lastInvalid) continue;
        _lastInvalid = raw;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).invalidQr)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: Text(l10n.scannerTitle)),
      body: MobileScanner(
        controller: _controller,
        onDetect: _onDetect,
        errorBuilder: (context, error) => ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(l10n.cameraUnavailable, textAlign: TextAlign.center),
            ),
          ),
        ),
        // Dessiné seulement quand la caméra tourne : pas de cadre de visée
        // par-dessus le message d'erreur.
        overlayBuilder: (context, constraints) => Stack(
          fit: StackFit.expand,
          children: [
            IgnorePointer(
              child: CustomPaint(painter: _Viewfinder(context.palette.accent)),
            ),
            Positioned(
              left: 32,
              right: 32,
              bottom: 48,
              child: SafeArea(
                child: Text(
                  l10n.scannerHint,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge
                      ?.copyWith(color: Colors.white, height: 1.4),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Assombrit l'image autour d'un carré de visée et en marque les coins.
class _Viewfinder extends CustomPainter {
  const _Viewfinder(this.accent);

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width * 0.68, 300.0);
    final window = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.44),
      width: side,
      height: side,
    );
    final hole = RRect.fromRectAndRadius(window, const Radius.circular(20));

    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Offset.zero & size),
        Path()..addRRect(hole),
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.55),
    );

    const arm = 28.0;
    final corner = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final r = window;
    for (final (o, dx, dy) in [
      (r.topLeft, 1.0, 1.0),
      (r.topRight, -1.0, 1.0),
      (r.bottomLeft, 1.0, -1.0),
      (r.bottomRight, -1.0, -1.0),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(o.dx, o.dy + dy * arm)
          ..lineTo(o.dx, o.dy + dy * 12)
          ..quadraticBezierTo(o.dx, o.dy, o.dx + dx * 12, o.dy)
          ..lineTo(o.dx + dx * arm, o.dy),
        corner,
      );
    }
  }

  @override
  bool shouldRepaint(_Viewfinder oldDelegate) => oldDelegate.accent != accent;
}
