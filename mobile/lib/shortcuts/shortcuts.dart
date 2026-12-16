/// Raccourcis du mode une main : un appui envoie une touche au PC.
library;

import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';
import '../protocol/messages.dart';

/// Le nom sert d'identifiant dans les préférences : ne pas renommer.
enum ShortcutId {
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
  backspace,
}

const defaultShortcuts = [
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

String shortcutLabel(AppLocalizations l10n, ShortcutId id) => switch (id) {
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

IconData shortcutIcon(ShortcutId id) => switch (id) {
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

/// Raccourcis enregistrés, dans l'ordre, sans doublon ni inconnu ;
/// les raccourcis par défaut s'il n'y a rien d'enregistré.
List<ShortcutId> shortcutsFrom(List<String>? names) {
  if (names == null) return defaultShortcuts;
  final seen = <ShortcutId>{};
  for (final n in names) {
    for (final id in ShortcutId.values) {
      if (id.name == n) seen.add(id);
    }
  }
  return seen.toList();
}
