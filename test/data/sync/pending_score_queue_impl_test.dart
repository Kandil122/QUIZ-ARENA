import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/local/app_database.dart';
import 'package:quiz_arena/data/sync/pending_score_queue_impl.dart';
import 'package:quiz_arena/domain/models/game_mode.dart';
import 'package:quiz_arena/domain/models/game_result.dart';
import 'package:quiz_arena/domain/models/pending_score.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final _t0 = DateTime.utc(2026, 12, 13, 10);
final _now = DateTime.utc(2026, 12, 13, 12);

PendingScore score(String id, int minute, {int points = 10}) => PendingScore(
  scoreId: id,
  uid: 'u1',
  nickname: 'Moaz',
  mode: GameMode.solo,
  points: points,
  correct: 1,
  total: 1,
  weekId: '2026-W50',
  createdAt: _t0.add(Duration(minutes: minute)),
);

PendingScore attempt(String id, int minute) => PendingScore.challengeAttempt(
  attemptId: id,
  challengeId: 'ch-$id',
  weekId: '2026-W50',
  result: GameResult(
    uid: 'u1',
    nickname: 'Moaz',
    points: 30,
    correct: 3,
    total: 5,
    timeTakenMs: 9000,
    completedAt: _t0.add(Duration(minutes: minute)),
  ),
);

void main() {
  sqfliteFfiInit();

  late AppDatabase appDatabase;
  late List<String> sent;
  late Future<void> Function(PendingScore item) upload;
  late PendingScoreQueueImpl queue;

  setUp(() async {
    appDatabase = AppDatabase(factory: databaseFactoryFfi);
    await (await appDatabase.database).insert('players', {
      'id': 'u1',
      'nickname': 'Moaz',
      'created_at': 0,
    });
    sent = <String>[];
    upload = (item) async => sent.add(item.scoreId);
    queue = PendingScoreQueueImpl(
      appDatabase,
      uploader: (item) => upload(item),
      clock: () => _now,
    );
  });

  tearDown(() async {
    await queue.dispose();
    await appDatabase.close();
  });

  test('enqueue stores both kinds and a repeated scoreId once', () async {
    await queue.enqueue(score('s1', 1));
    await queue.enqueue(score('s1', 1, points: 99));
    await queue.enqueue(attempt('a1', 2));

    final waiting = await queue.pending();
    expect(waiting.map((s) => s.scoreId), ['s1', 'a1']);
    expect(waiting.first.points, 10);
    expect(waiting.last.kind, PendingScoreKind.challengeAttempt);
    expect(waiting.last.challengeId, 'ch-a1');
  });

  test('pending is oldest first and leaves uploaded rows out', () async {
    await queue.enqueue(score('late', 5));
    await queue.enqueue(score('early', 1));
    await queue.markUploaded('late');
    await queue.markUploaded('unknown');

    expect((await queue.pending()).map((s) => s.scoreId), ['early']);
  });

  test('flush uploads in order and counts attempts per row', () async {
    await queue.enqueue(score('s2', 2));
    await queue.enqueue(attempt('a1', 1));

    expect(await queue.flush(), 2);
    expect(sent, ['a1', 's2']);
    expect(await queue.pending(), isEmpty);
    expect(await queue.flush(), 0);

    final rows = await (await appDatabase.database).query(
      'pending_scores',
      orderBy: 'score_id',
    );
    expect(rows.map((r) => r['status']), ['uploaded', 'uploaded']);
    expect(rows.map((r) => r['attempts']), [1, 1]);
    expect(rows.first['last_attempt_at'], _now.millisecondsSinceEpoch);
  });

  test('a lost connection stops the flush and keeps the order', () async {
    await queue.enqueue(score('s1', 1));
    await queue.enqueue(score('s2', 2));
    upload = (_) async => throw const Network();

    expect(await queue.flush(), 0);
    final waiting = await queue.pending();
    expect(waiting.first.status, PendingScoreStatus.failed);
    expect(waiting.first.attempts, 1);
    expect(waiting.first.lastError, const Network().message);
    expect(waiting.last.attempts, 0, reason: 'later rows wait their turn');
  });

  test('an error about one row skips it and goes on', () async {
    await queue.enqueue(score('s1', 1));
    await queue.enqueue(score('s2', 2));
    upload = (item) async {
      if (item.scoreId == 's1') throw const NoResults('No profile.');
      sent.add(item.scoreId);
    };

    expect(await queue.flush(), 1);
    expect(sent, ['s2']);
    final left = (await queue.pending()).single;
    expect(left.scoreId, 's1');
    expect(left.status, PendingScoreStatus.failed);
  });

  test('an attempt the server refuses for good is settled', () async {
    await queue.enqueue(attempt('a1', 1));
    await queue.enqueue(score('s1', 2));
    upload = (item) async {
      if (item.kind == PendingScoreKind.challengeAttempt) {
        throw const Conflict('You have already played this challenge.');
      }
      sent.add(item.scoreId);
    };

    expect(await queue.flush(), 1);
    expect(await queue.pending(), isEmpty);
    final row = (await (await appDatabase.database).query(
      'pending_scores',
      where: 'score_id = ?',
      whereArgs: ['a1'],
    )).single;
    expect(row['status'], 'uploaded');
    expect(row['last_error'], startsWith('Rejected:'));
  });

  test('two flushes at the same time upload once', () async {
    await queue.enqueue(score('s1', 1));

    final results = await Future.wait([queue.flush(), queue.flush()]);

    expect(results, [1, 1]);
    expect(sent, ['s1']);
  });

  test('watchPendingCount emits the count, then every change', () async {
    await queue.enqueue(score('s1', 1));

    final counts = queue.watchPendingCount().take(4).toList();
    await Future<void>.delayed(Duration.zero);
    await queue.enqueue(attempt('a1', 2));
    await queue.markUploaded('s1');
    await queue.flush();

    expect(await counts, [1, 2, 1, 0]);
  });

  test('refreshCount picks up rows written by saveMatch', () async {
    final counts = queue.watchPendingCount().take(2).toList();
    await Future<void>.delayed(Duration.zero);
    // MatchRepositoryImpl inserts the row itself, inside its transaction.
    await (await appDatabase.database).insert(
      'pending_scores',
      score('s1', 1).toMap(),
    );
    await queue.refreshCount();

    expect(await counts, [0, 1]);
  });
}
