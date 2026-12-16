/// Stockage clé-valeur chiffré (Keychain iOS, Keystore Android).
library;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract class SecureKv {
  Future<String?> read(String k);
  Future<void> write(String k, String v);
  Future<void> delete(String k);
}

/// Implémentation de production.
class FlutterSecureKv implements SecureKv {
  FlutterSecureKv([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String k) => _storage.read(key: k);

  @override
  Future<void> write(String k, String v) => _storage.write(key: k, value: v);

  @override
  Future<void> delete(String k) => _storage.delete(key: k);
}

/// Implémentation en mémoire, pour les tests.
class MemoryKv implements SecureKv {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String k) async => values[k];

  @override
  Future<void> write(String k, String v) async => values[k] = v;

  @override
  Future<void> delete(String k) async => values.remove(k);
}
