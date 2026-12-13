import 'package:sqflite_sqlcipher/sqlite_api.dart';

import '../../../core/errors/app_exception.dart';

/// Runs a DAO call and turns SQLite errors into a [Storage] exception, so
/// callers only ever see [AppException]s from the local data layer.
Future<T> guardStorage<T>(Future<T> Function() body) async {
  try {
    return await body();
  } on AppException {
    rethrow;
  } on DatabaseException catch (error) {
    throw Storage('Local data could not be accessed: $error');
  }
}
