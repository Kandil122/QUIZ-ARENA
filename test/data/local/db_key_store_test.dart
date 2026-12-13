import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/data/local/db_key_store.dart';

void main() {
  late Map<String, String> stored;

  setUp(() {
    stored = <String, String>{};
    FlutterSecureStorage.setMockInitialValues(stored);
  });

  Future<String?> readStored() =>
      const FlutterSecureStorage().read(key: DbKeyStore.storageKey);

  test('creates a random 32-byte key on first launch and saves it', () async {
    final key = await DbKeyStore().readOrCreate();

    expect(key, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(await readStored(), key);
  });

  test('returns the same key on later launches', () async {
    final first = await DbKeyStore().readOrCreate();
    // A new store is what the app gets after a restart.
    final second = await DbKeyStore().readOrCreate();

    expect(second, first);
  });

  test('concurrent first calls create only one key', () async {
    final store = DbKeyStore();

    final keys = await Future.wait(<Future<String>>[
      store.readOrCreate(),
      store.readOrCreate(),
      store.readOrCreate(),
    ]);

    expect(keys.toSet(), hasLength(1));
    expect(await readStored(), keys.first);
  });

  test('two installs get different keys', () async {
    final first = await DbKeyStore().readOrCreate();
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    final second = await DbKeyStore().readOrCreate();

    expect(second, isNot(first));
  });

  test('uses every byte value from the random source', () async {
    // A fixed sequence 0, 1, 2… shows each byte becomes 2 hex digits.
    var next = 0;
    final key = await DbKeyStore(random: _SequenceRandom(() => next++))
        .readOrCreate();

    expect(key.substring(0, 8), '00010203');
    expect(key, hasLength(64));
  });

  test('replaces a stored value that is not a valid key', () async {
    FlutterSecureStorage.setMockInitialValues(<String, String>{
      DbKeyStore.storageKey: 'not-a-key',
    });

    final key = await DbKeyStore().readOrCreate();

    expect(key, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(await readStored(), key);
  });

  test('toString never contains the key', () async {
    final store = DbKeyStore();
    final key = await store.readOrCreate();

    expect(store.toString(), isNot(contains(key)));
  });
}

class _SequenceRandom implements Random {
  _SequenceRandom(this._next);

  final int Function() _next;

  @override
  int nextInt(int max) => _next() % max;

  @override
  bool nextBool() => nextInt(2) == 1;

  @override
  double nextDouble() => nextInt(1 << 16) / (1 << 16);
}
