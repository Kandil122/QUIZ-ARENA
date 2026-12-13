import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/data/repositories/fake_local_data.dart';
import 'package:quiz_arena/domain/models/game_mode.dart';
import 'package:quiz_arena/domain/models/game_result.dart';
import 'package:quiz_arena/domain/models/match.dart';
import 'package:quiz_arena/domain/models/match_answer.dart';
import 'package:quiz_arena/domain/models/pending_score.dart';
import 'package:quiz_arena/domain/models/player.dart';
import 'package:quiz_arena/domain/models/question.dart';
import 'package:quiz_arena/domain/models/question_pack.dart';

void main() {
  group('toMap uses the column names of docs/database/schema.md', () {
    test('Player', () {
      expect(fakeLocalPlayer.toMap().keys, [
        'id',
        'nickname',
        'is_guest',
        'created_at',
      ]);
      expect(fakeLocalPlayer.toMap()['is_guest'], 0);
    });

    test('Match', () {
      expect(buildFakeHistory().first.match.toMap().keys, [
        'id',
        'player_id',
        'mode',
        'category_id',
        'difficulty',
        'pack_id',
        'challenge_id',
        'total_questions',
        'points',
        'correct_count',
        'started_at',
        'finished_at',
      ]);
    });

    test('MatchAnswer leaves id out until it is inserted', () {
      final answer = buildFakeHistory().first.answers.first;
      expect(answer.toMap().containsKey('id'), isFalse);
      expect(answer.toMap().keys, contains('option_3'));
      expect(answer.toMap()['question_source'], 'api');
    });

    test('PendingScore', () {
      expect(buildFakePendingScore().toMap().keys, [
        'score_id',
        'match_id',
        'uid',
        'nickname',
        'mode',
        'category_id',
        'difficulty',
        'points',
        'correct',
        'total',
        'week_id',
        'created_at',
        'attempts',
        'status',
        'last_attempt_at',
        'last_error',
        'kind',
        'payload',
      ]);
    });

    test('QuestionPack and PackQuestion', () {
      final pack = buildFakeLocalPack();
      expect(pack.toMap().keys, [
        'id',
        'title',
        'description',
        'author_uid',
        'share_code',
        'is_imported',
        'created_at',
        'updated_at',
      ]);
      expect(pack.questions.first.toMap()['question_text'], 'What is 7 x 8?');
    });
  });

  group('fromMap(toMap()) gives the same object', () {
    test('Player', () {
      expect(Player.fromMap(fakeLocalPlayer.toMap()), fakeLocalPlayer);
    });

    test('Match (players come from match_answers, not the row)', () {
      final match = buildFakeHistory()[2].match;
      expect(Match.fromMap(match.toMap()), match);
    });

    test('MatchAnswer', () {
      final answer = buildFakeHistory()[3].answers[2];
      final row = {...answer.toMap(), 'id': 42};
      final read = MatchAnswer.fromMap(row);
      expect(read.id, 42);
      expect(read.skipped, isTrue);
      expect(read.chosenIndex, isNull);
      expect(read.questionSource, QuestionSource.pack);
      expect(read.toMap(), row);
    });

    test('PendingScore', () {
      final score = buildFakePendingScore().copyWith(
        attempts: 2,
        status: PendingScoreStatus.failed,
        lastAttemptAt: DateTime.utc(2026, 12, 7, 10),
        lastError: 'offline',
      );
      expect(PendingScore.fromMap(score.toMap()), score);
    });

    test('PendingScore challenge attempt keeps its payload', () {
      final attempt = PendingScore.challengeAttempt(
        attemptId: 'attempt-1',
        challengeId: 'ch-1',
        weekId: '2026-W50',
        result: GameResult(
          uid: 'fake-uid-1',
          nickname: 'Moaz',
          points: 70,
          correct: 7,
          total: 10,
          timeTakenMs: 42000,
          completedAt: DateTime.utc(2026, 12, 7, 10),
        ),
      );
      final row = attempt.toMap();
      expect(row['kind'], 'challenge_attempt');
      expect(PendingScore.fromMap(row), attempt);
      expect(attempt.challengeId, 'ch-1');
      expect(attempt.toGameResult().timeTakenMs, 42000);
    });

    test('a version 1 row without kind reads as a score', () {
      final row = buildFakePendingScore().toMap()
        ..remove('kind')
        ..remove('payload');
      final score = PendingScore.fromMap(row);
      expect(score.kind, PendingScoreKind.score);
      expect(score.payload, isEmpty);
    });

    test('QuestionPack with its questions', () {
      final pack = buildFakeLocalPack();
      final questions = pack.questions
          .map((q) => PackQuestion.fromMap(q.toMap()))
          .toList();
      expect(QuestionPack.fromMap(pack.toMap(), questions: questions), pack);
    });
  });

  group('helpers', () {
    test('MatchAnswer.fromQuestion copies the question and checks it', () {
      const question = Question(
        id: 'q',
        categoryId: 9,
        difficulty: 'easy',
        text: 'Pick C',
        options: ['A', 'B', 'C', 'D'],
        correctIndex: 2,
        source: QuestionSource.api,
      );
      final answer = MatchAnswer.fromQuestion(
        matchId: 'm',
        playerId: 'p',
        questionIndex: 0,
        question: question,
        chosenIndex: 1,
        timeTakenMs: 1200,
      );
      expect(answer.isCorrect, isFalse);
      expect(answer.correctAnswer, 'C');
      expect(answer.chosenAnswer, 'B');
    });

    test('PendingScore.fromMatch takes the owner totals of the match', () {
      final match = buildFakeHistory()[1].match;
      final score = PendingScore.fromMatch(
        match,
        scoreId: 's-1',
        nickname: 'QuizMaster',
        weekId: '2026-W49',
      );
      expect(score.matchId, match.id);
      expect(score.uid, match.playerId);
      expect(score.points, match.points);
      expect(score.total, match.totalQuestions);
      expect(score.status, PendingScoreStatus.pending);
      expect(score.toJson()['scoreId'], 's-1');
      expect(score.toJson()['playedAt'], match.finishedAt);
    });

    test('only API-question modes count for the leaderboard', () {
      expect(GameMode.solo.countsForLeaderboard, isTrue);
      expect(GameMode.challenge.countsForLeaderboard, isTrue);
      expect(GameMode.daily.countsForLeaderboard, isTrue);
      expect(GameMode.passAndPlay.countsForLeaderboard, isFalse);
      expect(GameMode.pack.countsForLeaderboard, isFalse);
      expect(GameMode.fromName('passAndPlay'), GameMode.passAndPlay);
    });

    test('a pack needs 5 questions to be playable', () {
      final pack = buildFakeLocalPack();
      expect(pack.isPlayable, isTrue);
      expect(
        pack.copyWith(questions: pack.questions.take(4).toList()).isPlayable,
        isFalse,
      );
      expect(pack.toQuestions().first.source, QuestionSource.pack);
    });

    test('MatchDetail filters answers by player', () {
      final saved = buildFakeHistory()[2];
      final detail = MatchDetail(match: saved.match, answers: saved.answers);
      expect(detail.answersOf(fakeFriendPlayer.id), hasLength(2));
    });
  });
}
