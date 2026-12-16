import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';

import 'l10n/gen/app_localizations.dart';
import 'screens/home_screen.dart';
import 'theme.dart';

/// Widget racine. [locale] force une langue (tests, réglages) ; sinon celle du
/// téléphone est utilisée, avec le français par défaut.
class OrbitaleApp extends StatelessWidget {
  const OrbitaleApp({super.key, this.locale});

  final Locale? locale;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).homeTitle,
      debugShowCheckedModeBanner: false,
      theme: orbitaleTheme(),
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routes: {'/': (_) => const HomeScreen()},
    );
  }
}
