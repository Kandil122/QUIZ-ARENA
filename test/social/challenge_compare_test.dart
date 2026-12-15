import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/domain/challenge_compare.dart';
import 'package:quiz_arena/domain/models/challenge.dart';
import 'package:quiz_arena/domain/models/game_result.dart';
import 'package:quiz_arena/domain/models/question_copy.dart';

GameResult _result({
  String uid = 'a',
  int points = 100,
  int correct = 5,
  int timeMs = 30000,
}) => GameResult(
  uid: uid,
  nickname: uid,
  points: points,
  correct: correct,
  total: 10,
  timeTakenMs: timeMs,
  completedAt: DateTime(2026, 12, 15),
);

void main() {
  group('compareChallenge', () {
    test('more points wins, even with fewer correct and a slower time', () {
      final mine = _result(points: 120, correct: 4, timeMs: 60000);
      final theirs = _result(points: 100, correct: 6, timeMs: 20000);

      expect(
        compareChallenge(mine, theirs),
        const ChallengeComparison(ChallengeOutcome.win, DecidedBy.points),
      );
      expect(
        compareChallenge(theirs, mine),
        const ChallengeComparison(ChallengeOutcome.loss, DecidedBy.points),
      );
    });

    test('equal points: more correct answers wins', () {
      final mine = _result(correct: 7, timeMs: 50000);
      final theirs = _result(correct: 6, timeMs: 10000);

      expect(
        compareChallenge(mine, theirs),
        const ChallengeComparison(ChallengeOutcome.win, DecidedBy.correct),
      );
      expect(compareChallenge(theirs, mine).outcome, ChallengeOutcome.loss);
    });

    test('equal points and correct: the faster total time wins', () {
      final mine = _result(timeMs: 25000);
      final theirs = _result(timeMs: 25001);

      expect(
        compareChallenge(mine, theirs),
        const ChallengeComparison(ChallengeOutcome.win, DecidedBy.time),
      );
      expect(
        compareChallenge(theirs, mine),
        const ChallengeComparison(ChallengeOutcome.loss, DecidedBy.time),
      );
    });

    test('all three equal is a tie for both players', () {
      final mine = _result(uid: 'a');
      final theirs = _result(uid: 'b');

      const tie = ChallengeComparison(ChallengeOutcome.tie, DecidedBy.tie);
      expect(compareChallenge(mine, theirs), tie);
      expect(compareChallenge(theirs, mine), tie);
      expect(compareResults(mine, theirs), 0);
    });

    test('a zero score against a zero score is a tie, not a loss', () {
      final mine = _result(points: 0, correct: 0, timeMs: 0);
      final theirs = _result(points: 0, correct: 0, timeMs: 0);

      expect(compareChallenge(mine, theirs).outcome, ChallengeOutcome.tie);
    });

    test('compareResults sorts the best result first', () {
      final results = <GameResult>[
        _result(uid: 'slow', timeMs: 40000),
        _result(uid: 'top', points: 150),
        _result(uid: 'fast', timeMs: 10000),
        _result(uid: 'accurate', correct: 9),
      ]..sort((a, b) => compareResults(b, a));

      expect(results.map((r) => r.uid), <String>[
        'top',
        'accurate',
        'fast',
        'slow',
      ]);
    });
  });

  group('ChallengeSides', () {
    Challenge challenge({GameResult? toResult}) => Challenge(
      challengeId: 'c1',
      fromUid: 'host',
      fromNickname: 'Host',
      toUid: 'friend',
      toNickname: 'Friend',
      questions: const <QuestionCopy>[],
      fromResult: _result(uid: 'host', points: 90),
      toResult: toResult,
      status: toResult == null
          ? ChallengeStatus.pending
          : ChallengeStatus.completed,
      createdAt: DateTime(2026, 12, 14),
    );

    test('each player sees their own result and the opponent', () {
      final done = challenge(toResult: _result(uid: 'friend', points: 110));

      expect(done.resultOf('host')!.points, 90);
      expect(done.opponentResultOf('host')!.points, 110);
      expect(done.resultOf('friend')!.points, 110);
      expect(done.opponentNicknameOf('friend'), 'Host');
      expect(done.opponentNicknameOf('host'), 'Friend');
      expect(done.comparisonFor('host')!.outcome, ChallengeOutcome.loss);
      expect(done.comparisonFor('friend')!.outcome, ChallengeOutcome.win);
    });

    test('there is no comparison until the friend has played', () {
      final pending = challenge();

      expect(pending.comparisonFor('host'), isNull);
      expect(pending.comparisonFor('friend'), isNull);
      expect(pending.resultOf('friend'), isNull);
    });
  });
}
