import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/domain/game/scoring.dart';
import 'package:quiz_arena/domain/models/score_breakdown.dart';

void main() {
  const total = Duration(seconds: 20);

  group('base points', () {
    test('easy, medium and hard', () {
      expect(Scoring.basePointsFor('easy'), 10);
      expect(Scoring.basePointsFor('medium'), 20);
      expect(Scoring.basePointsFor('hard'), 30);
    });

    test('unknown difficulty throws', () {
      expect(() => Scoring.basePointsFor('insane'), throwsArgumentError);
    });
  });

  group('worked examples from GAME_RULES.md', () {
    test('1: medium, 10 of 20 s left, streakBefore 3 = 31', () {
      final score = Scoring.scoreCorrectAnswer(
        difficulty: 'medium',
        timeLeft: const Duration(seconds: 10),
        totalTime: total,
        streakBefore: 3,
      );
      expect(score.base, 20);
      expect(score.timeBonus, 5);
      expect(score.streakBonus, 6);
      expect(score.total, 31);
    });

    test('2: easy, 20 of 20 s left, streakBefore 0 = 15', () {
      final score = Scoring.scoreCorrectAnswer(
        difficulty: 'easy',
        timeLeft: total,
        totalTime: total,
        streakBefore: 0,
      );
      expect(score.total, 15);
    });

    test('3: hard, 0 s left, streakBefore 7 = 40 (streak bonus capped)', () {
      final score = Scoring.scoreCorrectAnswer(
        difficulty: 'hard',
        timeLeft: Duration.zero,
        totalTime: total,
        streakBefore: 7,
      );
      expect(score.timeBonus, 0);
      expect(score.streakBonus, 10);
      expect(score.total, 40);
    });

    test('4: wrong answer = 0 points and the streak resets', () {
      expect(ScoreBreakdown.zero.total, 0);
      expect(Scoring.nextStreak(4, AnswerOutcome.wrong), 0);
    });

    test('5: hard after 50/50, 20 of 20 s left = 45 (50/50 costs nothing)', () {
      final score = Scoring.scoreCorrectAnswer(
        difficulty: 'hard',
        timeLeft: total,
        totalTime: total,
        streakBefore: 0,
      );
      expect(score.base, 30);
      expect(score.timeBonus, 15);
      expect(score.total, 45);
    });

    test('6: skip keeps the streak and gives 0 points', () {
      expect(Scoring.nextStreak(5, AnswerOutcome.skipped), 5);
      expect(ScoreBreakdown.zero.total, 0);
    });
  });

  group('time bonus', () {
    test('is rounded up', () {
      // 10 * 1000 / (2 * 3000) = 1.67 -> 2
      final bonus = Scoring.timeBonusFor(
        basePoints: 10,
        timeLeft: const Duration(seconds: 1),
        totalTime: const Duration(seconds: 3),
      );
      expect(bonus, 2);
    });

    test('time left above the total is treated as the total', () {
      final bonus = Scoring.timeBonusFor(
        basePoints: 20,
        timeLeft: const Duration(seconds: 99),
        totalTime: total,
      );
      expect(bonus, 10);
    });

    test('negative time left is treated as zero', () {
      final bonus = Scoring.timeBonusFor(
        basePoints: 20,
        timeLeft: const Duration(seconds: -5),
        totalTime: total,
      );
      expect(bonus, 0);
    });

    test('total time must be positive', () {
      expect(
        () => Scoring.timeBonusFor(
          basePoints: 10,
          timeLeft: Duration.zero,
          totalTime: Duration.zero,
        ),
        throwsArgumentError,
      );
    });
  });

  group('streak', () {
    test('streak bonus grows by 2 and stops at 10', () {
      expect(Scoring.streakBonusFor(0), 0);
      expect(Scoring.streakBonusFor(1), 2);
      expect(Scoring.streakBonusFor(4), 8);
      expect(Scoring.streakBonusFor(5), 10);
      expect(Scoring.streakBonusFor(20), 10);
    });

    test('negative streak throws', () {
      expect(() => Scoring.streakBonusFor(-1), throwsArgumentError);
    });

    test('next streak for every outcome', () {
      expect(Scoring.nextStreak(2, AnswerOutcome.correct), 3);
      expect(Scoring.nextStreak(2, AnswerOutcome.wrong), 0);
      expect(Scoring.nextStreak(2, AnswerOutcome.timeout), 0);
      expect(Scoring.nextStreak(2, AnswerOutcome.skipped), 2);
    });
  });
}
