import 'package:flutter_test/flutter_test.dart';
import 'package:orbitale/l10n/gen/app_localizations.dart';
import 'package:orbitale/protocol/messages.dart';
import 'package:orbitale/shortcuts/shortcuts.dart';

import '../protocol/fixtures.dart';

Map<String, Object?> _fixture(String name) =>
    fixtureList('client_messages_valid.json')
            .firstWhere((f) => f['name'] == name)['json']!
        as Map<String, Object?>;

void main() {
  test('media and system shortcuts send the shared protocol messages', () {
    expect(
      shortcutMessage(ShortcutId.volumeUp).toJson(),
      _fixture('key_volume_up'),
    );
    expect(
      shortcutMessage(ShortcutId.desktop).toJson(),
      _fixture('key_meta_d'),
    );
    expect(shortcutMessage(ShortcutId.copy).toJson(), _fixture('key_ctrl_c'));
  });

  test('each shortcut is a single key press', () {
    final expected = <ShortcutId, (String, List<Modifier>)>{
      ShortcutId.copy: ('c', [Modifier.ctrl]),
      ShortcutId.paste: ('v', [Modifier.ctrl]),
      ShortcutId.cut: ('x', [Modifier.ctrl]),
      ShortcutId.undo: ('z', [Modifier.ctrl]),
      ShortcutId.redo: ('y', [Modifier.ctrl]),
      ShortcutId.selectAll: ('a', [Modifier.ctrl]),
      ShortcutId.altTab: ('tab', [Modifier.alt]),
      ShortcutId.desktop: ('d', [Modifier.meta]),
      ShortcutId.screenshot: ('printScreen', []),
      ShortcutId.volumeDown: ('volumeDown', []),
      ShortcutId.volumeUp: ('volumeUp', []),
      ShortcutId.mute: ('volumeMute', []),
      ShortcutId.playPause: ('playPause', []),
      ShortcutId.nextTrack: ('nextTrack', []),
      ShortcutId.prevTrack: ('prevTrack', []),
      ShortcutId.escape: ('escape', []),
      ShortcutId.enter: ('enter', []),
      ShortcutId.backspace: ('backspace', []),
    };
    expect(expected.keys.toSet(), ShortcutId.values.toSet());
    for (final MapEntry(key: id, value: (key, mods)) in expected.entries) {
      final m = shortcutMessage(id);
      expect(m.key, key, reason: id.name);
      expect(m.mods, mods, reason: id.name);
      expect(m.a, KeyAction.press, reason: id.name);
    }
  });

  test('six shortcuts are shown by default, all different', () {
    expect(defaultShortcuts, hasLength(6));
    expect(defaultShortcuts.toSet(), hasLength(6));
  });

  test('shortcutsFrom keeps known ids in order and drops the rest', () {
    expect(shortcutsFrom(['paste', 'nope', 'copy', 'paste']), [
      ShortcutId.paste,
      ShortcutId.copy,
    ]);
    expect(shortcutsFrom(null), defaultShortcuts);
  });

  testWidgets('every shortcut has a label in both languages', (tester) async {
    for (final locale in AppLocalizations.supportedLocales) {
      final l10n = await AppLocalizations.delegate.load(locale);
      for (final id in ShortcutId.values) {
        expect(shortcutLabel(l10n, id), isNotEmpty, reason: '$locale $id');
      }
      expect(
        ShortcutId.values.map((id) => shortcutLabel(l10n, id)).toSet(),
        hasLength(ShortcutId.values.length),
        reason: '$locale labels are distinct',
      );
    }
  });
}
