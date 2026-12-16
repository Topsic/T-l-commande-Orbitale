/// Identifiant de ce téléphone auprès des PC.
library;

import 'package:uuid/uuid.dart';

import 'secure_kv.dart';

abstract final class DeviceIdentity {
  static const _key = 'device_id';

  /// UUID v4 généré au premier appel, puis conservé.
  static Future<String> deviceId(SecureKv kv) async {
    final existing = await kv.read(_key);
    if (existing != null && existing.isNotEmpty) return existing;
    final id = const Uuid().v4();
    await kv.write(_key, id);
    return id;
  }
}
