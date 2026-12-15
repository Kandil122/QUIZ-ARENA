import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/repositories/fake_local_data.dart';
import 'package:quiz_arena/data/repositories/fake_match_repository.dart';
import 'package:quiz_arena/data/repositories/fake_pending_score_queue.dart';
import 'package:quiz_arena/domain/models/game_mode.dart';
import 'package:quiz_arena/domain/models/match.dart';
import 'package:quiz_arena/domain/models/match_answer.dart';
import 'package:quiz_arena/domain/models/pending_score.dart';
import 'package:quiz_arena/domain/models/profile_stats.dart';

Match _match(String id, DateTime finishedAt) => Match(
  id: id,
  playerId: fakeLocalPlayerId,
  mode: GameMode.solo,
  categoryId: 9,
  totalQuestions: 1,
  points: 15,
  correctCount: 1,
  startedAt: finishedAt.subtract(const Duration(minutes: 1)),
  finishedAt: finishedAt,
);

MatchAnswer _answer(String matchId, {String playerId = fakeLocalPlayerId}) =>
    MatchAnswer.fromQuestion(
      matchId: matchId,
      playerId: playerId,
      questionIndex: 0,
      question: fakeCachedQuestions.first,
      chosenIndex: fakeCachedQuestions.first.correctIndex,
      timeTakenMs: 4000,
      points: 15,
    );

void main() {
  group('sample history', () {
    late FakeMatchRepository repository;

    setUp(() => repository = FakeMatchRepository());

    test('lists the owner\'s matches newest first and pages', () async {
      final history = await repository.getHistory(fakeLocalPlayerId);
      expect(history.map((m) => m.id), [
        'fake-match-4',
        'fake-match-3',
        'fake-match-2',
        'fake-match-1',
      ]);

      final page = await repository.getHistory(
        fakeLocalPlayerId,
        limit: 2,
        offset: 2,
      );
      expect(page.map((m) => m.id), ['fake-match-2', 'fake-match-1']);
      expect(await repository.getHistory('someone-else'), isEmpty);
    });

    test('pass-and-play match has both players\' scores', () async {
      final detail = await repository.getMatchDetail('fake-match-3');

      expect(detail, isNotNull);
      expect(detail!.match.players.map((p) => p.nickname), [
        'QuizMaster',
        'Sara',
      ]);
      expect(detail.match.players.first.points, detail.match.points);
      expect(detail.match.players.last.correct, 1);
      expect(detail.answers, hasLength(4));
      expect(detail.answers.map((a) => a.questionIndex), [0, 0, 1, 1]);
    });

    test('unknown match id gives null', () async {
      expect(await repository.getMatchDetail('nope'), isNull);
    });

    test('accuracy per category ignores skipped answers', () async {
      final stats = await repository.getAccuracyStats(fakeLocalPlayerId);

      expect(stats.map((s) => s.categoryId), [9, 18, 22, null]);
      final general = stats.first;
      expect(general.answered, 3);
      expect(general.correct, 2);
      final pack = stats.last;
      expect(pack.answered, 4, reason: 'one pack question was skipped');
      expect(pack.accuracy, closeTo(0.75, 0.001));
    });

    test('accuracy entries carry the cached category names', () async {
      final stats = await repository.getAccuracyStats(fakeLocalPlayerId);

      expect(stats.map((s) => s.categoryName), <String?>[
        'General Knowledge',
        'Science: Computers',
        'Geography',
        null,
      ]);
    });

    test('games per week counts all four sample games', () async {
      final weeks = await repository.getGamesPerWeek(
        fakeLocalPlayerId,
        now: DateTime(2026, 12, 15),
      );

      expect(weeks, hasLength(8));
      expect(weeks.last.weekStart, DateTime(2026, 12, 14));
      expect(weeks.fold<int>(0, (sum, w) => sum + w.games), 4);
      expect(
        (await repository.getGamesPerWeek(
          fakeFriendPlayer.id,
          weeks: 2,
          now: DateTime(2026, 12, 15),
        )).map((w) => w.games),
        <int>[0, 0],
      );
    });

    test('average answer time leaves out skipped answers', () async {
      final stats = await repository.getAnswerTimeStats(fakeLocalPlayerId);

      expect(stats.answered, greaterThan(0));
      expect(stats.averageMs, greaterThan(0));
      expect(
        await FakeMatchRepository(seedHistory: false)
            .getAnswerTimeStats(fakeLocalPlayerId),
        AnswerTimeStats.empty,
      );
    });
  });

  group('saveMatch', () {
    late FakePendingScoreQueue queue;
    late FakeMatchRepository repository;

    setUp(() {
      queue = FakePendingScoreQueue();
      repository = FakeMatchRepository(
        pendingScores: queue,
        seedHistory: false,
      );
    });

    tearDown(() => queue.dispose());

    test('saves the match, its answers and queues the score', () async {
      final match = _match('m-1', DateTime.utc(2026, 12, 7));
      final score = PendingScore.fromMatch(
        match,
        scoreId: 'score-1',
        nickname: 'QuizMaster',
        weekId: '2026-W50',
      );

      await repository.saveMatch(
        match,
        [_answer('m-1')],
        players: [fakeLocalPlayer],
        pendingScore: score,
      );

      final detail = await repository.getMatchDetail('m-1');
      expect(detail!.answers.single.id, isNotNull);
      expect(detail.match.players.single.points, 15);
      expect((await queue.pending()).single.scoreId, 'score-1');
    });

    test('without a pending score nothing is queued', () async {
      await repository.saveMatch(
        _match('m-2', DateTime.utc(2026, 12, 7)),
        [_answer('m-2')],
        players: [fakeLocalPlayer],
      );

      expect(await queue.pending(), isEmpty);
    });

    test('saving the same match twice is a conflict', () async {
      final match = _match('m-3', DateTime.utc(2026, 12, 7));
      await repository.saveMatch(match, const [], players: [fakeLocalPlayer]);

      expect(
        () => repository.saveMatch(match, const [], players: [fakeLocalPlayer]),
        throwsA(isA<Conflict>()),
      );
    });

    test('an answer from an unknown player is rejected', () async {
      expect(
        () => repository.saveMatch(
          _match('m-4', DateTime.utc(2026, 12, 7)),
          [_answer('m-4', playerId: 'ghost')],
          players: [fakeLocalPlayer],
        ),
        throwsA(isA<Validation>()),
      );
      expect(await repository.getMatchDetail('m-4'), isNull);
    });
  });
}
