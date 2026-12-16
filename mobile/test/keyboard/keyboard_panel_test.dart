import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orbitale/keyboard/keyboard_panel.dart';
import 'package:orbitale/l10n/gen/app_localizations.dart';

Future<List<Map<String, Object?>>> pumpPanel(WidgetTester tester) async {
  final sent = <Map<String, Object?>>[];
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('fr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: KeyboardPanel(send: (m) => sent.add(m.toJson()))),
    ),
  );
  await tester.pumpAndSettle();
  return sent;
}

Map<String, Object?> key(String k, [List<String> mods = const []]) => {
  't': 'k',
  'key': k,
  'mods': mods,
  'a': 'press',
};

/// Simule le clavier du téléphone : remplace le contenu du champ caché.
Future<void> imeSet(WidgetTester tester, String text) async {
  tester.testTextInput.updateEditingValue(
    TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('typing_sends_txt', (tester) async {
    final sent = await pumpPanel(tester);
    await imeSet(tester, ' Été');
    expect(sent, [
      {'t': 'txt', 'v': 'Été'},
    ]);
  });

  testWidgets('field is reset to the sentinel after each send', (tester) async {
    final sent = await pumpPanel(tester);
    await imeSet(tester, ' a');
    await imeSet(tester, ' b');
    expect(sent, [
      {'t': 'txt', 'v': 'a'},
      {'t': 'txt', 'v': 'b'},
    ]);
  });

  testWidgets('ctrl_toggle_then_type_c_sends_ctrl_c', (tester) async {
    final sent = await pumpPanel(tester);
    await tester.tap(find.text('Ctrl'));
    await tester.pump();
    await imeSet(tester, ' c');
    expect(sent, [
      key('c', ['ctrl']),
    ]);
  });

  testWidgets('backspace_on_empty_field_still_sends_backspace', (tester) async {
    final sent = await pumpPanel(tester);
    // Le champ ne contient que la sentinelle : l'effacer = un retour arrière.
    await imeSet(tester, '');
    await imeSet(tester, '');
    expect(sent, [key('backspace'), key('backspace')]);
  });

  testWidgets('enter_button_sends_enter', (tester) async {
    final sent = await pumpPanel(tester);
    await tester.tap(find.byTooltip('Entrée'));
    await tester.pump();
    expect(sent, [key('enter')]);
  });

  testWidgets('keyboard enter action sends enter', (tester) async {
    final sent = await pumpPanel(tester);
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    expect(sent, [key('enter')]);
  });

  testWidgets('arrow and escape buttons send named keys', (tester) async {
    final sent = await pumpPanel(tester);
    await tester.tap(find.byTooltip('Échap'));
    await tester.tap(find.byTooltip('Gauche'));
    await tester.pump();
    expect(sent, [key('escape'), key('left')]);
  });
}
