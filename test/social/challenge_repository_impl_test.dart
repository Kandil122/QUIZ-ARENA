import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/repositories/challenge_repository_impl.dart';
import 'package:quiz_arena/domain/models/challenge.dart';
import 'package:quiz_arena/domain/models/game_result.dart';
import 'package:quiz_arena/domain/models/question_copy.dart';

void main() {
  late ChallengeRepositoryImpl repository;

  const questions = <QuestionCopy>[
    QuestionCopy(
      id: 'q1',
      text: 'Capital of Egypt?',
      options: <String>['Aswan', 'Cairo', 'Giza', 'Luxor'],
      correctIndex: 1,
      categoryName: 'Geography',
      difficulty: 'easy',
    ),
  ];

  GameResult result({String uid = 'friend'}) => GameResult(
    uid: uid,
    nickname: 'Friend',
    points: 80,
    correct: 1,
    total: 1,
    timeTakenMs: 4000,
    completedAt: DateTime(2026, 12, 8, 12),
  );

  Challenge challenge({
    String id = 'c1',
    DateTime? createdAt,
    String toUid = 'friend',
  }) => Challenge(
    challengeId: id,
    fromUid: 'host',
    fromNickname: 'QuizMaster',
    toUid: toUid,
    toNickname: 'Friend',
    questions: questions,
    fromResult: result(uid: 'host'),
    createdAt: createdAt ?? DateTime(2026, 12, 8, 10),
    categoryName: 'Geography',
    difficulty: 'easy',
  );

  setUp(() {
    repository = ChallengeRepositoryImpl(FakeFirebaseFirestore());
  });

  test('stored questions match the challenger exactly', () async {
    await repository.createChallenge(challenge());

    final stored = await repository.getChallenge('c1');

    expect(stored!.questions, questions);
    expect(stored.fromResult, result(uid: 'host'));
    expect(stored.status, ChallengeStatus.pending);
    expect(stored.toResult, isNull);
  });

  test('incoming and sent lists are newest first', () async {
    await repository.createChallenge(challenge(id: 'older'));
    await repository.createChallenge(
      challenge(id: 'newer', createdAt: DateTime(2026, 12, 9)),
    );

    final incoming = await repository.watchIncoming('friend').first;
    final sent = await repository.watchSent('host').first;

    expect(incoming.map((item) => item.challengeId), ['newer', 'older']);
    expect(sent.map((item) => item.challengeId), ['newer', 'older']);
  });

  test(
    'a second attempt is rejected and the same attempt is a retry',
    () async {
      await repository.createChallenge(challenge());

      await repository.submitAttempt(
        challengeId: 'c1',
        attemptId: 'attempt-1',
        result: result(),
      );
      await repository.submitAttempt(
        challengeId: 'c1',
        attemptId: 'attempt-1',
        result: result(),
      );

      final stored = await repository.getChallenge('c1');
      expect(stored!.status, ChallengeStatus.completed);
      expect(stored.toResult, result());

      await expectLater(
        repository.submitAttempt(
          challengeId: 'c1',
          attemptId: 'attempt-2',
          result: result(),
        ),
        throwsA(isA<Conflict>()),
      );
    },
  );
}
