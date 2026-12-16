import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';
import '../settings/settings.dart';
import 'appearance_picker.dart';
import 'shortcuts_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final s = ref.watch(settingsProvider).value ?? const Settings();
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _Section(l10n.sectionAppearance),
          const AppearancePicker(),
          _Section(l10n.sectionTouchpad),
          ListTile(
            title: Text(l10n.sensitivity),
            trailing: Text(
              '×${NumberFormat('0.##', l10n.localeName).format(s.sensitivity)}',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Slider(
              value: s.sensitivity,
              min: Settings.minSensitivity,
              max: Settings.maxSensitivity,
              divisions: 10,
              onChanged: (v) =>
                  notifier.change((s) => s.copyWith(sensitivity: v)),
            ),
          ),
          SwitchListTile(
            title: Text(l10n.naturalScroll),
            subtitle: Text(l10n.naturalScrollHint),
            value: s.naturalScroll,
            onChanged: (v) =>
                notifier.change((s) => s.copyWith(naturalScroll: v)),
          ),
          SwitchListTile(
            title: Text(l10n.haptics),
            value: s.haptics,
            onChanged: (v) => notifier.change((s) => s.copyWith(haptics: v)),
          ),
          ListTile(
            leading: const Icon(Icons.gesture),
            title: Text(l10n.gesturesReplay),
            enabled: s.gesturesSeen,
            onTap: () =>
                notifier.change((s) => s.copyWith(gesturesSeen: false)),
          ),
          _Section(l10n.sectionOneHand),
          SwitchListTile(
            title: Text(l10n.oneHandMode),
            subtitle: Text(l10n.oneHandModeHint),
            value: s.oneHand,
            onChanged: (v) => notifier.change((s) => s.copyWith(oneHand: v)),
          ),
          SwitchListTile(
            title: Text(l10n.leftHanded),
            subtitle: Text(l10n.leftHandedHint),
            value: s.leftHanded,
            onChanged: (v) => notifier.change((s) => s.copyWith(leftHanded: v)),
          ),
          ListTile(
            title: Text(l10n.shortcutsTitle),
            subtitle: Text(l10n.shortcutsCount(s.shortcuts.length)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ShortcutsScreen()),
            ),
          ),
          _Section(l10n.sectionGamepad),
          ListTile(
            title: Text(l10n.padDeadzone),
            subtitle: Text(l10n.padDeadzoneHint),
            trailing: Text(
              NumberFormat.percentPattern(l10n.localeName)
                  .format(s.padDeadzone),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Slider(
              key: const Key('pad-deadzone'),
              value: s.padDeadzone,
              max: Settings.maxPadDeadzone,
              divisions: 6,
              onChanged: (v) => notifier.change(
                // Pas de 5 % : évite 0,30000000000000004.
                (s) => s.copyWith(padDeadzone: (v * 20).round() / 20),
              ),
            ),
          ),
          SwitchListTile(
            title: Text(l10n.padRumble),
            subtitle: Text(l10n.padRumbleHint),
            value: s.padRumble,
            onChanged: (v) => notifier.change((s) => s.copyWith(padRumble: v)),
          ),
          _Section(l10n.sectionApp),
          ListTile(
            title: Text(l10n.language),
            trailing: DropdownButton<String>(
              value: s.locale?.languageCode ?? '',
              onChanged: (code) => notifier.change(
                (s) => code == null || code.isEmpty
                    ? s.copyWith(clearLocale: true)
                    : s.copyWith(locale: Locale(code)),
              ),
              items: [
                DropdownMenuItem(value: '', child: Text(l10n.languageSystem)),
                DropdownMenuItem(value: 'fr', child: Text(l10n.languageFrench)),
                DropdownMenuItem(
                  value: 'en',
                  child: Text(l10n.languageEnglish),
                ),
              ],
            ),
          ),
          ListTile(
            title: Text(l10n.aboutTitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).pushNamed('/about'),
          ),
        ],
      ),
    );
  }
}

/// Titre d'un groupe de réglages, avec plus d'air au-dessus qu'en dessous.
class _Section extends StatelessWidget {
  const _Section(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 24, 20, 4),
    child: Text(label, style: Theme.of(context).textTheme.titleSmall),
  );
}
