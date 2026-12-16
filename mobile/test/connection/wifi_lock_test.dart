import 'package:flutter_test/flutter_test.dart';
import 'package:orbitale/connection/connection_controller.dart';
import 'package:orbitale/connection/wifi_lock.dart';

class _FakeLock implements WifiLock {
  final calls = <String>[];

  @override
  Future<void> acquire() async => calls.add('acquire');

  @override
  Future<void> release() async => calls.add('release');
}

void main() {
  test('the lock is taken when the session starts', () {
    final lock = _FakeLock();
    syncWifiLock(const Connecting(), const Connected('PC'), lock);
    expect(lock.calls, ['acquire']);
  });

  test('the lock is released when the session ends, whatever the reason', () {
    for (final end in [const Idle(), const Failed('unreachable')]) {
      final lock = _FakeLock();
      syncWifiLock(const Connected('PC'), end, lock);
      expect(lock.calls, ['release'], reason: '$end');
    }
  });

  test('nothing happens between two states outside a session', () {
    final lock = _FakeLock();
    syncWifiLock(const Idle(), const Connecting(), lock);
    syncWifiLock(null, const Idle(), lock);
    expect(lock.calls, isEmpty);
  });
}
