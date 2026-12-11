import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/data/remote/firebase/firestore_paths.dart';
import 'package:quiz_arena/data/repositories/leaderboard_repository_impl.dart';
import 'package:quiz_arena/domain/models/score_submission.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late LeaderboardRepositoryImpl repository;

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    repository = LeaderboardRepositoryImpl(firestore);
    await firestore.doc(FirestorePaths.profile('u1')).set(<String, Object?>{
      'uid': 'u1',
      'nickname': 'QuizMaster',
      'totalPoints': 0,
      'gamesPlayed': 0,
      'totalCorrect': 0,
      'totalAnswered': 0,
    });
  });

  ScoreSubmission score({String id = 'score-1', int points = 40}) {
    return ScoreSubmission(
      scoreId: id,
      uid: 'u1',
      nickname: 'QuizMaster',
      matchId: 'match-1',
      mode: ScoreMode.solo,
      points: points,
      correct: 4,
      total: 5,
      weekId: '2026-W50',
      playedAt: DateTime(2026, 12, 8),
    );
  }

  test('the same score id is counted once', () async {
    await repository.submitScore(score());
    await repository.submitScore(score());

    final profile = await firestore.doc(FirestorePaths.profile('u1')).get();
    expect(profile.data()?['totalPoints'], 40);
    expect(profile.data()?['gamesPlayed'], 1);
    final scores = await firestore.collection(FirestorePaths.scores).get();
    expect(scores.docs, hasLength(1));
  });

  test('global and weekly lists update live', () async {
    final global = <int>[];
    final weekly = <int>[];
    final globalSub = repository.watchGlobal().listen(
      (rows) => global.add(rows.fold<int>(0, (sum, row) => sum + row.points)),
    );
    final weeklySub = repository
        .watchWeekly('2026-W50')
        .listen(
          (rows) =>
              weekly.add(rows.fold<int>(0, (sum, row) => sum + row.points)),
        );
    await pumpEventQueue();

    await repository.submitScore(score());
    await pumpEventQueue();

    expect(global, contains(40));
    expect(weekly, contains(40));
    await globalSub.cancel();
    await weeklySub.cancel();
  });

  test('a lower weekly score does not replace a higher one', () async {
    await repository.submitScore(score(id: 'high', points: 100));
    await repository.submitScore(score(id: 'low', points: 40));

    final week = await firestore
        .doc(FirestorePaths.weeklyEntry('2026-W50', 'u1'))
        .get();
    expect(week.data()?['bestPoints'], 100);
    expect(week.data()?['bestScoreId'], 'high');

    final profile = await firestore.doc(FirestorePaths.profile('u1')).get();
    expect(profile.data()?['totalPoints'], 140);

    await repository.submitScore(score(id: 'higher', points: 120));
    final improved = await firestore
        .doc(FirestorePaths.weeklyEntry('2026-W50', 'u1'))
        .get();
    expect(improved.data()?['bestPoints'], 120);
  });
}
