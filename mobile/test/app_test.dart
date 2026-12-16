import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orbitale/app.dart';
import 'package:orbitale/connection/connection_controller.dart';
import 'package:orbitale/storage/known_pcs_store.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('home shows the French title for fr locale', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [secureKvProvider.overrideWithValue(MemoryKv())],
        child: const OrbitaleApp(locale: Locale('fr')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Télécommande Orbitale'), findsOneWidget);
  });

  testWidgets('home shows the English title for en locale', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [secureKvProvider.overrideWithValue(MemoryKv())],
        child: const OrbitaleApp(locale: Locale('en')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Orbital Remote'), findsOneWidget);
  });
}
