import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:orbitale/l10n/gen/app_localizations.dart';
import 'package:orbitale/protocol/messages.dart';
import 'package:orbitale/shortcuts/shortcuts.dart';

const _combo = CustomShortcut(
  id: 'a1',
  name: 'Rouvrir l’onglet',
  keyName: 't',
  mods: [Modifier.ctrl, Modifier.shift],
);
const _text = CustomShortcut(
  id: 'b2',
  name: 'Signature',
  text: 'Bonne journée !',
);

void main() {
  test('a combo round-trips through JSON and sends its key', () {
    expect(CustomShortcut.fromJson(_combo.toJson()), _combo);
    expect(messageOf(_combo).toJson(), {
      't': 'k',
      'key': 't',
      'mods': ['ctrl', 'shift'],
      'a': 'press',
    });
    expect(_combo.prefKey, 'custom:a1');
  });

  test('a text shortcut round-trips and types its text', () {
    expect(CustomShortcut.fromJson(_text.toJson()), _text);
    expect(messageOf(_text).toJson(), {'t': 'txt', 'v': 'Bonne journée !'});
  });

  test('built-in shortcuts keep their message and name', () {
    expect(
      messageOf(ShortcutId.copy).toJson(),
      shortcutMessage(ShortcutId.copy).toJson(),
    );
    expect(ShortcutId.copy.prefKey, 'copy');
  });

  test('malformed entries are rejected', () {
    final good = _combo.toJson();
    for (final bad in <Map<String, Object?>>[
      {...good, 'name': ''},
      {...good, 'name': 'x' * 25},
      {...good, 'key': 'f13'},
      {...good, 'key': 'ab'},
      {
        ...good,
        'mods': ['hyper'],
      },
      {...good, 'text': 'aussi un texte'},
      {...good}..remove('key'),
      {..._text.toJson(), 'text': ''},
      {..._text.toJson(), 'text': 'x' * 1025},
      {...good, 'id': ''},
    ]) {
      expect(CustomShortcut.fromJson(bad), isNull, reason: '$bad');
    }
  });

  test('customShortcutsFrom keeps the valid entries only', () {
    expect(customShortcutsFrom(null), isEmpty);
    expect(customShortcutsFrom('pas du json'), isEmpty);
    expect(customShortcutsFrom('{"a":1}'), isEmpty);
    final raw = jsonEncode([
      _combo.toJson(),
      {'bad': 1},
      _text.toJson(),
    ]);
    expect(customShortcutsFrom(raw), [_combo, _text]);
  });

  test('shortcutsFrom resolves custom ids and drops unknown ones', () {
    expect(
      shortcutsFrom(['copy', 'custom:a1', 'custom:zz', 'custom:a1'], [_combo]),
      [ShortcutId.copy, _combo],
    );
  });

  test('every offered key is a protocol key, F1 to F12 included', () {
    expect(customKeyChoices, containsAll(['a', 'z', '0', '9', 'f1', 'f12']));
    expect(customKeyChoices, contains('pageDown'));
    expect(customKeyChoices.toSet(), hasLength(customKeyChoices.length));
  });

  testWidgets('labels read like a keyboard', (tester) async {
    final fr = await AppLocalizations.delegate.load(const Locale('fr'));
    final en = await AppLocalizations.delegate.load(const Locale('en'));
    expect(comboLabel(fr, _combo), 'Ctrl + Maj + T');
    expect(comboLabel(en, _combo), 'Ctrl + Shift + T');
    expect(
      comboLabel(
        fr,
        const CustomShortcut(
          id: 'c',
          name: 'n',
          keyName: 'f5',
          mods: [Modifier.meta],
        ),
      ),
      'Win + F5',
    );
    expect(shortcutLabel(fr, _text), 'Signature');
  });
}
