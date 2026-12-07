import 'dart:async';

import '../../core/errors/app_exception.dart';
import '../../domain/models/pending_score.dart';
import '../../domain/repositories/pending_score_queue.dart';

/// Uploads one score. The real queue calls D's
/// `LeaderboardRepository.submitScore`.
typedef ScoreUploader = Future<void> Function(PendingScore score);

/// In-memory [PendingScoreQueue].
///
/// [uploader] defaults to one that always succeeds. Pass a failing one in
/// tests to simulate a lost connection.
class FakePendingScoreQueue implements PendingScoreQueue {
  FakePendingScoreQueue({
    List<PendingScore> initial = const <PendingScore>[],
    ScoreUploader? uploader,
    DateTime Function()? clock,
  }) : _uploader = uploader ?? _alwaysSucceeds,
       _clock = clock ?? DateTime.now {
    for (final score in initial) {
      _scores[score.scoreId] = score;
    }
  }

  final ScoreUploader _uploader;
  final DateTime Function() _clock;

  /// Keyed by scoreId, in the order they were queued.
  final Map<String, PendingScore> _scores = <String, PendingScore>{};
  final StreamController<int> _count = StreamController<int>.broadcast();
  Future<int>? _runningFlush;

  /// Every score in the queue, uploaded ones included. For tests.
  List<PendingScore> get all => List<PendingScore>.unmodifiable(_scores.values);

  static Future<void> _alwaysSucceeds(PendingScore score) async {}

  @override
  Future<void> enqueue(PendingScore score) async {
    if (_scores.containsKey(score.scoreId)) return;
    _scores[score.scoreId] = score;
    _emitCount();
  }

  @override
  Future<List<PendingScore>> pending() async {
    final waiting = _scores.values.where((s) => !s.isUploaded).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return waiting;
  }

  @override
  Future<void> markUploaded(String scoreId) async {
    final score = _scores[scoreId];
    if (score == null || score.isUploaded) return;
    _scores[scoreId] = score.copyWith(
      status: PendingScoreStatus.uploaded,
      clearLastError: true,
    );
    _emitCount();
  }

  /// Runs one flush at a time; a second call while one is running gets the
  /// same result.
  @override
  Future<int> flush() => _runningFlush ??= _flush().whenComplete(() {
    _runningFlush = null;
  });

  Future<int> _flush() async {
    var uploaded = 0;
    for (final score in await pending()) {
      final tried = score.copyWith(
        attempts: score.attempts + 1,
        lastAttemptAt: _clock(),
      );
      _scores[score.scoreId] = tried;
      try {
        await _uploader(tried);
      } on Object catch (error) {
        _scores[score.scoreId] = tried.copyWith(
          status: PendingScoreStatus.failed,
          lastError: AppException.fromError(error).message,
        );
        // Keep the order: later scores wait for the next flush.
        break;
      }
      await markUploaded(score.scoreId);
      uploaded++;
    }
    return uploaded;
  }

  @override
  Stream<int> watchPendingCount() async* {
    yield _pendingCount;
    yield* _count.stream;
  }

  /// Closes the count stream. Called by the provider on dispose.
  Future<void> dispose() => _count.close();

  int get _pendingCount => _scores.values.where((s) => !s.isUploaded).length;

  void _emitCount() {
    if (!_count.isClosed) _count.add(_pendingCount);
  }
}
