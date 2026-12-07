import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/domain/models/challenge.dart';
import 'package:quiz_arena/domain/models/game_result.dart';
import 'package:quiz_arena/domain/models/leaderboard_entry.dart';
import 'package:quiz_arena/domain/models/player_profile.dart';
import 'package:quiz_arena/domain/models/question_copy.dart';

void main() {
  group('LeaderboardEntry.ranked', () {
    test('sorts by points, best first', () {
      final ranked = LeaderboardEntry.ranked([
        (uid: 'a', nickname: 'Ali', points: 100),
        (uid: 'b', nickname: 'Bea', points: 300),
        (uid: 'c', nickname: 'Cy', points: 200),
      ]);

      expect(ranked.map((e) => e.uid), ['b', 'c', 'a']);
      expect(ranked.map((e) => e.rank), [1, 2, 3]);
    });

    test('equal points share a rank and the next rank is skipped', () {
      final ranked = LeaderboardEntry.ranked([
        (uid: 'a', nickname: 'Zed', points: 500),
        (uid: 'b', nickname: 'amr', points: 500),
        (uid: 'c', nickname: 'Cy', points: 400),
      ]);

      // Ties are ordered by nickname, ignoring case.
      expect(ranked.map((e) => e.nickname), ['amr', 'Zed', 'Cy']);
      expect(ranked.map((e) => e.rank), [1, 1, 3]);
    });

    test('an empty list gives no entries', () {
      expect(LeaderboardEntry.ranked(const []), isEmpty);
    });
  });

  group('PlayerProfile', () {
    test('accuracy is 0 before any answer and correct/answered after', () {
      const fresh = PlayerProfile(uid: 'u', nickname: 'Nile');
      expect(fresh.accuracy, 0);
      expect(fresh.copyWith(totalCorrect: 3, totalAnswered: 4).accuracy, 0.75);
    });

    test('nicknameLower trims and lower-cases', () {
      const p = PlayerProfile(uid: 'u', nickname: ' NileNinja ');
      expect(p.nicknameLower, 'nileninja');
    });
  });

  group('QuestionCopy equality', () {
    QuestionCopy question({List<String>? options}) => QuestionCopy(
      id: 'q1',
      text: 'Capital of Egypt?',
      options: options ?? ['Cairo', 'Giza', 'Luxor', 'Aswan'],
      correctIndex: 0,
    );

    test('copies with the same content are equal', () {
      expect(question(), question());
      expect(question().hashCode, question().hashCode);
    });

    test('a different option order is a different question', () {
      expect(
        question(),
        isNot(question(options: ['Giza', 'Cairo', 'Luxor', 'Aswan'])),
      );
    });
  });

  test('Challenge.complete stores the result and marks it completed', () {
    final created = DateTime(2026, 12, 7, 10);
    final finished = DateTime(2026, 12, 7, 11);
    GameResult result(String uid, int points) => GameResult(
      uid: uid,
      nickname: uid,
      points: points,
      correct: 5,
      total: 10,
      timeTakenMs: 42000,
      completedAt: finished,
    );
    final challenge = Challenge(
      challengeId: 'c1',
      fromUid: 'a',
      fromNickname: 'a',
      toUid: 'b',
      toNickname: 'b',
      questions: const [],
      fromResult: result('a', 800),
      createdAt: created,
    );

    final done = challenge.complete(result('b', 900), finished);

    expect(challenge.isCompleted, isFalse);
    expect(done.isCompleted, isTrue);
    expect(done.toResult, result('b', 900));
    expect(done.completedAt, finished);
    expect(done.createdAt, created);
  });
}
