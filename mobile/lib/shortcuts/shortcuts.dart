/// Raccourcis du mode une main : un appui envoie une touche ou un texte au
/// PC. Tout faits ([ShortcutId]) ou créés par l'utilisateur
/// ([CustomShortcut]).
library;

import 'dart:convert';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';
import '../protocol/messages.dart';

/// Un raccourci de la rangée une main.
sealed class Shortcut {
  /// Identifiant dans la liste ordonnée des préférences.
  String get prefKey;
}

/// Le nom sert d'identifiant dans les préférences : ne pas renommer.
enum ShortcutId implements Shortcut {
  copy,
  paste,
  cut,
  undo,
  redo,
  selectAll,
  altTab,
  desktop,
  screenshot,
  volumeDown,
  volumeUp,
  mute,
  playPause,
  nextTrack,
  prevTrack,
  escape,
  enter,
  backspace;

  @override
  String get prefKey => name;
}

const List<Shortcut> defaultShortcuts = [
  ShortcutId.copy,
  ShortcutId.paste,
  ShortcutId.altTab,
  ShortcutId.playPause,
  ShortcutId.volumeDown,
  ShortcutId.volumeUp,
];

const _ctrl = [Modifier.ctrl];

KeyMsg shortcutMessage(ShortcutId id) {
  final (key, mods) = switch (id) {
    ShortcutId.copy => ('c', _ctrl),
    ShortcutId.paste => ('v', _ctrl),
    ShortcutId.cut => ('x', _ctrl),
    ShortcutId.undo => ('z', _ctrl),
    ShortcutId.redo => ('y', _ctrl),
    ShortcutId.selectAll => ('a', _ctrl),
    ShortcutId.altTab => ('tab', const [Modifier.alt]),
    ShortcutId.desktop => ('d', const [Modifier.meta]),
    // Impr. écran ouvre l'outil Capture d'écran sur Windows 11.
    ShortcutId.screenshot => ('printScreen', const <Modifier>[]),
    ShortcutId.volumeDown => ('volumeDown', const <Modifier>[]),
    ShortcutId.volumeUp => ('volumeUp', const <Modifier>[]),
    ShortcutId.mute => ('volumeMute', const <Modifier>[]),
    ShortcutId.playPause => ('playPause', const <Modifier>[]),
    ShortcutId.nextTrack => ('nextTrack', const <Modifier>[]),
    ShortcutId.prevTrack => ('prevTrack', const <Modifier>[]),
    ShortcutId.escape => ('escape', const <Modifier>[]),
    ShortcutId.enter => ('enter', const <Modifier>[]),
    ShortcutId.backspace => ('backspace', const <Modifier>[]),
  };
  return KeyMsg(key, mods, KeyAction.press);
}

String shortcutLabel(AppLocalizations l10n, Shortcut s) => switch (s) {
  CustomShortcut(:final name) => name,
  ShortcutId id => _builtInLabel(l10n, id),
};

String _builtInLabel(AppLocalizations l10n, ShortcutId id) => switch (id) {
  ShortcutId.copy => l10n.shortcutCopy,
  ShortcutId.paste => l10n.shortcutPaste,
  ShortcutId.cut => l10n.shortcutCut,
  ShortcutId.undo => l10n.shortcutUndo,
  ShortcutId.redo => l10n.shortcutRedo,
  ShortcutId.selectAll => l10n.shortcutSelectAll,
  ShortcutId.altTab => l10n.shortcutAltTab,
  ShortcutId.desktop => l10n.shortcutDesktop,
  ShortcutId.screenshot => l10n.shortcutScreenshot,
  ShortcutId.volumeDown => l10n.shortcutVolumeDown,
  ShortcutId.volumeUp => l10n.shortcutVolumeUp,
  ShortcutId.mute => l10n.shortcutMute,
  ShortcutId.playPause => l10n.shortcutPlayPause,
  ShortcutId.nextTrack => l10n.shortcutNextTrack,
  ShortcutId.prevTrack => l10n.shortcutPrevTrack,
  ShortcutId.escape => l10n.shortcutEscape,
  ShortcutId.enter => l10n.shortcutEnter,
  ShortcutId.backspace => l10n.shortcutBackspace,
};

IconData shortcutIcon(Shortcut s) => switch (s) {
  CustomShortcut(:final text) =>
    text != null ? Icons.short_text : Icons.keyboard_outlined,
  ShortcutId id => _builtInIcon(id),
};

IconData _builtInIcon(ShortcutId id) => switch (id) {
  ShortcutId.copy => Icons.content_copy,
  ShortcutId.paste => Icons.content_paste,
  ShortcutId.cut => Icons.content_cut,
  ShortcutId.undo => Icons.undo,
  ShortcutId.redo => Icons.redo,
  ShortcutId.selectAll => Icons.select_all,
  ShortcutId.altTab => Icons.tab,
  ShortcutId.desktop => Icons.desktop_windows_outlined,
  ShortcutId.screenshot => Icons.screenshot_monitor_outlined,
  ShortcutId.volumeDown => Icons.volume_down,
  ShortcutId.volumeUp => Icons.volume_up,
  ShortcutId.mute => Icons.volume_off,
  ShortcutId.playPause => Icons.play_arrow,
  ShortcutId.nextTrack => Icons.skip_next,
  ShortcutId.prevTrack => Icons.skip_previous,
  ShortcutId.escape => Icons.close,
  ShortcutId.enter => Icons.keyboard_return,
  ShortcutId.backspace => Icons.backspace_outlined,
};

/// Message envoyé au PC par un raccourci.
ClientMessage messageOf(Shortcut s) => switch (s) {
  ShortcutId id => shortcutMessage(id),
  CustomShortcut(:final text?) => TextMsg(text),
  CustomShortcut(:final keyName, :final mods) => KeyMsg(
    keyName!,
    mods,
    KeyAction.press,
  ),
};

/// Raccourcis enregistrés, dans l'ordre, sans doublon ni inconnu ;
/// les raccourcis par défaut s'il n'y a rien d'enregistré.
List<Shortcut> shortcutsFrom(
  List<String>? keys, [
  List<CustomShortcut> customs = const [],
]) {
  if (keys == null) return defaultShortcuts;
  final byKey = {
    for (final id in ShortcutId.values) id.prefKey: id as Shortcut,
    for (final c in customs) c.prefKey: c,
  };
  final seen = <String>{};
  return [
    for (final k in keys)
      if (byKey[k] case final s? when seen.add(k)) s,
  ];
}

/// Au plus autant de raccourcis personnels.
const maxCustomShortcuts = 30;
const maxCustomNameLength = 24;
const maxCustomTextLength = 1024;

/// Touches proposées pour une combinaison : toutes connues du protocole.
final List<String> customKeyChoices = List.unmodifiable([
  for (var c = 0x61; c <= 0x7a; c++) String.fromCharCode(c),
  for (var d = 0; d <= 9; d++) '$d',
  for (var f = 1; f <= 12; f++) 'f$f',
  ..._namedKeys,
]);

const _namedKeys = [
  'escape',
  'tab',
  'enter',
  'backspace',
  'delete',
  'space',
  'up',
  'down',
  'left',
  'right',
  'home',
  'end',
  'pageUp',
  'pageDown',
  'printScreen',
  'volumeUp',
  'volumeDown',
  'volumeMute',
  'playPause',
  'nextTrack',
  'prevTrack',
];

/// Raccourci créé par l'utilisateur : une combinaison ([keyName] et [mods])
/// ou un texte à taper ([text]), jamais les deux.
@immutable
final class CustomShortcut implements Shortcut {
  const CustomShortcut({
    required this.id,
    required this.name,
    this.keyName,
    this.mods = const [],
    this.text,
  }) : assert((keyName == null) != (text == null));

  final String id;
  final String name;
  final String? keyName;
  final List<Modifier> mods;
  final String? text;

  @override
  String get prefKey => 'custom:$id';

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'key': ?keyName,
    if (keyName != null) 'mods': [for (final m in mods) m.name],
    'text': ?text,
  };

  /// Null si l'entrée est mal formée : elle ne doit jamais partir au PC.
  static CustomShortcut? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final id = json['id'];
    final name = json['name'];
    final key = json['key'];
    final text = json['text'];
    if (id is! String || id.isEmpty) return null;
    if (name is! String || !isValidCustomName(name)) return null;
    if (text != null) {
      if (key != null || text is! String || !isValidCustomText(text)) {
        return null;
      }
      return CustomShortcut(id: id, name: name, text: text);
    }
    if (key is! String || !customKeyChoices.contains(key)) return null;
    final rawMods = json['mods'] ?? const <Object?>[];
    if (rawMods is! List<Object?>) return null;
    final mods = <Modifier>[];
    for (final m in rawMods) {
      final mod = Modifier.values.where((v) => v.name == m).firstOrNull;
      if (mod == null) return null;
      if (!mods.contains(mod)) mods.add(mod);
    }
    return CustomShortcut(id: id, name: name, keyName: key, mods: mods);
  }

  @override
  bool operator ==(Object other) =>
      other is CustomShortcut &&
      other.id == id &&
      other.name == name &&
      other.keyName == keyName &&
      listEquals(other.mods, mods) &&
      other.text == text;

  @override
  int get hashCode =>
      Object.hash(id, name, keyName, Object.hashAll(mods), text);

  @override
  String toString() => 'CustomShortcut($id, $name)';
}

bool isValidCustomName(String name) {
  final n = name.trim().length;
  return n >= 1 && name.length <= maxCustomNameLength;
}

bool isValidCustomText(String text) =>
    text.isNotEmpty && text.length <= maxCustomTextLength;

/// Raccourcis personnels enregistrés ; les entrées invalides sont ignorées.
List<CustomShortcut> customShortcutsFrom(String? raw) {
  if (raw == null) return const [];
  final Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException {
    return const [];
  }
  if (decoded is! List<Object?>) return const [];
  return [
    for (final e in decoded)
      ?CustomShortcut.fromJson(e),
  ].take(maxCustomShortcuts).toList();
}

String customShortcutsToJson(List<CustomShortcut> customs) =>
    jsonEncode([for (final c in customs) c.toJson()]);

/// « Ctrl + Maj + T », comme sur un clavier.
String comboLabel(AppLocalizations l10n, CustomShortcut c) => [
  for (final m in Modifier.values)
    if (c.mods.contains(m)) modifierLabel(l10n, m),
  keyLabel(l10n, c.keyName ?? ''),
].join(' + ');

String modifierLabel(AppLocalizations l10n, Modifier m) => switch (m) {
  Modifier.ctrl => 'Ctrl',
  Modifier.alt => 'Alt',
  Modifier.shift => l10n.modShift,
  Modifier.meta => 'Win',
};

String keyLabel(AppLocalizations l10n, String key) => switch (key) {
  'escape' => l10n.shortcutEscape,
  'tab' => 'Tab',
  'enter' => l10n.shortcutEnter,
  'backspace' => l10n.shortcutBackspace,
  'delete' => l10n.keyDelete,
  'space' => l10n.keySpace,
  'up' => '↑',
  'down' => '↓',
  'left' => '←',
  'right' => '→',
  'home' => l10n.keyHome,
  'end' => l10n.keyEnd,
  'pageUp' => l10n.keyPageUp,
  'pageDown' => l10n.keyPageDown,
  'printScreen' => l10n.keyPrintScreen,
  'volumeUp' => l10n.shortcutVolumeUp,
  'volumeDown' => l10n.shortcutVolumeDown,
  'volumeMute' => l10n.shortcutMute,
  'playPause' => l10n.shortcutPlayPause,
  'nextTrack' => l10n.shortcutNextTrack,
  'prevTrack' => l10n.shortcutPrevTrack,
  _ => key.toUpperCase(),
};
