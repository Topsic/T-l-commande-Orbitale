/// Messages du protocole v3 (`docs/protocol.md`).
library;

/// Version du protocole envoyée dans `pair` et `hello`.
const protoVersion = 3;

enum MouseBtn { left, right, middle }

enum BtnAction { click, down, up }

enum KeyAction { press, down, up }

enum Modifier { ctrl, alt, shift, meta }

/// Message envoyé par le téléphone.
sealed class ClientMessage {
  const ClientMessage();

  Map<String, Object?> toJson();
}

final class PairMsg extends ClientMessage {
  const PairMsg({
    required this.token,
    required this.deviceId,
    required this.deviceName,
  });

  final String token;
  final String deviceId;
  final String deviceName;

  @override
  Map<String, Object?> toJson() => {
    't': 'pair',
    'token': token,
    'device': {'id': deviceId, 'name': deviceName},
    'proto': protoVersion,
  };
}

final class HelloMsg extends ClientMessage {
  const HelloMsg({required this.deviceId, required this.deviceKey});

  final String deviceId;
  final String deviceKey;

  @override
  Map<String, Object?> toJson() => {
    't': 'hello',
    'deviceId': deviceId,
    'deviceKey': deviceKey,
    'proto': protoVersion,
  };
}

final class MoveMsg extends ClientMessage {
  const MoveMsg(this.dx, this.dy);

  final double dx;
  final double dy;

  @override
  Map<String, Object?> toJson() => {'t': 'm', 'dx': dx, 'dy': dy};
}

final class ButtonMsg extends ClientMessage {
  const ButtonMsg(this.btn, this.a);

  final MouseBtn btn;
  final BtnAction a;

  @override
  Map<String, Object?> toJson() => {'t': 'b', 'btn': btn.name, 'a': a.name};
}

final class ScrollMsg extends ClientMessage {
  const ScrollMsg(this.dx, this.dy);

  final double dx;
  final double dy;

  @override
  Map<String, Object?> toJson() => {'t': 's', 'dx': dx, 'dy': dy};
}

final class TextMsg extends ClientMessage {
  const TextMsg(this.v);

  final String v;

  @override
  Map<String, Object?> toJson() => {'t': 'txt', 'v': v};
}

final class KeyMsg extends ClientMessage {
  const KeyMsg(this.key, this.mods, this.a);

  /// Nom de touche (`enter`, `tab`…) ou un caractère unique.
  final String key;
  final List<Modifier> mods;
  final KeyAction a;

  @override
  Map<String, Object?> toJson() => {
    't': 'k',
    'key': key,
    'mods': [for (final m in mods) m.name],
    'a': a.name,
  };
}

/// Thème choisi, pour que la fenêtre du PC suive (v2).
final class ThemeMsg extends ClientMessage {
  const ThemeMsg(this.id, {this.accent});

  final String id;

  /// `#rrggbb`, ou `null` pour la couleur du thème.
  final String? accent;

  @override
  Map<String, Object?> toJson() => {'t': 'theme', 'id': id, 'accent': ?accent};
}

/// État de la manette (v2) : boutons en bits XInput, sticks dans [-1, 1]
/// (haut positif), gâchettes dans [0, 1].
final class PadMsg extends ClientMessage {
  const PadMsg({
    required this.buttons,
    required this.lx,
    required this.ly,
    required this.rx,
    required this.ry,
    required this.lt,
    required this.rt,
  });

  final int buttons;
  final double lx, ly, rx, ry, lt, rt;

  @override
  Map<String, Object?> toJson() => {
    't': 'pad',
    'b': buttons,
    'lx': lx,
    'ly': ly,
    'rx': rx,
    'ry': ry,
    'lt': lt,
    'rt': rt,
  };
}

/// L'écran manette se ferme (v2).
final class PadEndMsg extends ClientMessage {
  const PadEndMsg();

  @override
  Map<String, Object?> toJson() => {'t': 'padEnd'};
}

final class PingMsg extends ClientMessage {
  const PingMsg();

  @override
  Map<String, Object?> toJson() => {'t': 'ping'};
}

final class PongMsg extends ClientMessage {
  const PongMsg();

  @override
  Map<String, Object?> toJson() => {'t': 'pong'};
}

/// Message reçu du PC.
sealed class ServerMessage {
  const ServerMessage();

  /// Lève [FormatException] pour un message inconnu ou incomplet.
  factory ServerMessage.fromJson(Map<String, Object?> json) {
    T field<T>(Map<String, Object?> m, String key) {
      final v = m[key];
      if (v is! T) throw FormatException('champ « $key » invalide', json);
      return v;
    }

    return switch (json['t']) {
      'paired' => () {
        final pc = field<Map<String, Object?>>(json, 'pc');
        return PairedMsg(
          deviceKey: field<String>(json, 'deviceKey'),
          pcId: field<String>(pc, 'id'),
          pcName: field<String>(pc, 'name'),
        );
      }(),
      'welcome' => const WelcomeMsg(),
      'error' => ErrorMsg(field<String>(json, 'code')),
      'padStatus' => PadStatusMsg(field<String>(json, 'state')),
      'rumble' => () {
        double motor(String key) {
          final v = field<num>(json, key).toDouble();
          if (v < 0 || v > 1) {
            throw FormatException('champ « $key » hors de 0..1', json);
          }
          return v;
        }

        return RumbleMsg(motor('l'), motor('r'));
      }(),
      'ping' => const ServerPing(),
      'pong' => const ServerPong(),
      _ => throw FormatException('message inconnu', json),
    };
  }
}

/// Vibration demandée par un jeu (v3) : gros moteur [l], petit moteur [r],
/// de 0 à 1.
final class RumbleMsg extends ServerMessage {
  const RumbleMsg(this.l, this.r);

  final double l;
  final double r;
}

final class PairedMsg extends ServerMessage {
  const PairedMsg({
    required this.deviceKey,
    required this.pcId,
    required this.pcName,
  });

  final String deviceKey;
  final String pcId;
  final String pcName;
}

final class WelcomeMsg extends ServerMessage {
  const WelcomeMsg();
}

final class ErrorMsg extends ServerMessage {
  const ErrorMsg(this.code);

  final String code;
}

/// La manette n'a pas pu être branchée sur le PC (v2).
final class PadStatusMsg extends ServerMessage {
  const PadStatusMsg(this.state);

  /// `no_driver` ou `failed`.
  final String state;
}

final class ServerPing extends ServerMessage {
  const ServerPing();
}

final class ServerPong extends ServerMessage {
  const ServerPong();
}
