/// Envoie le thème du téléphone au PC, pour que sa fenêtre suive.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../protocol/messages.dart';
import '../settings/settings.dart';
import '../theme.dart';
import 'connection_controller.dart';

/// Message `theme` pour ces réglages. L'accent envoyé est celui affiché,
/// déjà ajusté au fond du thème.
ThemeMsg themeMessageFor(Settings s) => ThemeMsg(
  s.themeId.name,
  accent: s.accent == null ? null : hexOf(effectiveAccent(s.themeId, s.accent)),
);

/// À écouter tant que l'app tourne : envoie le thème à chaque connexion et
/// à chaque changement de thème ou d'accent.
final themeSyncProvider = Provider<void>((ref) {
  void sendCurrent() {
    final settings = ref.read(settingsProvider).value;
    if (settings == null) return;
    ref.read(connectionProvider.notifier).send(themeMessageFor(settings));
  }

  ref
    ..listen(connectionProvider, (prev, next) {
      if (next is Connected && prev is! Connected) sendCurrent();
    })
    ..listen(settingsProvider, (prev, next) {
      final before = prev?.value;
      final after = next.value;
      if (after == null) return;
      // Premier chargement : la connexion, si elle arrive après, enverra.
      if (before == null && ref.read(connectionProvider) is! Connected) return;
      if (before != null &&
          before.themeId == after.themeId &&
          before.accent == after.accent) {
        return;
      }
      sendCurrent();
    });
});
