import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orbitale/screens/star_field.dart';

void main() {
  test('the same size always gives the same sky', () {
    const size = Size(360, 640);
    expect(starsFor(size), starsFor(size));
  });

  test('every star sits inside the area', () {
    const size = Size(300, 500);
    for (final s in starsFor(size)) {
      expect(s.position.dx, inInclusiveRange(0, size.width));
      expect(s.position.dy, inInclusiveRange(0, size.height));
      expect(s.radius, inInclusiveRange(0.4, 1.4));
      expect(s.alpha, inInclusiveRange(0.1, 0.6));
    }
  });

  test('a bigger area holds more stars, sparse enough to stay calm', () {
    final small = starsFor(const Size(200, 200)).length;
    final big = starsFor(const Size(400, 800)).length;
    expect(big, greaterThan(small));
    // Environ une étoile pour 2 500 px² : un ciel, pas un bruit.
    expect(big, inInclusiveRange(100, 160));
  });

  test('an empty area has no stars', () {
    expect(starsFor(Size.zero), isEmpty);
  });

  testWidgets('the sky is drawn behind its child', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: StarField(child: Text('dessus')),
      ),
    );
    expect(find.text('dessus'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(StarField),
        matching: find.byKey(const Key('star-field')),
      ),
      findsOneWidget,
    );
  });
}
