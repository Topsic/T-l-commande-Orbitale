import 'package:flutter_test/flutter_test.dart';
import 'package:orbitale/touchpad/gesture_interpreter.dart';
import 'package:orbitale/touchpad/motion_accumulator.dart';

Duration ms(int v) => Duration(milliseconds: v);

({GestureInterpreter g, List<Map<String, Object?>> out, MotionAccumulator m})
make({bool natural = false}) {
  final out = <Map<String, Object?>>[];
  final m = MotionAccumulator();
  final g = GestureInterpreter(
    emit: (msg) => out.add(msg.toJson()),
    motion: m,
    naturalScroll: natural,
  );
  return (g: g, out: out, m: m);
}

Map<String, Object?> btn(String b, String a) => {'t': 'b', 'btn': b, 'a': a};

void main() {
  test('single_tap_emits_left_click', () {
    final t = make();
    t.g.pointerDown(1, const Offset(100, 100), ms(0));
    t.g.pointerUp(1, const Offset(102, 101), ms(80));
    expect(t.out, [btn('left', 'click')]);
  });

  test('slow_press_is_not_tap', () {
    final t = make();
    t.g.pointerDown(1, const Offset(100, 100), ms(0));
    t.g.pointerUp(1, const Offset(100, 100), ms(400));
    expect(t.out, isEmpty);
  });

  test('moving finger is not a tap and feeds the accumulator', () {
    final t = make();
    t.g.pointerDown(1, const Offset(100, 100), ms(0));
    t.g.pointerMove(1, const Offset(130, 110), ms(50));
    t.g.pointerUp(1, const Offset(130, 110), ms(60));
    expect(t.out, isEmpty);
    final move = t.m.flush()!;
    expect(move.dx, greaterThan(0));
    expect(move.dy, greaterThan(0));
  });

  test('two_finger_tap_emits_right_click', () {
    final t = make();
    t.g.pointerDown(1, const Offset(100, 100), ms(0));
    t.g.pointerDown(2, const Offset(160, 100), ms(20));
    t.g.pointerUp(1, const Offset(100, 100), ms(90));
    t.g.pointerUp(2, const Offset(160, 100), ms(100));
    expect(t.out, [btn('right', 'click')]);
    expect(t.m.flush(), isNull);
  });

  test('two_finger_drag_emits_scroll', () {
    final t = make();
    t.g.pointerDown(1, const Offset(100, 100), ms(0));
    t.g.pointerDown(2, const Offset(160, 100), ms(10));
    t.g.pointerMove(1, const Offset(100, 140), ms(50));
    t.g.pointerMove(2, const Offset(160, 140), ms(50));
    t.g.pointerUp(1, const Offset(100, 140), ms(300));
    t.g.pointerUp(2, const Offset(160, 140), ms(300));
    final scrolls = t.out.where((m) => m['t'] == 's').toList();
    expect(scrolls, isNotEmpty);
    final dy = scrolls.fold<double>(0, (s, m) => s + (m['dy']! as num));
    expect(dy, greaterThan(0));
    expect(t.out.where((m) => m['t'] == 'b'), isEmpty);
    expect(t.m.flush(), isNull);
  });

  test('natural_scroll_inverts', () {
    final t = make(natural: true);
    t.g.pointerDown(1, const Offset(100, 100), ms(0));
    t.g.pointerDown(2, const Offset(160, 100), ms(10));
    t.g.pointerMove(1, const Offset(100, 140), ms(50));
    t.g.pointerMove(2, const Offset(160, 140), ms(50));
    final dy = t.out
        .where((m) => m['t'] == 's')
        .fold<double>(0, (s, m) => s + (m['dy']! as num));
    expect(dy, lessThan(0));
  });

  test('tap_and_hold_drags', () {
    final t = make();
    t.g.pointerDown(1, const Offset(100, 100), ms(0));
    t.g.pointerUp(1, const Offset(100, 100), ms(80));
    expect(t.out, [btn('left', 'click')]);
    t.out.clear();
    // Second appui dans les 300 ms : le clic devient un glisser.
    t.g.pointerDown(1, const Offset(100, 100), ms(250));
    t.g.pointerMove(1, const Offset(150, 100), ms(300));
    t.g.pointerUp(1, const Offset(150, 100), ms(400));
    expect(t.out, [btn('left', 'down'), btn('left', 'up')]);
    expect(t.m.flush()!.dx, greaterThan(0));
  });

  test('second tap after the window is a plain click', () {
    final t = make();
    t.g.pointerDown(1, const Offset(100, 100), ms(0));
    t.g.pointerUp(1, const Offset(100, 100), ms(80));
    t.g.pointerDown(1, const Offset(100, 100), ms(600));
    t.g.pointerUp(1, const Offset(100, 100), ms(650));
    expect(t.out, [btn('left', 'click'), btn('left', 'click')]);
  });

  test('cancel_during_drag_releases_button', () {
    final t = make();
    t.g.pointerDown(1, const Offset(100, 100), ms(0));
    t.g.pointerUp(1, const Offset(100, 100), ms(80));
    t.g.pointerDown(1, const Offset(100, 100), ms(200));
    t.g.pointerMove(1, const Offset(140, 100), ms(250));
    t.out.clear();
    t.g.cancel();
    expect(t.out, [btn('left', 'up')]);
    t.g.cancel();
    expect(t.out, hasLength(1));
  });
}
