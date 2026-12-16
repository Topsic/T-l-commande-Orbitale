import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orbitale/app.dart';

void main() {
  testWidgets('home shows the French title for fr locale', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: OrbitaleApp(locale: Locale('fr'))),
    );
    await tester.pumpAndSettle();
    expect(find.text('Télécommande Orbitale'), findsOneWidget);
  });

  testWidgets('home shows the English title for en locale', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: OrbitaleApp(locale: Locale('en'))),
    );
    await tester.pumpAndSettle();
    expect(find.text('Orbital Remote'), findsOneWidget);
  });
}
