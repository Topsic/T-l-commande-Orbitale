import 'package:flutter_test/flutter_test.dart';
import 'package:orbitale/gamepad/pad_state.dart';
import 'package:orbitale/protocol/messages.dart';

import 'fixtures.dart';

const _deviceId = '4f1c2b7e-9a3d-4e5f-8b6a-1c2d3e4f5a6b';
const _key = 'AbCdEfGhIjKlMnOpQrStUvWxYz0123456789-_AbCde';

/// Équivalent Dart de chaque fixture client que l'app sait produire.
/// `key_no_mods_field` n'y figure pas : l'app envoie toujours `mods`.
/// `hello_proto1` non plus : c'est un téléphone resté en v1.
final Map<String, ClientMessage> _dartEquivalents = {
  'pair': const PairMsg(
    token: 'q3Z8xK2mN5pR7tV9wY1aBc',
    deviceId: _deviceId,
    deviceName: 'Pixel 9',
  ),
  'hello': const HelloMsg(deviceId: _deviceId, deviceKey: _key),
  'move': const MoveMsg(12.5, -3),
  'move_limit': const MoveMsg(1000, -1000),
  'button_left_click': const ButtonMsg(MouseBtn.left, BtnAction.click),
  'button_right_down': const ButtonMsg(MouseBtn.right, BtnAction.down),
  'scroll': const ScrollMsg(0, 2),
  'text_unicode': const TextMsg('Été 2026 🚀'),
  'text_max': TextMsg('a' * 1024),
  'key_enter': const KeyMsg('enter', [], KeyAction.press),
  'key_ctrl_c': const KeyMsg('c', [Modifier.ctrl], KeyAction.press),
  'key_shift_down': const KeyMsg('é', [
    Modifier.shift,
    Modifier.alt,
  ], KeyAction.down),
  'ping': const PingMsg(),
  'pong': const PongMsg(),
  'key_volume_up': const KeyMsg('volumeUp', [], KeyAction.press),
  'key_meta_d': const KeyMsg('d', [Modifier.meta], KeyAction.press),
  'key_f5': const KeyMsg('f5', [Modifier.alt], KeyAction.press),
  'theme': const ThemeMsg('nebula', accent: '#a78bfa'),
  'theme_default_accent': const ThemeMsg('orbit'),
  'pad': const PadState(
    buttons: PadButton.a | PadButton.up,
    lx: 0.5,
    ly: -1,
    ry: 1,
    rt: 1,
  ).toMessage(),
  'pad_rest': PadState.rest.toMessage(),
  'pad_end': const PadEndMsg(),
};

void main() {
  group('ClientMessage', () {
    final fixtures = fixtureList('client_messages_valid.json');

    for (final f in fixtures) {
      final name = f['name']! as String;
      final dart = _dartEquivalents[name];
      if (dart == null) continue;
      test('$name matches the shared fixture', () {
        expect(dart.toJson(), equals(f['json']));
      });
    }

    test('every fixture a current phone sends has a Dart equivalent', () {
      final names = fixtures.map((f) => f['name']).toSet()
        ..remove('key_no_mods_field')
        ..remove('hello_proto1')
        ..remove('hello_proto2');
      expect(names, equals(_dartEquivalents.keys.toSet()));
    });
  });

  group('ServerMessage', () {
    for (final f in fixtureList('server_messages.json')) {
      test('${f['name']} is accepted', () {
        expect(
          () => ServerMessage.fromJson(f['json']! as Map<String, Object?>),
          returnsNormally,
        );
      });
    }

    test('paired exposes key and pc', () {
      final m = ServerMessage.fromJson({
        't': 'paired',
        'deviceKey': _key,
        'pc': {'id': 'pc-1', 'name': 'Bureau'},
      });
      expect(m, isA<PairedMsg>());
      m as PairedMsg;
      expect((m.deviceKey, m.pcId, m.pcName), (_key, 'pc-1', 'Bureau'));
    });

    test('padStatus exposes its state', () {
      final m = ServerMessage.fromJson({
        't': 'padStatus',
        'state': 'no_driver',
      });
      expect((m as PadStatusMsg).state, 'no_driver');
    });

    test('rumble exposes both motors', () {
      final m = ServerMessage.fromJson({'t': 'rumble', 'l': 0.5, 'r': 1});
      m as RumbleMsg;
      expect((m.l, m.r), (0.5, 1.0));
    });

    test('rumble outside 0..1 throws FormatException', () {
      for (final bad in [
        {'t': 'rumble', 'l': -0.1, 'r': 0},
        {'t': 'rumble', 'l': 0, 'r': 1.5},
        {'t': 'rumble', 'l': 0},
      ]) {
        expect(() => ServerMessage.fromJson(bad), throwsFormatException);
      }
    });

    test('error exposes its code', () {
      final m = ServerMessage.fromJson({'t': 'error', 'code': 'expired'});
      expect((m as ErrorMsg).code, 'expired');
    });

    test('unknown type throws FormatException', () {
      expect(
        () => ServerMessage.fromJson({'t': 'nope'}),
        throwsFormatException,
      );
    });

    test('paired without pc throws FormatException', () {
      expect(
        () => ServerMessage.fromJson({'t': 'paired', 'deviceKey': _key}),
        throwsFormatException,
      );
    });
  });
}
