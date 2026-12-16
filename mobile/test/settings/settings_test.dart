import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:orbitale/settings/settings.dart';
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
}
