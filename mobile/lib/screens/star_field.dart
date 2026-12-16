import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Une étoile du fond : position, rayon et opacité.
typedef Star = ({Offset position, double radius, double alpha});

/// Surface couverte par une étoile, en px² : un ciel calme, pas un bruit.
const _areaPerStar = 2500.0;

/// Étoiles d'un ciel de [size]. Toujours le même tirage pour une taille
/// donnée : le fond ne scintille pas d'un écran à l'autre.
List<Star> starsFor(Size size) {
  if (size.isEmpty) return const [];
  final count = (size.width * size.height / _areaPerStar).round();
  final rnd = math.Random(7);
  return [
    for (var i = 0; i < count; i++)
      (
        position: Offset(
          rnd.nextDouble() * size.width,
          rnd.nextDouble() * size.height,
        ),
        // Surtout des petites, quelques plus grosses.
        radius: 0.4 + math.pow(rnd.nextDouble(), 3) * 1.0,
        alpha: 0.1 + rnd.nextDouble() * 0.5,
      ),
  ];
}

/// Fond étoilé discret posé derrière [child].
class StarField extends StatelessWidget {
  const StarField({super.key, this.child, this.intensity = 1});

  final Widget? child;

  /// 1 pour l'accueil, moins sur une surface où l'on travaille.
  final double intensity;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              key: const Key('star-field'),
              painter: _StarPainter(
                star: p.text,
                glint: p.accent,
                intensity: p.brightness == Brightness.light
                    ? intensity * 0.5
                    : intensity,
              ),
            ),
          ),
        ),
        ?child,
      ],
    );
  }
}

class _StarPainter extends CustomPainter {
  const _StarPainter({
    required this.star,
    required this.glint,
    required this.intensity,
  });

  final Color star;
  final Color glint;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    final stars = starsFor(size);
    for (var i = 0; i < stars.length; i++) {
      final s = stars[i];
      // Une étoile sur dix-sept prend la couleur d'accent.
      final color = i % 17 == 0 ? glint : star;
      paint.color = color.withValues(alpha: s.alpha * intensity);
      canvas.drawCircle(s.position, s.radius, paint);
    }
  }

  @override
  bool shouldRepaint(_StarPainter old) =>
      old.star != star || old.glint != glint || old.intensity != intensity;
}
