import 'package:flutter_test/flutter_test.dart';
import 'package:orbitale/touchpad/motion_accumulator.dart';

const frame = Duration(milliseconds: 16);

void main() {
  test('accumulator_flush_null_when_idle', () {
    final m = MotionAccumulator();
    expect(m.flush(), isNull);
    m.add(3, 4, frame);
    expect(m.flush(), isNotNull);
    expect(m.flush(), isNull);
  });

  test('slow motion is passed through with sensitivity', () {
    final m = MotionAccumulator(sensitivity: 2);
    m.add(1, -1, const Duration(milliseconds: 100));
    final msg = m.flush()!;
    expect(msg.dx, closeTo(2, 1e-9));
    expect(msg.dy, closeTo(-2, 1e-9));
  });

  test('higher_speed_moves_further', () {
    final slow = MotionAccumulator()
      ..add(10, 0, const Duration(milliseconds: 50));
    final fast = MotionAccumulator()
      ..add(10, 0, const Duration(milliseconds: 5));
    expect(fast.flush()!.dx, greaterThan(slow.flush()!.dx));
  });

  test('acceleration is monotonic in speed', () {
    var previous = 0.0;
    for (final ms in [200, 100, 50, 20, 10, 5, 2, 1]) {
      final m = MotionAccumulator()..add(5, 0, Duration(milliseconds: ms));
      final dx = m.flush()!.dx;
      expect(dx, greaterThanOrEqualTo(previous));
      previous = dx;
    }
  });

  test('several adds are summed until flush', () {
    final m = MotionAccumulator()
      ..add(1, 0, const Duration(milliseconds: 100))
      ..add(1, 1, const Duration(milliseconds: 100));
    final msg = m.flush()!;
    expect(msg.dx, closeTo(2, 1e-9));
    expect(msg.dy, closeTo(1, 1e-9));
  });

  test('zero duration does not divide by zero', () {
    final m = MotionAccumulator()..add(2, 0, Duration.zero);
    expect(m.flush()!.dx.isFinite, isTrue);
  });
}
