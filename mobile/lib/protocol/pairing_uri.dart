/// Contenu du QR code affiché par le PC (`docs/protocol.md`, §2).
library;

/// Version du format de l'URI, distincte de celle des messages : le contenu
/// du QR code n'a pas changé en v2.
const uriVersion = 1;

class PairingUri {
  const PairingUri({
    required this.hosts,
    required this.port,
    required this.token,
    required this.fingerprint,
    required this.pcName,
  });

  final List<String> hosts;
  final int port;
  final String token;

  /// SHA-256 du certificat du PC, en hex minuscule.
  final String fingerprint;
  final String pcName;

  static final _token = RegExp(r'^[A-Za-z0-9_-]{22}$');
  static final _fingerprint = RegExp(r'^[0-9a-f]{64}$');

  /// Lève [FormatException] si l'URI n'est pas une URI d'appairage valide.
  static PairingUri parse(String raw) {
    final Uri uri;
    try {
      uri = Uri.parse(raw.trim());
    } on FormatException {
      throw FormatException('URI illisible', raw);
    }
    if (uri.scheme != 'orbitale' || uri.host != 'pair') {
      throw FormatException('pas une URI Orbitale', raw);
    }
    final q = uri.queryParameters;
    String param(String key) =>
        q[key] ?? (throw FormatException('paramètre « $key » manquant', raw));

    if (param('v') != '$uriVersion') {
      throw FormatException('version non prise en charge', raw);
    }
    final hosts = param('h').split(',');
    if (hosts.isEmpty || !hosts.every(isPrivateIpv4)) {
      throw FormatException('adresse non privée', raw);
    }
    final port = int.tryParse(param('p'));
    if (port == null || port < 1 || port > 65535) {
      throw FormatException('port invalide', raw);
    }
    final token = param('t');
    if (!_token.hasMatch(token)) throw FormatException('jeton invalide', raw);
    final fingerprint = param('f');
    if (!_fingerprint.hasMatch(fingerprint)) {
      throw FormatException('empreinte invalide', raw);
    }
    return PairingUri(
      hosts: hosts,
      port: port,
      token: token,
      fingerprint: fingerprint,
      pcName: param('n'),
    );
  }
}

/// IPv4 d'un réseau privé : 10/8, 172.16/12 ou 192.168/16.
bool isPrivateIpv4(String host) {
  final parts = host.split('.');
  if (parts.length != 4) return false;
  final o = <int>[];
  for (final p in parts) {
    final n = int.tryParse(p);
    if (n == null || n < 0 || n > 255 || p != '$n') return false;
    o.add(n);
  }
  return o[0] == 10 ||
      (o[0] == 172 && o[1] >= 16 && o[1] <= 31) ||
      (o[0] == 192 && o[1] == 168);
}
