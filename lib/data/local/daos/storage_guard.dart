import 'package:sqflite_sqlcipher/sqlite_api.dart';

import '../../../core/errors/app_exception.dart';

/// Runs a DAO call and turns SQLite errors into [AppException]s, so callers
/// only ever see those from the local data layer:
/// a UNIQUE or PRIMARY KEY clash becomes [Conflict], anything else
/// [Storage].
Future<T> guardStorage<T>(Future<T> Function() body) async {
  try {
    return await body();
  } on AppException {
    rethrow;
  } on DatabaseException catch (error) {
    if (error.isUniqueConstraintError()) {
      throw Conflict('This item is already saved: $error');
    }
    throw Storage('Local data could not be accessed: $error');
  }
}

/// Runs [body] in a transaction. When [executor] already is a transaction
/// (a repository grouping several DAO calls), [body] simply joins it.
Future<T> inTransaction<T>(
  DatabaseExecutor executor,
  Future<T> Function(DatabaseExecutor txn) body,
) {
  if (executor is Database) {
    return executor.transaction(body);
  }
  return body(executor);
}
