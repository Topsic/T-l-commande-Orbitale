import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Color, Locale;
import 'package:orbitale/settings/settings.dart';
import 'package:orbitale/protocol/messages.dart' show Modifier;
import 'package:orbitale/shortcuts/shortcuts.dart';
import 'package:orbitale/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('defaults', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final s = await c.read(settingsProvider.future);
    expect(s.sensitivity, 1.0);
    expect(s.naturalScroll, isFalse);
    expect(s.haptics, isTrue);
    expect(s.locale, isNull);
    expect(s.gesturesSeen, isFalse);
  });

  test('having seen the gestures is remembered', () async {
    final first = ProviderContainer();
    await first.read(settingsProvider.future);
    await first
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(gesturesSeen: true));
    first.dispose();
    final second = ProviderContainer();
    addTearDown(second.dispose);
    expect((await second.read(settingsProvider.future)).gesturesSeen, isTrue);
  });

  test('settings_persist_and_reload', () async {
    final first = ProviderContainer();
    await first.read(settingsProvider.future);
    await first
        .read(settingsProvider.notifier)
        .change(
          (s) => s.copyWith(
            sensitivity: 2.5,
            naturalScroll: true,
            haptics: false,
            locale: const Locale('en'),
          ),
        );
    first.dispose();

    final second = ProviderContainer();
    addTearDown(second.dispose);
    final s = await second.read(settingsProvider.future);
    expect(s.sensitivity, 2.5);
    expect(s.naturalScroll, isTrue);
    expect(s.haptics, isFalse);
    expect(s.locale, const Locale('en'));
  });

  test('locale can be reset to the phone language', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await c.read(settingsProvider.future);
    final n = c.read(settingsProvider.notifier);
    await n.change((s) => s.copyWith(locale: const Locale('fr')));
    await n.change((s) => s.copyWith(clearLocale: true));
    expect(c.read(settingsProvider).value!.locale, isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('settings.locale'), isNull);
  });

  test('out of range sensitivity read from storage is clamped', () async {
    SharedPreferences.setMockInitialValues({'settings.sensitivity': 99.0});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final s = await c.read(settingsProvider.future);
    expect(s.sensitivity, Settings.maxSensitivity);
  });

  test('theme defaults to orbit with its own accent', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final s = await c.read(settingsProvider.future);
    expect(s.themeId, ThemeId.orbit);
    expect(s.accent, isNull);
  });

  test('theme and accent persist, and the accent can be reset', () async {
    final first = ProviderContainer();
    await first.read(settingsProvider.future);
    await first
        .read(settingsProvider.notifier)
        .change(
          (s) => s.copyWith(
            themeId: ThemeId.solar,
            accent: const Color(0xFFFF7AC6),
          ),
        );
    first.dispose();

    final second = ProviderContainer();
    addTearDown(second.dispose);
    var s = await second.read(settingsProvider.future);
    expect(s.themeId, ThemeId.solar);
    expect(s.accent, const Color(0xFFFF7AC6));

    await second
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(clearAccent: true));
    s = second.read(settingsProvider).value!;
    expect(s.accent, isNull);
  });

  test('an unknown stored theme falls back to orbit', () async {
    SharedPreferences.setMockInitialValues({'settings.theme': 'disco'});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect((await c.read(settingsProvider.future)).themeId, ThemeId.orbit);
  });

  test(
    'one-hand mode is off, right-handed, with the default shortcuts',
    () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final s = await c.read(settingsProvider.future);
      expect(s.oneHand, isFalse);
      expect(s.leftHanded, isFalse);
      expect(s.shortcuts, defaultShortcuts);
    },
  );

  test('one-hand settings persist, shortcut order included', () async {
    final first = ProviderContainer();
    await first.read(settingsProvider.future);
    await first
        .read(settingsProvider.notifier)
        .change(
          (s) => s.copyWith(
            oneHand: true,
            leftHanded: true,
            shortcuts: const [ShortcutId.mute, ShortcutId.copy],
          ),
        );
    first.dispose();

    final second = ProviderContainer();
    addTearDown(second.dispose);
    final s = await second.read(settingsProvider.future);
    expect(s.oneHand, isTrue);
    expect(s.leftHanded, isTrue);
    expect(s.shortcuts, [ShortcutId.mute, ShortcutId.copy]);
  });

  test('an empty shortcut list stays empty', () async {
    final first = ProviderContainer();
    await first.read(settingsProvider.future);
    await first
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(shortcuts: const []));
    first.dispose();
    final second = ProviderContainer();
    addTearDown(second.dispose);
    expect((await second.read(settingsProvider.future)).shortcuts, isEmpty);
  });

  test('gamepad settings default to a 10 % dead zone and rumble on', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final s = await c.read(settingsProvider.future);
    expect(s.padDeadzone, 0.1);
    expect(s.padRumble, isTrue);
  });

  test('gamepad settings persist, and a stored dead zone is clamped', () async {
    final first = ProviderContainer();
    await first.read(settingsProvider.future);
    await first
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(padDeadzone: 0.25, padRumble: false));
    first.dispose();
    final second = ProviderContainer();
    addTearDown(second.dispose);
    final s = await second.read(settingsProvider.future);
    expect((s.padDeadzone, s.padRumble), (0.25, false));

    SharedPreferences.setMockInitialValues({'settings.padDeadzone': 0.9});
    final third = ProviderContainer();
    addTearDown(third.dispose);
    expect((await third.read(settingsProvider.future)).padDeadzone, 0.3);
  });

  test('custom shortcuts persist in their place in the order', () async {
    const mine = CustomShortcut(
      id: 'x1',
      name: 'Onglet',
      keyName: 't',
      mods: [Modifier.ctrl],
    );
    final first = ProviderContainer();
    await first.read(settingsProvider.future);
    await first
        .read(settingsProvider.notifier)
        .change(
          (s) => s.copyWith(
            customShortcuts: const [mine],
            shortcuts: const [ShortcutId.copy, mine, ShortcutId.paste],
          ),
        );
    first.dispose();
    final second = ProviderContainer();
    addTearDown(second.dispose);
    final s = await second.read(settingsProvider.future);
    expect(s.customShortcuts, [mine]);
    expect(s.shortcuts, [ShortcutId.copy, mine, ShortcutId.paste]);
  });

  test('version 2 preferences load without custom shortcuts', () async {
    SharedPreferences.setMockInitialValues({
      'settings.shortcuts': ['mute', 'copy'],
    });
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final s = await c.read(settingsProvider.future);
    expect(s.customShortcuts, isEmpty);
    expect(s.shortcuts, [ShortcutId.mute, ShortcutId.copy]);
  });
}
