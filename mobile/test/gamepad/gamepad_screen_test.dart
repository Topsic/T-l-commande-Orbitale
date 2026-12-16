import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orbitale/connection/connection_controller.dart';
import 'package:orbitale/gamepad/gamepad_screen.dart';
import 'package:orbitale/gamepad/pad_state.dart';
import 'package:orbitale/gamepad/pad_status.dart';
import 'package:orbitale/l10n/gen/app_localizations.dart';
import 'package:orbitale/protocol/messages.dart';
import 'package:orbitale/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Recorder extends ConnectionController {
  final List<Map<String, Object?>> sent = [];

  @override
  ConnState build() => const Connected('Bureau');

  @override
  void send(ClientMessage m) => sent.add(m.toJson());
}

Future<(_Recorder, ProviderContainer)> _pump(
  WidgetTester tester, {
  Size size = const Size(2400, 1080),
}) async {
  SharedPreferences.setMockInitialValues({'settings.haptics': false});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final recorder = _Recorder();
  final container = ProviderContainer(
    overrides: [connectionProvider.overrideWith(() => recorder)],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('fr'),
        theme: orbitaleTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const GamepadScreen(),
                  ),
                ),
                child: const Text('ouvrir'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('ouvrir'));
  await tester.pumpAndSettle();
  return (recorder, container);
}

Iterable<Map<String, Object?>> _pads(_Recorder r) =>
    r.sent.where((m) => m['t'] == 'pad');

Future<void> _frame(WidgetTester tester) =>
    tester.pump(const Duration(milliseconds: 20));

void main() {
  testWidgets('holding A presses the A bit until release', (tester) async {
    final (r, _) = await _pump(tester);
    final g = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('A')),
    );
    await _frame(tester);
    expect(_pads(r).last['b'], PadButton.a);
    await g.up();
    await _frame(tester);
    expect(_pads(r).last['b'], 0);
  });

  testWidgets('a button and a stick work at the same time', (tester) async {
    final (r, _) = await _pump(tester);
    final stick = find.bySemanticsLabel('Stick gauche');
    final a = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('A')),
      pointer: 1,
    );
    final s = await tester.startGesture(tester.getCenter(stick), pointer: 2);
    await s.moveBy(Offset(tester.getSize(stick).width, 0));
    await _frame(tester);
    final last = _pads(r).last;
    expect(last['b'], PadButton.a);
    expect(last['lx'], 1.0);
    await a.up();
    await s.up();
  });

  testWidgets('pushing the right stick up gives a positive ry, then rest', (
    tester,
  ) async {
    final (r, _) = await _pump(tester);
    final stick = find.bySemanticsLabel('Stick droit');
    final g = await tester.startGesture(tester.getCenter(stick));
    await g.moveBy(Offset(0, -tester.getSize(stick).height / 4));
    await _frame(tester);
    expect(_pads(r).last['ry'] as double, greaterThan(0.3));
    await g.up();
    await _frame(tester);
    expect(_pads(r).last['ry'], 0.0);
  });

  testWidgets('triggers press fully', (tester) async {
    final (r, _) = await _pump(tester);
    final g = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('RT')),
    );
    await _frame(tester);
    expect(_pads(r).last['rt'], 1.0);
    await g.up();
  });

  testWidgets('leaving the screen sends padEnd', (tester) async {
    final (r, _) = await _pump(tester);
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(r.sent.last, {'t': 'padEnd'});
  });

  testWidgets('a missing driver shows how to fix it', (tester) async {
    final (_, c) = await _pump(tester);
    expect(find.textContaining('ViGEmBus'), findsNothing);
    c.read(padStatusProvider.notifier).report('no_driver');
    await tester.pump();
    expect(find.textContaining('ViGEmBus'), findsOneWidget);
  });

  testWidgets('every control is labelled', (tester) async {
    await _pump(tester);
    for (final label in [
      'A',
      'B',
      'X',
      'Y',
      'LB',
      'RB',
      'LT',
      'RT',
      'Start',
      'Back',
      'Haut',
      'Bas',
      'Gauche',
      'Droite',
      'Stick gauche',
      'Stick droit',
    ]) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }
  });

  testWidgets('fits a small landscape phone with the notice shown', (
    tester,
  ) async {
    final (_, c) = await _pump(tester, size: const Size(1800, 900));
    c.read(padStatusProvider.notifier).report('no_driver');
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
