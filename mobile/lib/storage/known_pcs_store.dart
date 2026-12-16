/// PC déjà appairés, avec la clé qui permet de s'y reconnecter.
library;

import 'dart:convert';

import 'secure_kv.dart';

export 'secure_kv.dart';

class KnownPc {
  const KnownPc({
    required this.pcId,
    required this.name,
    required this.hosts,
    required this.port,
    required this.fingerprint,
    required this.deviceKey,
    required this.lastConnected,
  });

  factory KnownPc.fromJson(Map<String, Object?> json) => KnownPc(
    pcId: json['pcId']! as String,
    name: json['name']! as String,
    hosts: (json['hosts']! as List<Object?>).cast<String>(),
    port: json['port']! as int,
    fingerprint: json['fingerprint']! as String,
    deviceKey: json['deviceKey']! as String,
    lastConnected: DateTime.parse(json['lastConnected']! as String),
  );

  final String pcId;
  final String name;
  final List<String> hosts;
  final int port;
  final String fingerprint;
  final String deviceKey;
  final DateTime lastConnected;

  KnownPc copyWith({DateTime? lastConnected}) => KnownPc(
    pcId: pcId,
    name: name,
    hosts: hosts,
    port: port,
    fingerprint: fingerprint,
    deviceKey: deviceKey,
    lastConnected: lastConnected ?? this.lastConnected,
  );

  Map<String, Object?> toJson() => {
    'pcId': pcId,
    'name': name,
    'hosts': hosts,
    'port': port,
    'fingerprint': fingerprint,
    'deviceKey': deviceKey,
    'lastConnected': lastConnected.toUtc().toIso8601String(),
  };
}

class KnownPcsStore {
  KnownPcsStore(this._kv);

  static const _key = 'known_pcs';

  final SecureKv _kv;

  /// PC connus, le plus récemment utilisé d'abord. Un contenu illisible vaut
  /// une liste vide : il suffira de réappairer.
  Future<List<KnownPc>> list() async {
    final raw = await _kv.read(_key);
    if (raw == null) return [];
    try {
      final pcs =
          (jsonDecode(raw) as List<Object?>)
              .map((e) => KnownPc.fromJson(e! as Map<String, Object?>))
              .toList()
            ..sort((a, b) => b.lastConnected.compareTo(a.lastConnected));
      return pcs;
    } on Object {
      return [];
    }
  }

  Future<void> upsert(KnownPc pc) async {
    final pcs = (await list())..removeWhere((p) => p.pcId == pc.pcId);
    await _save([pc, ...pcs]);
  }

  Future<void> remove(String pcId) async {
    final pcs = (await list())..removeWhere((p) => p.pcId == pcId);
    await _save(pcs);
  }

  Future<void> _save(List<KnownPc> pcs) =>
      _kv.write(_key, jsonEncode([for (final p in pcs) p.toJson()]));
}
