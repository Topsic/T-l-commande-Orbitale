import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbitale/gamepad/pad_sender.dart';
import 'package:orbitale/gamepad/pad_state.dart';
import 'package:orbitale/protocol/messages.dart';

PadState _a(bool down) => PadState.rest.withButton(PadButton.a, down: down);

void main() {
  late List<Map<String, Object?>> sent;
  late PadSender sender;

  setUp(() {
    sent = [];
    sender = PadSender((m) => sent.add(m.toJson()));
  });

  test('the first change goes out at once', () {
    fakeAsync((async) {
      sender.update(_a(true));
      expect(sent, [_a(true).toMessage().toJson()]);
    });
  });

  test('changes inside one frame are merged, the last one wins', () {
    fakeAsync((async) {
      sender.update(_a(true));
      async.elapse(const Duration(milliseconds: 4));
      sender.update(PadState.rest.withLeftStick(const Offset(0.1, 0)));
      sender.update(PadState.rest.withLeftStick(const Offset(0.2, 0)));
      expect(sent, hasLength(1));
      async.elapse(const Duration(milliseconds: 20));
      expect(sent, hasLength(2));
      expect(sent.last['lx'], 0.2);
    });
  });

  test('an unchanged state is not sent again', () {
    fakeAsync((async) {
      sender.update(_a(true));
      async.elapse(const Duration(milliseconds: 50));
      sender.update(_a(true));
      async.elapse(const Duration(milliseconds: 50));
      expect(sent, hasLength(1));
    });
  });

  test('never more than 60 messages a second', () {
    fakeAsync((async) {
      for (var i = 0; i < 1000; i++) {
        sender.update(PadState.rest.withLeftStick(Offset((i % 100) / 100, 0)));
        async.elapse(const Duration(milliseconds: 1));
      }
      expect(sent.length, lessThanOrEqualTo(61));
      expect(sent.length, greaterThan(50));
    });
  });

  test('leaving sends padEnd once and drops what was pending', () {
    fakeAsync((async) {
      sender.update(_a(true));
      sender.update(_a(false));
      sender.end();
      sender.end();
      async.elapse(const Duration(milliseconds: 50));
      sender.update(_a(true));
      expect(sent, [_a(true).toMessage().toJson(), const PadEndMsg().toJson()]);
    });
  });
}
