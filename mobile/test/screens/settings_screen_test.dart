import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orbitale/l10n/gen/app_localizations.dart';
import 'package:orbitale/screens/settings_screen.dart';
import 'package:orbitale/settings/settings.dart';
import 'package:orbitale/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _pump(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final c = ProviderContainer();
  addTearDown(c.dispose);
  await c.read(settingsProvider.future);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        locale: const Locale('fr'),
        theme: orbitaleTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const SettingsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return c;
}

void main() {
  testWidgets('every theme is offered, the current one selected', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('Apparence'), findsOneWidget);
    for (final name in [
      'Orbite',
      'Nuit',
      'Clair',
      'Nébuleuse',
      'Aurore',
      'Solaire',
    ]) {
      expect(find.bySemanticsLabel(RegExp('^$name')), findsOneWidget);
    }
    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp('^Orbite'))),
      isSemantics(
        label: 'Orbite',
        isButton: true,
        hasTapAction: true,
        isSelected: true,
      ),
    );
  });

  testWidgets('tapping a theme saves it', (tester) async {
    final c = await _pump(tester);
    await tester.tap(find.bySemanticsLabel(RegExp('^Solaire')));
    await tester.pumpAndSettle();
    expect(c.read(settingsProvider).value!.themeId, ThemeId.solar);
  });

  testWidgets('an accent can be picked, then reset to the theme color', (
    tester,
  ) async {
    final c = await _pump(tester);
    await tester.tap(find.bySemanticsLabel('Rose'));
    await tester.pumpAndSettle();
    expect(c.read(settingsProvider).value!.accent, accentSwatches[3]);

    await tester.tap(find.bySemanticsLabel('Couleur du thème'));
    await tester.pumpAndSettle();
    expect(c.read(settingsProvider).value!.accent, isNull);
  });
}
