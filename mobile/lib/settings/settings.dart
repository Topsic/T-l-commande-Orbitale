/// Réglages de l'utilisateur, persistés sur le téléphone.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:shared_preferences/shared_preferences.dart';

class Settings {
  const Settings({
    this.sensitivity = 1.0,
    this.naturalScroll = false,
    this.haptics = true,
    this.locale,
  });

  static const minSensitivity = 0.5;
  static const maxSensitivity = 3.0;

  final double sensitivity;
  final bool naturalScroll;
  final bool haptics;

  /// Langue choisie ; null = langue du téléphone.
  final Locale? locale;

  Settings copyWith({
    double? sensitivity,
    bool? naturalScroll,
    bool? haptics,
    Locale? locale,
    bool clearLocale = false,
  }) => Settings(
    sensitivity: sensitivity ?? this.sensitivity,
    naturalScroll: naturalScroll ?? this.naturalScroll,
    haptics: haptics ?? this.haptics,
    locale: clearLocale ? null : locale ?? this.locale,
  );
}

const _kSensitivity = 'settings.sensitivity';
const _kNaturalScroll = 'settings.naturalScroll';
const _kHaptics = 'settings.haptics';
const _kLocale = 'settings.locale';

final settingsProvider = AsyncNotifierProvider<SettingsNotifier, Settings>(
  SettingsNotifier.new,
);

class SettingsNotifier extends AsyncNotifier<Settings> {
  @override
  Future<Settings> build() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_kLocale);
    return Settings(
      sensitivity: (prefs.getDouble(_kSensitivity) ?? 1.0).clamp(
        Settings.minSensitivity,
        Settings.maxSensitivity,
      ),
      naturalScroll: prefs.getBool(_kNaturalScroll) ?? false,
      haptics: prefs.getBool(_kHaptics) ?? true,
      locale: code == null ? null : Locale(code),
    );
  }

  Future<void> change(Settings Function(Settings) edit) async {
    final current = state.value ?? await future;
    final next = edit(current);
    state = AsyncData(next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_kSensitivity, next.sensitivity);
    await prefs.setBool(_kNaturalScroll, next.naturalScroll);
    await prefs.setBool(_kHaptics, next.haptics);
    final locale = next.locale;
    if (locale == null) {
      await prefs.remove(_kLocale);
    } else {
      await prefs.setString(_kLocale, locale.languageCode);
    }
  }
}
