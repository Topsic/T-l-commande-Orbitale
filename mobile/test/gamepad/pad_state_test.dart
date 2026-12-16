import 'package:flutter_test/flutter_test.dart';
import 'package:orbitale/gamepad/pad_state.dart';

void main() {
  test('buttons use the XInput bits', () {
    expect(PadButton.a, 0x1000);
    expect(PadButton.y, 0x8000);
    expect(PadButton.start, 0x0010);
    expect(PadButton.lb, 0x0100);
  });

  test('pressing and releasing a button toggles only its bit', () {
    final s = PadState.rest
        .withButton(PadButton.a, down: true)
        .withButton(PadButton.b, down: true)
        .withButton(PadButton.a, down: false);
    expect(s.buttons, PadButton.b);
  });

  test('a stick pushed up on screen is positive on the pad', () {
    final s = PadState.rest.withLeftStick(const Offset(0.25, -1));
    expect((s.lx, s.ly), (0.25, 1.0));
    final r = PadState.rest.withRightStick(const Offset(-1, 0.5));
    expect((r.rx, r.ry), (-1.0, -0.5));
  });

  test('stick values are clamped to the unit range', () {
    final s = PadState.rest.withLeftStick(const Offset(3, -9));
    expect((s.lx, s.ly), (1.0, 1.0));
  });

  test('triggers are pressed fully', () {
    final s = PadState.rest.withTrigger(left: true, down: true);
    expect((s.lt, s.rt), (1.0, 0.0));
    expect(s.withTrigger(left: true, down: false), PadState.rest);
  });

  test('equal states are equal', () {
    expect(
      PadState.rest.withButton(PadButton.x, down: true),
      const PadState(buttons: PadButton.x),
    );
  });
}
