import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'connection/connection_controller.dart';
import 'connection/theme_sync.dart';
import 'connection/wifi_lock.dart';
import 'l10n/gen/app_localizations.dart';
import 'screens/about_screen.dart';
import 'screens/home_screen.dart';
import 'screens/remote_screen.dart';
import 'screens/scanner_screen.dart';
import 'screens/settings_screen.dart';
import 'settings/settings.dart';
import 'theme.dart';

/// Widget racine. [locale] force une langue (tests, réglages) ; sinon celle du
/// téléphone est utilisée, avec le français par défaut.
class OrbitaleApp extends ConsumerStatefulWidget {
  const OrbitaleApp({super.key, this.locale});

  final Locale? locale;

  @override
  ConsumerState<OrbitaleApp> createState() => _OrbitaleAppState();
}

class _OrbitaleAppState extends ConsumerState<OrbitaleApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // En arrière-plan, la connexion est fermée ; au retour, elle est rétablie.
    _lifecycle = AppLifecycleListener(
      onPause: () => ref.read(connectionProvider.notifier).onAppPaused(),
      onResume: () => ref.read(connectionProvider.notifier).onAppResumed(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(themeSyncProvider);
    ref.watch(wifiLockKeeperProvider);
    final settings = ref.watch(settingsProvider).value;
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).homeTitle,
      debugShowCheckedModeBanner: false,
      theme: orbitaleTheme(
        id: settings?.themeId ?? ThemeId.orbit,
        accent: settings?.accent,
      ),
      locale: widget.locale ?? settings?.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routes: {
        '/': (_) => const HomeScreen(),
        '/scan': (_) => const ScannerScreen(),
        '/remote': (_) => const RemoteScreen(),
        '/settings': (_) => const SettingsScreen(),
        '/about': (_) => const AboutScreen(),
      },
    );
  }
}
