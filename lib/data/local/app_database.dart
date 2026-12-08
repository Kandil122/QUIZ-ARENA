import 'package:path/path.dart' as p;
import 'package:sqflite_sqlcipher/sqflite.dart' as cipher;
import 'package:sqflite_sqlcipher/sqlite_api.dart';

import 'migrations/migration_v1.dart';

/// Owner: Member C. Opens the local SQLite database and creates the schema
/// from docs/database/schema.md (C-05, #38).
///
/// * Foreign keys are switched on for every connection in `onConfigure`.
/// * [version] is stored in `PRAGMA user_version`; `onCreate` runs every
///   migration on a fresh install and `onUpgrade` runs only the missing ones.
/// * Encryption comes in C-10: pass a [password] (SQLCipher key) then.
///
/// The app opens [AppDatabase.instance] once at startup; DAOs (C-06, C-07)
/// take the [Database] from [database]. Tests inject the in-memory
/// `databaseFactoryFfi` from `sqflite_common_ffi`.
class AppDatabase {
  AppDatabase({this.factory, this.path, this.password});

  /// The database the app uses at runtime.
  static final AppDatabase instance = AppDatabase();

  static const String fileName = 'quiz_arena.db';

  /// Current schema version (`PRAGMA user_version`).
  static const int version = 1;

  /// Statements for each schema version, run in order. To change the schema
  /// later, bump [version] and add `version: migrationVn` here.
  static const Map<int, List<String>> migrations = <int, List<String>>{
    1: migrationV1,
  };

  /// The 8 tables created by migration v1.
  static const List<String> tableNames = <String>[
    'players',
    'categories',
    'cached_questions',
    'question_packs',
    'pack_questions',
    'matches',
    'match_answers',
    'pending_scores',
  ];

  /// Factory override for tests; null uses the SQLCipher plugin.
  final DatabaseFactory? factory;

  /// File path override; null uses [fileName] in the databases folder
  /// (or an in-memory database when [factory] is given).
  final String? path;

  /// SQLCipher key, set from C-10 on. Null keeps the file unencrypted.
  final String? password;

  Future<Database>? _opening;

  /// Opens the database on first use and returns the same connection after.
  Future<Database> get database => _opening ??= _open();

  /// Closes the connection; the next [database] call opens it again.
  Future<void> close() async {
    final opening = _opening;
    _opening = null;
    if (opening != null) {
      await (await opening).close();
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
    return cipher.openDatabase(
      filePath,
      version: version,
      password: password,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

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
