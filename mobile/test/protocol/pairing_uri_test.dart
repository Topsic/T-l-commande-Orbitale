import 'package:flutter_test/flutter_test.dart';
import 'package:orbitale/protocol/pairing_uri.dart';

import 'fixtures.dart';

void main() {
  final fixtures = readFixture('pairing_uris.json')! as Map<String, Object?>;

  for (final c
      in (fixtures['valid']! as List<Object?>).cast<Map<String, Object?>>()) {
    test('parses ${c['uri']}', () {
      final uri = PairingUri.parse(c['uri']! as String);
      final e = c['expected']! as Map<String, Object?>;
      expect(uri.hosts, e['hosts']);
      expect(uri.port, e['port']);
      expect(uri.token, e['token']);
      expect(uri.fingerprint, e['fingerprint']);
      expect(uri.pcName, e['pcName']);
    });
  }

  for (final c
      in (fixtures['invalid']! as List<Object?>).cast<Map<String, Object?>>()) {
    test('rejects: ${c['reason']}', () {
      expect(
        () => PairingUri.parse(c['uri']! as String),
        throwsFormatException,
      );
    });
  }

  test('rejects garbage', () {
    expect(() => PairingUri.parse('pas une uri'), throwsFormatException);
  });
}
