import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';
import '../settings/settings.dart';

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
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          ListTile(
            title: Text(l10n.sensitivity),
            subtitle: Slider(
              value: s.sensitivity,
              min: Settings.minSensitivity,
              max: Settings.maxSensitivity,
              divisions: 10,
              label: '×${s.sensitivity.toStringAsFixed(2)}',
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
          const Divider(),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(l10n.aboutTitle),
            onTap: () => Navigator.of(context).pushNamed('/about'),
          ),
        ],
      ),
    );
  }
}
