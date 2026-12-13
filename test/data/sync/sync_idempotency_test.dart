import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/local/app_database.dart';
import 'package:quiz_arena/data/remote/firebase/firestore_paths.dart';
import 'package:quiz_arena/data/repositories/challenge_repository_impl.dart';
import 'package:quiz_arena/data/repositories/leaderboard_repository_impl.dart';
import 'package:quiz_arena/data/sync/pending_score_queue_impl.dart';
import 'package:quiz_arena/data/sync/pending_uploader.dart';
import 'package:quiz_arena/data/sync/sync_service.dart';
import 'package:quiz_arena/domain/models/challenge.dart';
import 'package:quiz_arena/domain/models/game_mode.dart';
import 'package:quiz_arena/domain/models/game_result.dart';
import 'package:quiz_arena/domain/models/pending_score.dart';
import 'package:quiz_arena/domain/models/question_copy.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// C-11.3 (#116): a lost connection in the middle of a flush, simulated
/// around D's real Firestore repositories (on fake_cloud_firestore), the
/// real SQLite queue and the SyncService. Every score and attempt must be
/// counted exactly once.

final _played = DateTime.utc(2026, 12, 13, 10);

PendingScore score(String id, {int points = 40}) => PendingScore(
  scoreId: id,
  uid: 'u1',
  nickname: 'Moaz',
  mode: GameMode.solo,
  categoryId: 9,
  difficulty: 'easy',
  points: points,
  correct: 4,
  total: 5,
  weekId: '2026-W50',
  createdAt: _played,
);

GameResult result({int points = 80}) => GameResult(
  uid: 'u1',
  nickname: 'Moaz',
  points: points,
  correct: 4,
  total: 5,
  timeTakenMs: 21000,
  completedAt: _played,
);

/// When the "network" drops during an upload.
enum Drop { none, beforeSend, afterServerWrite }

void main() {
  sqfliteFfiInit();

  late FakeFirebaseFirestore firestore;
  late AppDatabase appDatabase;
  late RemotePendingUploader remote;
  late StreamController<bool> network;
  late PendingScoreQueueImpl queue;
  late SyncService sync;

  /// Drop mode per scoreId; cleared after it fires once.
  late Map<String, Drop> drops;
  late int serverCalls;

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    await firestore.doc(FirestorePaths.profile('u1')).set(<String, Object?>{
      'uid': 'u1',
      'nickname': 'Moaz',
      'totalPoints': 0,
      'gamesPlayed': 0,
      'totalCorrect': 0,
      'totalAnswered': 0,
    });
    await ChallengeRepositoryImpl(firestore).createChallenge(
      Challenge(
        challengeId: 'ch-1',
        fromUid: 'host',
        fromNickname: 'Host',
        toUid: 'u1',
        toNickname: 'Moaz',
        questions: const <QuestionCopy>[
          QuestionCopy(
            id: 'q1',
            text: 'Capital of Egypt?',
            options: <String>['Aswan', 'Cairo', 'Giza', 'Luxor'],
            correctIndex: 1,
            categoryName: 'Geography',
            difficulty: 'easy',
          ),
        ],
        fromResult: GameResult(
          uid: 'host',
          nickname: 'Host',
          points: 60,
          correct: 3,
          total: 5,
          timeTakenMs: 30000,
          completedAt: _played,
        ),
        createdAt: _played,
        categoryName: 'Geography',
        difficulty: 'easy',
      ),
    );

    appDatabase = AppDatabase(factory: databaseFactoryFfi);
    await (await appDatabase.database).insert('players', {
      'id': 'u1',
      'nickname': 'Moaz',
      'created_at': 0,
    });

    remote = RemotePendingUploader(
      leaderboards: LeaderboardRepositoryImpl(firestore),
      challenges: ChallengeRepositoryImpl(firestore),
    );
    drops = <String, Drop>{};
    serverCalls = 0;
    queue = PendingScoreQueueImpl(
      appDatabase,
      uploader: (item) async {
        final drop = drops.remove(item.scoreId) ?? Drop.none;
        if (drop == Drop.beforeSend) throw const Network();
        serverCalls++;
        await remote(item);
        // The write reached the server but the reply was lost.
        if (drop == Drop.afterServerWrite) throw const Network();
      },
    );
    network = StreamController<bool>.broadcast();
    sync = SyncService(queue: queue, connectivity: network.stream)..start();
  });

  tearDown(() async {
    await sync.dispose();
    await network.close();
    await queue.dispose();
    await appDatabase.close();
  });

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 20));

  Future<Map<String, Object?>> profile() async =>
      (await firestore.doc(FirestorePaths.profile('u1')).get()).data()!;

  Future<int> scoreDocs() async =>
      (await firestore.collection(FirestorePaths.scores).get()).docs.length;

  Future<Map<String, Object?>> row(String id) async =>
      (await (await appDatabase.database).query(
        'pending_scores',
        where: 'score_id = ?',
        whereArgs: [id],
      )).single;

  test('connection lost mid-flush after the server write: the retry '
      'counts the score once', () async {
    await queue.enqueue(score('s1', points: 40));
    await queue.enqueue(score('s2', points: 25));
    drops['s1'] = Drop.afterServerWrite;

    network.add(true);
    await settle();

    // s1 is on the server but the phone does not know; s2 waits.
    expect(await scoreDocs(), 1);
    expect((await row('s1'))['status'], 'failed');
    expect((await row('s2'))['attempts'], 0);

    network
      ..add(false)
      ..add(true);
    await settle();

    expect(await queue.pending(), isEmpty);
    expect(await scoreDocs(), 2);
    final p = await profile();
    expect(p['gamesPlayed'], 2);
    expect(p['totalPoints'], 65, reason: '40 + 25, s1 counted once');
    expect((await row('s1'))['attempts'], 2, reason: 'attempts per score');
    expect((await row('s2'))['attempts'], 1);
    expect(serverCalls, 3);
  });

  test('connection lost before the send: retried and counted once', () async {
    await queue.enqueue(score('s1'));
    drops['s1'] = Drop.beforeSend;

    network.add(true);
    await settle();
    expect(await scoreDocs(), 0);

    network
      ..add(false)
      ..add(true);
    await settle();

    expect(await scoreDocs(), 1);
    expect((await profile())['gamesPlayed'], 1);
  });

  test('the same scoreId sent many times is still counted once', () async {
    await queue.enqueue(score('s1'));
    network.add(true);
    await settle();

    // A second phone or a reinstall sends the same row again.
    await remote(score('s1'));
    await remote(score('s1'));

    expect(await scoreDocs(), 1);
    expect((await profile())['totalPoints'], 40);
  });

  test('challenge attempt finished offline: uploaded once on reconnect and '
      'counted as the first attempt', () async {
    network.add(false);
    await settle();
    await queue.enqueue(
      PendingScore.challengeAttempt(
        attemptId: 'att-1',
        challengeId: 'ch-1',
        result: result(),
        weekId: '2026-W50',
      ),
    );
    expect(await sync.onMatchSaved(), 0, reason: 'still offline');
    expect(serverCalls, 0);

    drops['att-1'] = Drop.afterServerWrite;
    network.add(true);
    await settle();
    expect((await row('att-1'))['status'], 'failed');

    network
      ..add(false)
      ..add(true);
    await settle();

    final attemptRow = await row('att-1');
    expect(attemptRow['status'], 'uploaded');
    expect(attemptRow['last_error'], isNull, reason: 'the retry was accepted');
    final challenge = await ChallengeRepositoryImpl(firestore)
        .getChallenge('ch-1');
    expect(challenge!.status, ChallengeStatus.completed);
    expect(challenge.toResult!.points, 80);
    expect(challenge.toResult!.timeTakenMs, 21000);
    final attempts = await firestore
        .collection(
          '${FirestorePaths.challenge('ch-1')}/${FirestorePaths.attempts}',
        )
        .get();
    expect(attempts.docs, hasLength(1));
    final stored = await firestore
        .doc(FirestorePaths.attempt('ch-1', 'u1'))
        .get();
    expect(stored.data()!['attemptId'], 'att-1');
  });

  test('re-uploading the same attemptId is not a second attempt', () async {
    final item = PendingScore.challengeAttempt(
      attemptId: 'att-1',
      challengeId: 'ch-1',
      result: result(),
      weekId: '2026-W50',
    );
    await remote(item);
    await expectLater(remote(item), completes);

    // A different attempt id is a real second attempt and is refused; the
    // queue settles it instead of retrying forever.
    await queue.enqueue(
      PendingScore.challengeAttempt(
        attemptId: 'att-2',
        challengeId: 'ch-1',
        result: result(points: 999),
        weekId: '2026-W50',
      ),
    );
    await expectLater(
      remote((await queue.pending()).single),
      throwsA(isA<Conflict>()),
    );
    expect(await queue.flush(), 0);
    expect(await queue.pending(), isEmpty);
    expect((await row('att-2'))['last_error'], startsWith('Rejected:'));
    final challenge = await ChallengeRepositoryImpl(firestore)
        .getChallenge('ch-1');
    expect(challenge!.toResult!.points, 80, reason: 'first attempt counts');
  });
}
