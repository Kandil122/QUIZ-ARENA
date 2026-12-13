import 'dart:async';

import 'package:sqflite_sqlcipher/sqlite_api.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/models/pending_score.dart';
import '../../domain/repositories/pending_score_queue.dart';
import '../local/app_database.dart';
import '../local/daos/storage_guard.dart';
import 'pending_uploader.dart';

/// [PendingScoreQueue] on the `pending_scores` table (C-11, #44 and #114).
/// Owner: Member C.
///
/// One queue carries both kinds (scores and challenge attempts). Rows are
/// uploaded oldest first by [uploader], which must be idempotent on
/// `scoreId`, so a row sent twice after a lost connection is still counted
/// once on the server. `attempts` counts every try per row.
///
/// [MatchRepositoryImpl.saveMatch] writes its pending score straight into
/// the table in the match transaction; it calls [refreshCount] afterwards
/// (through its `onPendingScoreSaved` hook) so the Home badge updates.
class PendingScoreQueueImpl implements PendingScoreQueue {
  PendingScoreQueueImpl(
    this._db, {
    required this._uploader,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AppDatabase _db;
  final PendingUploader _uploader;
  final DateTime Function() _clock;

  final StreamController<int> _count = StreamController<int>.broadcast();
  Future<int>? _runningFlush;

  static const String _table = 'pending_scores';
  static const String _waiting = "status IN ('pending', 'failed')";

  @override
  Future<void> enqueue(PendingScore score) async {
    await _run((db) {
      final row = score.toMap();
      // DO NOTHING only on a scoreId clash; a CHECK failure still throws.
      return db.rawInsert(
        'INSERT INTO $_table (${row.keys.join(', ')}) '
        'VALUES (${List.filled(row.length, '?').join(', ')}) '
        'ON CONFLICT(score_id) DO NOTHING',
        row.values.toList(),
      );
    });
    await refreshCount();
  }

  @override
  Future<List<PendingScore>> pending() => _run((db) async {
    final rows = await db.query(
      _table,
      where: _waiting,
      orderBy: 'created_at, id',
    );
    return rows.map(PendingScore.fromMap).toList();
  });

  @override
  Future<void> markUploaded(String scoreId) async {
    await _run(
      (db) => db.update(
        _table,
        <String, Object?>{
          'status': PendingScoreStatus.uploaded.name,
          'last_error': null,
        },
        where: 'score_id = ? AND $_waiting',
        whereArgs: <Object?>[scoreId],
      ),
    );
    await refreshCount();
  }

  /// Uploads the waiting rows in order. Only one flush runs at a time: a
  /// call while one is running gets that flush's result.
  @override
  Future<int> flush() => _runningFlush ??= _flush().whenComplete(() {
    _runningFlush = null;
  });

  Future<int> _flush() async {
    var uploaded = 0;
    try {
      for (final item in await pending()) {
        final tried = item.copyWith(
          attempts: item.attempts + 1,
          lastAttemptAt: _clock(),
        );
        // Count the try before sending, so a crash mid-upload still shows.
        await _update(item.scoreId, <String, Object?>{
          'attempts': tried.attempts,
          'last_attempt_at': tried.lastAttemptAt!.millisecondsSinceEpoch,
        });
        try {
          await _uploader(tried);
        } on Object catch (error) {
          final message = AppException.fromError(error).message;
          switch (classifyUploadFailure(tried, error)) {
            case UploadFailure.retryLater:
              await _markFailed(item.scoreId, message);
              return uploaded;
            case UploadFailure.skip:
              await _markFailed(item.scoreId, message);
              continue;
            case UploadFailure.rejected:
              await _update(item.scoreId, <String, Object?>{
                'status': PendingScoreStatus.uploaded.name,
                'last_error': 'Rejected: $message',
              });
              continue;
          }
        }
        await _update(item.scoreId, <String, Object?>{
          'status': PendingScoreStatus.uploaded.name,
          'last_error': null,
        });
        uploaded++;
      }
      return uploaded;
    } finally {
      await refreshCount();
    }
  }

  @override
  Stream<int> watchPendingCount() async* {
    yield await _pendingCount();
    yield* _count.stream;
  }

  /// Reads the waiting count again and emits it to [watchPendingCount].
  Future<void> refreshCount() async {
    if (_count.isClosed) return;
    final count = await _pendingCount();
    if (!_count.isClosed) _count.add(count);
  }

  /// Closes the count stream. Called by the provider on dispose.
  Future<void> dispose() => _count.close();

  Future<int> _pendingCount() => _run((db) async {
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS n FROM $_table WHERE $_waiting',
    );
    return rows.single['n']! as int;
  });

  Future<void> _markFailed(String scoreId, String message) =>
      _update(scoreId, <String, Object?>{
        'status': PendingScoreStatus.failed.name,
        'last_error': message,
      });

  Future<void> _update(String scoreId, Map<String, Object?> values) => _run(
    (db) => db.update(
      _table,
      values,
      where: 'score_id = ?',
      whereArgs: <Object?>[scoreId],
    ),
  );

  Future<T> _run<T>(Future<T> Function(Database db) body) =>
      _db.run((db) => guardStorage(() => body(db)));
}
