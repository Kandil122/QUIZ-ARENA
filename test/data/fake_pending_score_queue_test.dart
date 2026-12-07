import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/repositories/fake_local_data.dart';
import 'package:quiz_arena/data/repositories/fake_pending_score_queue.dart';
import 'package:quiz_arena/domain/models/game_mode.dart';
import 'package:quiz_arena/domain/models/pending_score.dart';

PendingScore _score(String id, int minute) => PendingScore(
  scoreId: id,
  uid: fakeLocalPlayerId,
  nickname: 'QuizMaster',
  mode: GameMode.solo,
  points: 10,
  correct: 1,
  total: 5,
  weekId: '2026-W50',
  createdAt: DateTime.utc(2026, 12, 7, 12, minute),
);

void main() {
  final now = DateTime.utc(2026, 12, 7, 13);

  test('enqueue ignores a scoreId that is already queued', () async {
    final queue = FakePendingScoreQueue();
    addTearDown(queue.dispose);

    await queue.enqueue(_score('a', 1));
    await queue.enqueue(_score('a', 1));

    expect(await queue.pending(), hasLength(1));
  });

  test('pending is oldest first and skips uploaded scores', () async {
    final queue = FakePendingScoreQueue(
      initial: [_score('late', 9), _score('early', 1), _score('mid', 5)],
    );
    addTearDown(queue.dispose);

    await queue.markUploaded('mid');
    await queue.markUploaded('unknown');

    expect((await queue.pending()).map((s) => s.scoreId), ['early', 'late']);
  });

  test('flush uploads in order and counts attempts', () async {
    final uploaded = <String>[];
    final queue = FakePendingScoreQueue(
      initial: [_score('b', 2), _score('a', 1)],
      uploader: (score) async => uploaded.add(score.scoreId),
      clock: () => now,
    );
    addTearDown(queue.dispose);

    expect(await queue.flush(), 2);
    expect(uploaded, ['a', 'b']);
    expect(await queue.pending(), isEmpty);
    expect(queue.all.every((s) => s.attempts == 1), isTrue);
    expect(queue.all.first.lastAttemptAt, now);
    expect(await queue.flush(), 0);
  });

  test(
    'a lost connection keeps the score and a retry counts it once',
    () async {
      final remote = <String>{};
      var online = false;
      final queue = FakePendingScoreQueue(
        initial: [_score('a', 1), _score('b', 2)],
        uploader: (score) async {
          if (!online) throw const Network();
          remote.add(score.scoreId);
        },
        clock: () => now,
      );
      addTearDown(queue.dispose);

      expect(await queue.flush(), 0);
      final failed = (await queue.pending()).first;
      expect(failed.status, PendingScoreStatus.failed);
      expect(failed.lastError, const Network().message);
      expect(
        (await queue.pending()).last.attempts,
        0,
        reason: 'later scores wait to keep the order',
      );

      online = true;
      expect(await queue.flush(), 2);
      expect(await queue.flush(), 0);
      expect(remote, {'a', 'b'});
      expect(queue.all.first.attempts, 2);
      expect(queue.all.first.lastError, isNull);
    },
  );

  test('two flushes at the same time upload once', () async {
    var calls = 0;
    final queue = FakePendingScoreQueue(
      initial: [_score('a', 1)],
      uploader: (_) async => calls++,
    );
    addTearDown(queue.dispose);

    final results = await Future.wait([queue.flush(), queue.flush()]);

    expect(results, [1, 1]);
    expect(calls, 1);
  });

  test('watchPendingCount emits the current count, then changes', () async {
    final queue = FakePendingScoreQueue(initial: [_score('a', 1)]);

    final counts = queue.watchPendingCount().take(4).toList();
    await Future<void>.delayed(Duration.zero);
    await queue.enqueue(_score('b', 2));
    await queue.markUploaded('a');
    await queue.flush();

    expect(await counts, [1, 2, 1, 0]);
    await queue.dispose();
  });
}
