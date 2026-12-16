import 'dart:convert';
import 'dart:io';

/// Lit une fixture partagée avec le PC (`protocol/fixtures/`).
Object? readFixture(String name) =>
    jsonDecode(File('../protocol/fixtures/$name').readAsStringSync());

List<Map<String, Object?>> fixtureList(String name) =>
    (readFixture(name)! as List<Object?>).cast<Map<String, Object?>>();
