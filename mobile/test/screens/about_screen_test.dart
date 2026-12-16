import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orbitale/l10n/gen/app_localizations.dart';
import 'package:orbitale/screens/about_screen.dart';
import 'package:package_info_plus/package_info_plus.dart';

Future<List<Uri>> pumpAbout(WidgetTester tester, Locale locale) async {
  PackageInfo.setMockInitialValues(
    appName: 'orbitale',
    packageName: 'com.topsic.orbitale',
    version: '1.0.0',
    buildNumber: '1',
    buildSignature: '',
  );
  final opened = <Uri>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        openUrlProvider.overrideWithValue((uri) async => opened.add(uri)),
      ],
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const AboutScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return opened;
}

void main() {
  testWidgets('about_screen_shows_version_and_license', (tester) async {
    await pumpAbout(tester, const Locale('fr'));
    expect(find.text('Version 1.0.0 (1)'), findsOneWidget);
    expect(find.textContaining('MIT'), findsOneWidget);
  });

  testWidgets('privacy policy link opens the published policy', (tester) async {
    final opened = await pumpAbout(tester, const Locale('en'));
    await tester.tap(find.text('Privacy policy'));
    await tester.pump();
    expect(opened, [privacyPolicyUrl]);
  });

  testWidgets('open source licenses page is reachable', (tester) async {
    await pumpAbout(tester, const Locale('fr'));
    await tester.tap(find.text('Licences open source'));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
  });
}
