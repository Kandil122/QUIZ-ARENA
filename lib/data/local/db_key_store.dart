import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Owner: Member C (C-10, #43). Creates and keeps the SQLCipher key.
///
/// On first launch a random 32-byte key is made with [Random.secure] and
/// saved in `flutter_secure_storage` (Android Keystore / iOS Keychain).
/// Every later launch reads the same key back.
///
/// The key is never logged, printed or committed: it only lives in secure
/// storage and in memory while the database is opened. [toString] does not
/// include it.
class DbKeyStore {
  DbKeyStore({FlutterSecureStorage? storage, Random? random})
    : _storage = storage ?? const FlutterSecureStorage(),
      _random = random ?? Random.secure();

  /// Secure storage entry that holds the key.
  static const String storageKey = 'quiz_arena_db_key_v1';

  /// Key length in bytes (256 bits).
  static const int keyBytes = 32;

  final FlutterSecureStorage _storage;
  final Random _random;
  Future<String>? _key;

  /// The database key as 64 hex characters, created and saved on first use.
  /// Concurrent callers share one read, so two keys are never created.
  Future<String> readOrCreate() =>
      _key ??= _readOrCreate().catchError((Object error) {
        // Let the next call try again instead of caching the failure.
        _key = null;
        throw error;
      });

  Future<String> _readOrCreate() async {
    final existing = await _storage.read(key: storageKey);
    if (existing != null && _isValid(existing)) return existing;

    final created = _generate();
    await _storage.write(key: storageKey, value: created);
    return created;
  }

  String _generate() {
    final buffer = StringBuffer();
    for (var i = 0; i < keyBytes; i++) {
      buffer.write(_random.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  static bool _isValid(String key) =>
      key.length == keyBytes * 2 && RegExp(r'^[0-9a-f]+$').hasMatch(key);

  @override
  String toString() => 'DbKeyStore($storageKey)';
}
