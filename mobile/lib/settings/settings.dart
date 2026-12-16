/// Réglages de l'utilisateur, persistés sur le téléphone.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Color, Locale;
import 'package:shared_preferences/shared_preferences.dart';

import '../shortcuts/shortcuts.dart';
import '../theme.dart';

class Settings {
  const Settings({
    this.sensitivity = 1.0,
    this.naturalScroll = false,
    this.haptics = true,
    this.locale,
    this.themeId = ThemeId.orbit,
    this.accent,
    this.oneHand = false,
    this.leftHanded = false,
    this.shortcuts = defaultShortcuts,
    this.padDeadzone = 0.1,
    this.padRumble = true,
    this.customShortcuts = const [],
    this.gesturesSeen = false,
  });

  static const maxPadDeadzone = 0.3;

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

  /// Barre de clics et raccourcis sous le pouce.
  final bool oneHand;

  /// Barre en miroir, pour le pouce gauche.
  final bool leftHanded;

  /// Raccourcis affichés en mode une main, dans l'ordre.
  final List<Shortcut> shortcuts;

  /// Raccourcis créés par l'utilisateur, affichés ou non.
  final List<CustomShortcut> customShortcuts;

  /// Zone morte des sticks de la manette, de 0 à [maxPadDeadzone].
  final double padDeadzone;

  /// Le téléphone vibre quand un jeu fait vibrer la manette.
  final bool padRumble;

  /// Le guide des gestes du pavé a été lu (« Compris »).
  final bool gesturesSeen;

  Settings copyWith({
    double? sensitivity,
    bool? naturalScroll,
    bool? haptics,
    Locale? locale,
    bool clearLocale = false,
    ThemeId? themeId,
    Color? accent,
    bool clearAccent = false,
    bool? oneHand,
    bool? leftHanded,
    List<Shortcut>? shortcuts,
    List<CustomShortcut>? customShortcuts,
    double? padDeadzone,
    bool? padRumble,
    bool? gesturesSeen,
  }) => Settings(
    sensitivity: sensitivity ?? this.sensitivity,
    naturalScroll: naturalScroll ?? this.naturalScroll,
    haptics: haptics ?? this.haptics,
    locale: clearLocale ? null : locale ?? this.locale,
    themeId: themeId ?? this.themeId,
    accent: clearAccent ? null : accent ?? this.accent,
    oneHand: oneHand ?? this.oneHand,
    leftHanded: leftHanded ?? this.leftHanded,
    shortcuts: shortcuts ?? this.shortcuts,
    customShortcuts: customShortcuts ?? this.customShortcuts,
    padDeadzone: padDeadzone ?? this.padDeadzone,
    padRumble: padRumble ?? this.padRumble,
    gesturesSeen: gesturesSeen ?? this.gesturesSeen,
  );
}

const _kSensitivity = 'settings.sensitivity';
const _kNaturalScroll = 'settings.naturalScroll';
const _kHaptics = 'settings.haptics';
const _kLocale = 'settings.locale';
const _kTheme = 'settings.theme';
const _kAccent = 'settings.accent';
const _kOneHand = 'settings.oneHand';
const _kLeftHanded = 'settings.leftHanded';
const _kShortcuts = 'settings.shortcuts';
const _kPadDeadzone = 'settings.padDeadzone';
const _kPadRumble = 'settings.padRumble';
const _kCustomShortcuts = 'settings.customShortcuts';
const _kGesturesSeen = 'settings.gesturesSeen';

final settingsProvider = AsyncNotifierProvider<SettingsNotifier, Settings>(
  SettingsNotifier.new,
);

class SettingsNotifier extends AsyncNotifier<Settings> {
  @override
  Future<Settings> build() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_kLocale);
    final accent = prefs.getInt(_kAccent);
    final customs = customShortcutsFrom(prefs.getString(_kCustomShortcuts));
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
      oneHand: prefs.getBool(_kOneHand) ?? false,
      leftHanded: prefs.getBool(_kLeftHanded) ?? false,
      shortcuts: shortcutsFrom(prefs.getStringList(_kShortcuts), customs),
      customShortcuts: customs,
      padDeadzone: (prefs.getDouble(_kPadDeadzone) ?? 0.1).clamp(
        0.0,
        Settings.maxPadDeadzone,
      ),
      padRumble: prefs.getBool(_kPadRumble) ?? true,
      gesturesSeen: prefs.getBool(_kGesturesSeen) ?? false,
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
    await prefs.setBool(_kOneHand, next.oneHand);
    await prefs.setBool(_kGesturesSeen, next.gesturesSeen);
    await prefs.setBool(_kLeftHanded, next.leftHanded);
    await prefs.setStringList(_kShortcuts, [
      for (final s in next.shortcuts) s.prefKey,
    ]);
    await prefs.setString(
      _kCustomShortcuts,
      customShortcutsToJson(next.customShortcuts),
    );
    await prefs.setDouble(_kPadDeadzone, next.padDeadzone);
    await prefs.setBool(_kPadRumble, next.padRumble);
  }
}
