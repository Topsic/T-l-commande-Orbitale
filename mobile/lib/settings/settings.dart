/// Réglages de l'utilisateur, persistés sur le téléphone.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Color, Locale;
import 'package:shared_preferences/shared_preferences.dart';

import '../theme.dart';

class Settings {
  const Settings({
    this.sensitivity = 1.0,
    this.naturalScroll = false,
    this.haptics = true,
    this.locale,
    this.themeId = ThemeId.orbit,
    this.accent,
  });

  static const minSensitivity = 0.5;
  static const maxSensitivity = 3.0;

  final double sensitivity;
  final bool naturalScroll;
  final bool haptics;

  /// Langue choisie ; null = langue du téléphone.
  final Locale? locale;

  final ThemeId themeId;

  /// Couleur d'accent choisie ; null = celle du thème.
  final Color? accent;

  Settings copyWith({
    double? sensitivity,
    bool? naturalScroll,
    bool? haptics,
    Locale? locale,
    bool clearLocale = false,
    ThemeId? themeId,
    Color? accent,
    bool clearAccent = false,
  }) => Settings(
    sensitivity: sensitivity ?? this.sensitivity,
    naturalScroll: naturalScroll ?? this.naturalScroll,
    haptics: haptics ?? this.haptics,
    locale: clearLocale ? null : locale ?? this.locale,
    themeId: themeId ?? this.themeId,
    accent: clearAccent ? null : accent ?? this.accent,
  );
}

const _kSensitivity = 'settings.sensitivity';
const _kNaturalScroll = 'settings.naturalScroll';
const _kHaptics = 'settings.haptics';
const _kLocale = 'settings.locale';
const _kTheme = 'settings.theme';
const _kAccent = 'settings.accent';

final settingsProvider = AsyncNotifierProvider<SettingsNotifier, Settings>(
  SettingsNotifier.new,
);

class SettingsNotifier extends AsyncNotifier<Settings> {
  @override
  Future<Settings> build() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_kLocale);
    final accent = prefs.getInt(_kAccent);
    return Settings(
      sensitivity: (prefs.getDouble(_kSensitivity) ?? 1.0).clamp(
        Settings.minSensitivity,
        Settings.maxSensitivity,
      ),
      naturalScroll: prefs.getBool(_kNaturalScroll) ?? false,
      haptics: prefs.getBool(_kHaptics) ?? true,
      locale: code == null ? null : Locale(code),
      themeId: themeIdFrom(prefs.getString(_kTheme)),
      accent: accent == null ? null : Color(accent),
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
    await prefs.setString(_kTheme, next.themeId.name);
    final accent = next.accent;
    if (accent == null) {
      await prefs.remove(_kAccent);
    } else {
      await prefs.setInt(_kAccent, accent.toARGB32());
    }
  }
}
