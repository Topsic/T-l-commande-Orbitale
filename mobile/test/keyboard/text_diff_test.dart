import 'package:flutter_test/flutter_test.dart';
import 'package:orbitale/keyboard/text_diff.dart';

void main() {
  test('diff_append', () {
    final d = TextDiff.compute('ab', 'abc');
    expect(d.deleted, 0);
    expect(d.inserted, 'c');
  });

  test('diff_backspace', () {
    final d = TextDiff.compute('abc', 'ab');
    expect(d.deleted, 1);
    expect(d.inserted, '');
  });

  test('diff_replace_selection', () {
    // Correction automatique : « bonjuor » remplacé par « bonjour ».
    final d = TextDiff.compute(' bonjuor', ' bonjour');
    expect(d.deleted, 3);
    expect(d.inserted, 'our');
  });

  test('diff_emoji_counts_one_grapheme', () {
    final d = TextDiff.compute(' a👨‍👩‍👧', ' a');
    expect(d.deleted, 1);
    expect(d.inserted, '');
  });

  test('identical text gives an empty diff', () {
    final d = TextDiff.compute('x', 'x');
    expect(d.deleted, 0);
    expect(d.inserted, '');
  });
}
