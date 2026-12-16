import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Set<String> keysOf(String path) {
  final map = jsonDecode(File(path).readAsStringSync()) as Map<String, Object?>;
  return map.keys.where((k) => !k.startsWith('@')).toSet();
}

void main() {
  test('fr_and_en_have_same_keys', () {
    final fr = keysOf('lib/l10n/app_fr.arb');
    final en = keysOf('lib/l10n/app_en.arb');
    expect(fr.difference(en), isEmpty, reason: 'clés absentes en anglais');
    expect(en.difference(fr), isEmpty, reason: 'clés absentes en français');
  });

  test('every French key has a description for translators', () {
    final map = jsonDecode(
      File('lib/l10n/app_fr.arb').readAsStringSync(),
    ) as Map<String, Object?>;
    final missing = [
      for (final k in map.keys)
        if (!k.startsWith('@') && map['@$k'] == null) k,
    ];
    expect(missing, isEmpty);
  });

  test('no_hardcoded_strings', () {
    final literal = RegExp(r'''Text\(\s*['"]''');
    final offenders = <String>[];
    for (final dir in ['lib/screens', 'lib/keyboard', 'lib/touchpad']) {
      for (final f in Directory(
        dir,
      ).listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        final lines = f.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (literal.hasMatch(lines[i])) offenders.add('${f.path}:${i + 1}');
        }
      }
    }
    expect(offenders, isEmpty);
  });
}
