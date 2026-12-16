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

  testWidgets('one-hand mode and the hand can be switched', (tester) async {
    final c = await _pump(tester);
    await tester.scrollUntilVisible(
      find.text('Mode une main'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Mode une main'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Main gauche'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Main gauche'));
    await tester.pumpAndSettle();
    final s = c.read(settingsProvider).value!;
    expect(s.oneHand, isTrue);
    expect(s.leftHanded, isTrue);
  });

  testWidgets('the shortcuts row opens the picker', (tester) async {
    await _pump(tester);
    await tester.scrollUntilVisible(
      find.text('Raccourcis'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('6 affichés'), findsOneWidget);
    await tester.tap(find.text('Raccourcis'));
    await tester.pumpAndSettle();
    expect(find.text('Changer de fenêtre'), findsOneWidget);
  });

  testWidgets('the gamepad dead zone and rumble can be changed', (
    tester,
  ) async {
    final c = await _pump(tester);
    await tester.scrollUntilVisible(
      find.text('Vibrations de la manette'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining(RegExp(r'^10\s%$')), findsOneWidget);
    final slider = find.byKey(const Key('pad-deadzone'));
    await tester.tapAt(tester.getTopRight(slider) + const Offset(-30, 24));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vibrations de la manette'));
    await tester.pumpAndSettle();
    final s = c.read(settingsProvider).value!;
    expect(s.padDeadzone, 0.3);
    expect(s.padRumble, isFalse);
    expect(find.textContaining(RegExp(r'^30\s%$')), findsOneWidget);
  });

  testWidgets('the touchpad gestures can be shown again', (tester) async {
    final c = await _pump(tester);
    await c
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(gesturesSeen: true));
    await tester.pumpAndSettle();
    final replay = find.text('Revoir les gestes du pavé');
    await tester.scrollUntilVisible(
      replay,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(replay);
    await tester.pumpAndSettle();
    expect(c.read(settingsProvider).value!.gesturesSeen, isFalse);
  });
}
