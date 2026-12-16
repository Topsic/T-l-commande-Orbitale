import 'package:flutter_test/flutter_test.dart';
import 'package:orbitale/storage/device_identity.dart';
import 'package:orbitale/storage/known_pcs_store.dart';

KnownPc pc(String id, {String name = 'Bureau', DateTime? at}) => KnownPc(
  pcId: id,
  name: name,
  hosts: const ['192.168.1.20'],
  port: 47800,
  fingerprint: 'ab' * 32,
  deviceKey: 'key-$id',
  lastConnected: at ?? DateTime.utc(2026, 12, 16),
);

void main() {
  late MemoryKv kv;
  late KnownPcsStore store;

  setUp(() {
    kv = MemoryKv();
    store = KnownPcsStore(kv);
  });

  test('upsert_then_list', () async {
    await store.upsert(pc('a'));
    final list = await store.list();
    expect(list, hasLength(1));
    expect(list.single.deviceKey, 'key-a');
    expect(list.single.hosts, ['192.168.1.20']);
  });

  test('upsert_same_pcId_replaces', () async {
    await store.upsert(pc('a'));
    await store.upsert(pc('a', name: 'Salon'));
    final list = await store.list();
    expect(list.map((p) => p.name), ['Salon']);
  });

  test('remove', () async {
    await store.upsert(pc('a'));
    await store.upsert(pc('b'));
    await store.remove('a');
    expect((await store.list()).map((p) => p.pcId), ['b']);
  });

  test('list_sorted_by_last_connected', () async {
    await store.upsert(pc('old', at: DateTime.utc(2026, 1, 1)));
    await store.upsert(pc('new', at: DateTime.utc(2026, 6, 1)));
    await store.upsert(pc('mid', at: DateTime.utc(2026, 3, 1)));
    expect((await store.list()).map((p) => p.pcId), ['new', 'mid', 'old']);
  });

  test('survives a new store on the same storage', () async {
    await store.upsert(pc('a'));
    expect(await KnownPcsStore(kv).list(), hasLength(1));
  });

  test('corrupt storage reads as empty', () async {
    await kv.write('known_pcs', '{pas du json');
    expect(await store.list(), isEmpty);
  });

  test('device_id_stable_across_calls', () async {
    final a = await DeviceIdentity.deviceId(kv);
    final b = await DeviceIdentity.deviceId(kv);
    expect(a, b);
    expect(
      a,
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ),
      ),
    );
  });
}
