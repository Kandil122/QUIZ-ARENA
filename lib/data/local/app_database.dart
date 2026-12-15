import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_sqlcipher/sqflite.dart' as cipher;
import 'package:sqflite_sqlcipher/sqlite_api.dart';

import 'db_key_store.dart';
import 'migrations/migration_v1.dart';
import 'migrations/migration_v2.dart';
import 'migrations/migration_v3.dart';
import 'migrations/migration_v4.dart';

/// Owner: Member C. Opens the local SQLite database and creates the schema
/// from docs/database/schema.md (C-05, #38), encrypted with SQLCipher
/// (C-10, #43).
///
/// * Foreign keys are switched on for every connection in `onConfigure`.
/// * [version] is stored in `PRAGMA user_version`; `onCreate` runs every
///   migration on a fresh install and `onUpgrade` runs only the missing ones.
/// * Encryption: the app opens the file with SQLCipher and the key from
///   [DbKeyStore] (random 32 bytes in secure storage). A plaintext file left
///   by a build before C-10 is converted with `sqlcipher_export` once.
/// * Lifecycle: `DatabaseLifecycleObserver` calls [closeWhenIdle] when the
///   app goes to the background, so the connection and its decrypted page
///   cache are gone while the app is inactive. The next [run] or
///   [database] call opens it again.
///
/// Repositories should use [run], which keeps the connection open until
/// their work is done. Tests inject the in-memory `databaseFactoryFfi` from
/// `sqflite_common_ffi` (no encryption there).
class AppDatabase {
  AppDatabase({this.factory, this.path, this.password, this._keyStore});

  /// The database the app uses at runtime: encrypted with the stored key.
  static final AppDatabase instance = AppDatabase(keyStore: DbKeyStore());

  static const String fileName = 'quiz_arena.db';

  /// Current schema version (`PRAGMA user_version`).
  static const int version = 4;

  /// Statements for each schema version, run in order. To change the schema
  /// later, bump [version] and add `version: migrationVn` here.
  static const Map<int, List<String>> migrations = <int, List<String>>{
    1: migrationV1,
    2: migrationV2,
    3: migrationV3,
    4: migrationV4,
  };

  /// The tables: 8 from migration v1 (v2 adds columns, v3 an index) and
  /// `daily_challenges` from v4.
  static const List<String> tableNames = <String>[
    'players',
    'categories',
    'cached_questions',
    'question_packs',
    'pack_questions',
    'matches',
    'match_answers',
    'pending_scores',
    'daily_challenges',
  ];

  /// Factory override for tests; null uses the SQLCipher plugin.
  final DatabaseFactory? factory;

  /// File path override; null uses [fileName] in the databases folder
  /// (or an in-memory database when [factory] is given).
  final String? path;

  /// Fixed SQLCipher key. Null reads it from the key store.
  final String? password;

  final DbKeyStore? _keyStore;

  Future<Database>? _opening;
  Future<void>? _closing;
  int _active = 0;
  Completer<void>? _idle;

  /// Whether a connection is open or being opened.
  bool get isOpen => _opening != null;

  /// Opens the database on first use and returns the same connection after.
  /// Prefer [run] in repositories, so a background close waits for them.
  Future<Database> get database => _opening ??= _openAfterClose();

  /// Runs [body] with the open database. While any [run] is in progress,
  /// [closeWhenIdle] waits, so a save is never cut off by the app going to
  /// the background.
  Future<T> run<T>(Future<T> Function(Database db) body) async {
    _active++;
    try {
      return await body(await database);
    } finally {
      _active--;
      if (_active == 0) {
        _idle?.complete();
        _idle = null;
      }
    }
  }

  /// Closes the connection once every [run] in progress has finished.
  /// The next [run] or [database] call opens it again.
  Future<void> closeWhenIdle() async {
    while (_active > 0) {
      await (_idle ??= Completer<void>()).future;
    }
    await close();
  }

  /// Closes the connection now; the next [database] call opens it again.
  Future<void> close() {
    final opening = _opening;
    _opening = null;
    if (opening == null) return _closing ?? Future<void>.value();
    final closing = () async {
      try {
        await (await opening).close();
      } on Object {
        // Opening had failed; there is nothing to close.
      }
    }();
    _closing = closing;
    return closing.whenComplete(() {
      if (identical(_closing, closing)) _closing = null;
    });
  }

  /// Waits for a close in progress, so a reopen never gets the connection
  /// that is being closed.
  Future<Database> _openAfterClose() async {
    final closing = _closing;
    if (closing != null) await closing;
    try {
      return await _open();
    } on Object {
      _opening = null;
      rethrow;
    }
  }

  Future<Database> _open() async {
    final factory = this.factory;
    if (factory != null) {
      return factory.openDatabase(
        path ?? inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: version,
          onConfigure: _onConfigure,
          onCreate: _onCreate,
          onUpgrade: _onUpgrade,
        ),
      );
    }
    final filePath = path ?? p.join(await cipher.getDatabasesPath(), fileName);
    final key = password ?? await _keyStore?.readOrCreate();
    if (key != null && await isPlaintextDatabase(filePath)) {
      await _encryptPlaintextFile(filePath, key);
    }
    return cipher.openDatabase(
      filePath,
      version: version,
      password: key,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  /// Whether [filePath] is an unencrypted SQLite file: plaintext files start
  /// with the 16-byte header "SQLite format 3\0", SQLCipher files with
  /// random bytes.
  static Future<bool> isPlaintextDatabase(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) return false;
    final handle = await file.open();
    try {
      final header = await handle.read(_plainHeader.length);
      return listEquals(header, _plainHeader);
    } finally {
      await handle.close();
    }
  }

  static final List<int> _plainHeader = 'SQLite format 3\u0000'.codeUnits;

  /// Converts a plaintext database from a build before C-10 into an
  /// encrypted one with `sqlcipher_export`, keeping its data. If that fails
  /// the plaintext file is removed so no unencrypted copy stays on disk.
  static Future<void> _encryptPlaintextFile(String filePath, String key) async {
    final tmpPath = '$filePath.encrypting';
    await _deleteIfExists(tmpPath);
    try {
      final plain = await cipher.openDatabase(filePath, singleInstance: false);
      try {
        final userVersion = await plain.getVersion();
        await plain.execute(
          "ATTACH DATABASE '${_sqlString(tmpPath)}' AS encrypted "
          "KEY '${_sqlString(key)}'",
        );
        await plain.rawQuery("SELECT sqlcipher_export('encrypted')");
        await plain.execute('PRAGMA encrypted.user_version = $userVersion');
        await plain.execute('DETACH DATABASE encrypted');
      } finally {
        await plain.close();
      }
      await _deletePlaintext(filePath);
      await File(tmpPath).rename(filePath);
    } on Object {
      // Never log the key or the error text (it can contain the statement).
      debugPrint('Local database could not be encrypted; starting fresh.');
      await _deleteIfExists(tmpPath);
      await _deletePlaintext(filePath);
    }
  }

  static Future<void> _deletePlaintext(String filePath) async {
    for (final suffix in <String>['', '-journal', '-wal', '-shm']) {
      await _deleteIfExists('$filePath$suffix');
    }
  }

  static Future<void> _deleteIfExists(String filePath) async {
    final file = File(filePath);
    if (await file.exists()) await file.delete();
  }

  static String _sqlString(String value) => value.replaceAll("'", "''");

  static Future<void> _onConfigure(Database db) =>
      db.execute('PRAGMA foreign_keys = ON');

  static Future<void> _onCreate(Database db, int newVersion) =>
      _migrate(db, from: 0, to: newVersion);

  static Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) =>
      _migrate(db, from: oldVersion, to: newVersion);

  /// Runs the statements of every version in (from, to]. sqflite wraps
  /// onCreate/onUpgrade in a transaction, so a failed migration leaves the
  /// database untouched.
  static Future<void> _migrate(
    Database db, {
    required int from,
    required int to,
  }) async {
    final batch = db.batch();
    for (var v = from + 1; v <= to; v++) {
      final statements = migrations[v];
      if (statements == null) {
        throw StateError('No migration registered for schema version $v');
      }
      statements.forEach(batch.execute);
    }
    await batch.commit(noResult: true);
  }
}
