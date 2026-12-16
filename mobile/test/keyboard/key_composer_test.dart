import 'package:characters/characters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbitale/keyboard/key_composer.dart';
import 'package:orbitale/protocol/messages.dart';

({KeyComposer k, List<Map<String, Object?>> out}) make() {
  final out = <Map<String, Object?>>[];
  return (k: KeyComposer((m) => out.add(m.toJson())), out: out);
}

Map<String, Object?> key(String k, [List<String> mods = const []]) => {
  't': 'k',
  'key': k,
  'mods': mods,
  'a': 'press',
};

void main() {
  test('plain_text_sends_txt', () {
    final t = make();
    t.k.onTextChanged(' ', ' Été');
    expect(t.out, [
      {'t': 'txt', 'v': 'Été'},
    ]);
  });

  test('deleted characters send backspaces', () {
    final t = make();
    t.k.onTextChanged(' ab', ' ');
    expect(t.out, [key('backspace'), key('backspace')]);
  });

  test('ctrl_then_c_sends_key_with_mods_and_clears_sticky', () {
    final t = make();
    t.k.toggleSticky(Modifier.ctrl);
    expect(t.k.sticky, {Modifier.ctrl});
    t.k.onTextChanged(' ', ' C');
    expect(t.out, [
      key('c', ['ctrl']),
    ]);
    expect(t.k.sticky, isEmpty);
    t.k.onTextChanged(' ', ' d');
    expect(t.out.last, {'t': 'txt', 'v': 'd'});
  });

  test('toggling a sticky modifier twice turns it off', () {
    final t = make();
    t.k
      ..toggleSticky(Modifier.alt)
      ..toggleSticky(Modifier.alt);
    expect(t.k.sticky, isEmpty);
  });

  test('sticky modifiers with several characters fall back to text', () {
    final t = make();
    t.k.toggleSticky(Modifier.ctrl);
    t.k.onTextChanged(' ', ' ab');
    expect(t.out, [
      {'t': 'txt', 'v': 'ab'},
    ]);
    expect(t.k.sticky, isEmpty);
  });

  test('special_enter_with_shift', () {
    final t = make();
    t.k.toggleSticky(Modifier.shift);
    t.k.special('enter');
    expect(t.out, [
      key('enter', ['shift']),
    ]);
    expect(t.k.sticky, isEmpty);
  });

  test('modifiers are sent in a stable order', () {
    final t = make();
    t.k
      ..toggleSticky(Modifier.shift)
      ..toggleSticky(Modifier.ctrl);
    t.k.special('tab');
    expect(t.out.single['mods'], ['ctrl', 'shift']);
  });

  test('chunks_long_text_on_grapheme_boundaries', () {
    final text = List.filled(375, 'ab👨‍👩‍👧').join(); // > 3000 unités UTF-16
    expect(text.length, greaterThan(3000));
    final chunks = KeyComposer.chunkText(text);
    expect(chunks.length, greaterThan(1));
    for (final c in chunks) {
      expect(c.length, lessThanOrEqualTo(1024));
      // Chaque morceau commence et finit sur une frontière de graphème.
      expect(c.characters.join(), c);
      expect(
        c.characters.last == '👨‍👩‍👧' ||
            c.characters.last == 'b' ||
            c.characters.last == 'a',
        isTrue,
      );
    }
    expect(chunks.join(), text);
  });

  test('long pasted text is sent in several txt messages', () {
    final t = make();
    t.k.onTextChanged(' ', ' ${'x' * 2500}');
    expect(t.out.map((m) => m['t']), ['txt', 'txt', 'txt']);
    expect(t.out.map((m) => m['v']).join(), 'x' * 2500);
  });
}
