import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Logo de l'app : une planète, son orbite inclinée et une lune.
/// Le même dessin que l'en-tête de l'appli PC.
class OrbitMark extends StatelessWidget {
  const OrbitMark({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: const CustomPaint(painter: _OrbitPainter()),
  );
}

class _OrbitPainter extends CustomPainter {
  const _OrbitPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 32;
    final center = Offset(16 * s, 16 * s);

    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..rotate(-24 * math.pi / 180)
      ..drawOval(
        Rect.fromCenter(center: Offset.zero, width: 28 * s, height: 13 * s),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4 * s
          ..color = OrbitaleColors.muted.withValues(alpha: 0.7),
      )
      ..restore()
      ..drawCircle(center, 6 * s, Paint()..color = OrbitaleColors.accentDeep)
      ..drawCircle(
        Offset(27.6 * s, 10.4 * s),
        2.2 * s,
        Paint()..color = OrbitaleColors.sun,
      );
  }

  @override
  bool shouldRepaint(_OrbitPainter oldDelegate) => false;
}
