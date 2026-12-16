import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orbitale/l10n/gen/app_localizations.dart';
import 'package:orbitale/protocol/messages.dart' show Modifier;
import 'package:orbitale/screens/shortcuts_screen.dart';
import 'package:orbitale/settings/settings.dart';
import 'package:orbitale/shortcuts/shortcuts.dart';
import 'package:orbitale/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _pump(
  WidgetTester tester, [
  List<String> saved = const ['copy', 'paste'],
  List<CustomShortcut> customs = const [],
]) async {
  SharedPreferences.setMockInitialValues({
    'settings.shortcuts': saved,
    'settings.customShortcuts': jsonEncode([
      for (final c in customs) c.toJson(),
    ]),
  });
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

List<Shortcut> _saved(ProviderContainer c) =>
    c.read(settingsProvider).value!.shortcuts;

List<CustomShortcut> _customs(ProviderContainer c) =>
    c.read(settingsProvider).value!.customShortcuts;

Future<void> _openNew(WidgetTester tester) async {
  await tester.tap(find.text('Nouveau raccourci'));
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Enregistrer'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Enregistrer'));
  await tester.pumpAndSettle();
}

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

  group('custom shortcuts', () {
    testWidgets('a key combination is created, shown and checked', (
      tester,
    ) async {
      final c = await _pump(tester);
      await _openNew(tester);
      await tester.enterText(
        find.byKey(const Key('custom-name')),
        'Onglet fermé',
      );
      await tester.tap(find.text('Ctrl'));
      await tester.tap(find.text('Maj'));
      await tester.pump();
      await tester.tap(find.byKey(const Key('custom-key')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('T').last);
      await tester.pumpAndSettle();
      expect(find.text('Ctrl + Maj + T'), findsWidgets);
      await _save(tester);

      final mine = _customs(c).single;
      expect((mine.name, mine.keyName, mine.text), ('Onglet fermé', 't', null));
      expect(mine.mods, [Modifier.ctrl, Modifier.shift]);
      expect(_saved(c).last, mine);
      expect(find.text('Onglet fermé'), findsOneWidget);
      expect(
        tester.widget<Checkbox>(find.byKey(Key('check-${mine.prefKey}'))).value,
        isTrue,
      );
    });

    testWidgets('a text shortcut is created', (tester) async {
      final c = await _pump(tester);
      await _openNew(tester);
      await tester.enterText(find.byKey(const Key('custom-name')), 'Salut');
      await tester.tap(find.text('Texte'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('custom-text')),
        'Bonjour à tous',
      );
      await _save(tester);
      final mine = _customs(c).single;
      expect((mine.text, mine.keyName), ('Bonjour à tous', null));
    });

    testWidgets('save stays disabled until the shortcut is complete', (
      tester,
    ) async {
      final c = await _pump(tester);
      await _openNew(tester);
      await tester.enterText(find.byKey(const Key('custom-name')), 'Rien');
      await tester.pump();
      await _save(tester);
      expect(_customs(c), isEmpty);
      expect(find.text('Enregistrer'), findsOneWidget);
    });

    testWidgets('a long press edits, and delete removes it everywhere', (
      tester,
    ) async {
      const mine = CustomShortcut(id: 'x1', name: 'Signature', text: 'Merci');
      final c = await _pump(tester, ['copy', 'custom:x1'], [mine]);
      await tester.longPress(find.text('Signature'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('custom-name')), 'Merci !');
      await _save(tester);
      expect(_customs(c).single.name, 'Merci !');
      expect(_saved(c), [ShortcutId.copy, _customs(c).single]);

      await tester.longPress(find.text('Merci !'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supprimer'));
      await tester.pumpAndSettle();
      expect(_customs(c), isEmpty);
      expect(_saved(c), [ShortcutId.copy]);
      expect(find.text('Merci !'), findsNothing);
    });

    testWidgets('no more than 30 custom shortcuts', (tester) async {
      await _pump(
        tester,
        const ['copy'],
        [
          for (var i = 0; i < maxCustomShortcuts; i++)
            CustomShortcut(id: 'c$i', name: 'N$i', text: 't'),
        ],
      );
      final button = tester.widget<TextButton>(
        find.ancestor(
          of: find.text('Nouveau raccourci'),
          matching: find.byWidgetPredicate((w) => w is TextButton),
        ),
      );
      expect(button.onPressed, isNull);
    });
  });
}
