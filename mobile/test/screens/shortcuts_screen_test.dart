import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orbitale/l10n/gen/app_localizations.dart';
import 'package:orbitale/screens/shortcuts_screen.dart';
import 'package:orbitale/settings/settings.dart';
import 'package:orbitale/shortcuts/shortcuts.dart';
import 'package:orbitale/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _pump(
  WidgetTester tester, [
  List<String> saved = const ['copy', 'paste'],
]) async {
  SharedPreferences.setMockInitialValues({'settings.shortcuts': saved});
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
        home: const ShortcutsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return c;
}

List<ShortcutId> _saved(ProviderContainer c) =>
    c.read(settingsProvider).value!.shortcuts;

void main() {
  testWidgets('shown shortcuts come first, checked, in their order', (
    tester,
  ) async {
    await _pump(tester);
    final copy = tester.getCenter(find.text('Copier')).dy;
    final paste = tester.getCenter(find.text('Coller')).dy;
    final cut = tester.getCenter(find.text('Couper')).dy;
    expect(copy, lessThan(paste));
    expect(paste, lessThan(cut));
    expect(
      tester.widget<Checkbox>(find.byKey(const Key('check-copy'))).value,
      isTrue,
    );
    expect(
      tester.widget<Checkbox>(find.byKey(const Key('check-cut'))).value,
      isFalse,
    );
  });

  testWidgets('checking a shortcut adds it at the end', (tester) async {
    final c = await _pump(tester);
    await tester.tap(find.text('Couper'));
    await tester.pumpAndSettle();
    expect(_saved(c), [ShortcutId.copy, ShortcutId.paste, ShortcutId.cut]);
  });

  testWidgets('unchecking a shortcut removes it', (tester) async {
    final c = await _pump(tester);
    await tester.tap(find.text('Copier'));
    await tester.pumpAndSettle();
    expect(_saved(c), [ShortcutId.paste]);
  });

  testWidgets('the defaults can be restored', (tester) async {
    final c = await _pump(tester, const []);
    await tester.tap(find.text('Par défaut'));
    await tester.pumpAndSettle();
    expect(_saved(c), defaultShortcuts);
  });

  testWidgets('moving a shortcut down keeps the others in order', (
    tester,
  ) async {
    final c = await _pump(tester, const ['copy', 'paste', 'mute']);
    tester
        .widget<SliverReorderableList>(find.byType(SliverReorderableList))
        .onReorderItem!(0, 2);
    await tester.pumpAndSettle();
    expect(_saved(c), [ShortcutId.paste, ShortcutId.mute, ShortcutId.copy]);
  });
}
