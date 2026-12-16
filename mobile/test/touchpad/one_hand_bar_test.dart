import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orbitale/l10n/gen/app_localizations.dart';
import 'package:orbitale/shortcuts/shortcuts.dart';
import 'package:orbitale/touchpad/one_hand_bar.dart';

Future<List<Map<String, Object?>>> _pump(
  WidgetTester tester, {
  bool leftHanded = false,
  bool naturalScroll = false,
  List<Shortcut> shortcuts = defaultShortcuts,
}) async {
  final sent = <Map<String, Object?>>[];
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('fr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: OneHandBar(
            send: (m) => sent.add(m.toJson()),
            leftHanded: leftHanded,
            naturalScroll: naturalScroll,
            haptics: false,
            shortcuts: shortcuts,
          ),
        ),
      ),
    ),
  );
  return sent;
}

Finder _left() => find.bySemanticsLabel('Clic gauche');
Finder _right() => find.bySemanticsLabel('Clic droit');
Finder _scroll() => find.bySemanticsLabel(RegExp('^Défilement'));

void main() {
  testWidgets('holding left click keeps the button down until release', (
    tester,
  ) async {
    final sent = await _pump(tester);
    final g = await tester.startGesture(tester.getCenter(_left()));
    await tester.pump(const Duration(milliseconds: 600));
    expect(sent, [
      {'t': 'b', 'btn': 'left', 'a': 'down'},
    ]);
    await g.up();
    expect(sent.last, {'t': 'b', 'btn': 'left', 'a': 'up'});
    expect(sent, hasLength(2));
  });

  testWidgets('a cancelled press still releases the button', (tester) async {
    final sent = await _pump(tester);
    final g = await tester.startGesture(tester.getCenter(_left()));
    await g.cancel();
    expect(sent.last, {'t': 'b', 'btn': 'left', 'a': 'up'});
  });

  testWidgets('leaving the screen mid-press releases the button', (
    tester,
  ) async {
    final sent = await _pump(tester);
    await tester.startGesture(tester.getCenter(_left()));
    await tester.pumpWidget(const SizedBox());
    expect(sent.last, {'t': 'b', 'btn': 'left', 'a': 'up'});
  });

  testWidgets('right click is a single click', (tester) async {
    final sent = await _pump(tester);
    await tester.tap(_right());
    expect(sent, [
      {'t': 'b', 'btn': 'right', 'a': 'click'},
    ]);
  });

  testWidgets('dragging down the strip scrolls down', (tester) async {
    final sent = await _pump(tester);
    await tester.drag(_scroll(), const Offset(0, 60));
    final dy = sent
        .where((m) => m['t'] == 's')
        .fold<double>(0, (a, m) => a + (m['dy']! as num));
    // La bande ne sert qu'à défiler : pas de seuil, tout le trajet compte.
    expect(dy, closeTo(60 / 20, 0.01));
  });

  testWidgets('natural scrolling reverses the strip', (tester) async {
    final sent = await _pump(tester, naturalScroll: true);
    await tester.drag(_scroll(), const Offset(0, 60));
    final dy = sent
        .where((m) => m['t'] == 's')
        .fold<double>(0, (a, m) => a + (m['dy']! as num));
    expect(dy, lessThan(0));
  });

  testWidgets('right-handed puts the scroll strip under the right thumb', (
    tester,
  ) async {
    await _pump(tester);
    expect(
      tester.getCenter(_scroll()).dx,
      greaterThan(tester.getCenter(_left()).dx),
    );
    expect(
      tester.getCenter(_left()).dx,
      greaterThan(tester.getCenter(_right()).dx),
    );
  });

  testWidgets('left-handed mirrors the bar', (tester) async {
    await _pump(tester, leftHanded: true);
    expect(
      tester.getCenter(_scroll()).dx,
      lessThan(tester.getCenter(_left()).dx),
    );
    expect(
      tester.getCenter(_left()).dx,
      lessThan(tester.getCenter(_right()).dx),
    );
  });

  testWidgets('the bar buttons are at least 56 dp tall', (tester) async {
    await _pump(tester);
    for (final f in [_left(), _right(), _scroll()]) {
      expect(tester.getSize(f).height, greaterThanOrEqualTo(56));
    }
  });

  testWidgets('a custom shortcut types its text', (tester) async {
    final sent = await _pump(
      tester,
      shortcuts: const [
        CustomShortcut(id: 'x', name: 'Salut', text: 'Bonjour à tous'),
      ],
    );
    await tester.tap(find.bySemanticsLabel('Salut'));
    expect(sent, [
      {'t': 'txt', 'v': 'Bonjour à tous'},
    ]);
  });

  testWidgets('a shortcut sends its key', (tester) async {
    final sent = await _pump(
      tester,
      shortcuts: const [ShortcutId.copy, ShortcutId.volumeUp],
    );
    await tester.tap(find.bySemanticsLabel('Volume +'));
    expect(sent, [shortcutMessage(ShortcutId.volumeUp).toJson()]);
    expect(find.bySemanticsLabel('Coller'), findsNothing);
  });

  testWidgets('no shortcuts, no shortcut row', (tester) async {
    await _pump(tester, shortcuts: const []);
    expect(find.byKey(const Key('shortcut-row')), findsNothing);
    expect(_left(), findsOneWidget);
  });
}
