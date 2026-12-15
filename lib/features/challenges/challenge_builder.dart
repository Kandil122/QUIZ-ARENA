import '../../domain/models/challenge.dart';
import '../../domain/models/game_mode.dart';
import '../../domain/models/game_result.dart';
import '../../domain/models/match.dart';
import '../../domain/models/question_copy.dart';

/// Turns a finished game into a friend challenge. Owner: Member D.
///
/// Only the owner's answers are used: their questions in the order they
/// were shown, with the options in the same order, so the friend answers
/// exactly the same set.
abstract final class ChallengeBuilder {
  /// Games that can be sent to a friend. Pass-and-play has several players
  /// on one phone, and a challenge game is already somebody's challenge.
  static bool canChallenge(Match match) => switch (match.mode) {
    GameMode.solo || GameMode.daily || GameMode.pack => true,
    GameMode.passAndPlay || GameMode.challenge => false,
  };

  static Challenge fromMatch({
    required MatchDetail detail,
    required String challengeId,
    required String fromNickname,
    required String toUid,
    required String toNickname,
    required DateTime now,
    String? categoryName,
  }) {
    final match = detail.match;
    final answers = detail.answersOf(match.playerId)
      ..sort((a, b) => a.questionIndex.compareTo(b.questionIndex));

    final questions = <QuestionCopy>[
      for (final answer in answers)
        QuestionCopy(
          id: answer.questionId,
          text: answer.questionText,
          options: List<String>.of(answer.options),
          correctIndex: answer.correctIndex,
          categoryId: match.mode == GameMode.pack ? null : match.categoryId,
          categoryName: match.mode == GameMode.pack ? null : categoryName,
          difficulty: match.mode == GameMode.pack ? null : match.difficulty,
        ),
    ];

    final result = GameResult(
      uid: match.playerId,
      nickname: fromNickname,
      points: match.points,
      correct: answers.where((answer) => answer.isCorrect).length,
      total: questions.length,
      timeTakenMs: answers.fold<int>(0, (sum, a) => sum + a.timeTakenMs),
      completedAt: match.finishedAt,
    );

    return Challenge(
      challengeId: challengeId,
      fromUid: match.playerId,
      fromNickname: fromNickname,
      toUid: toUid,
      toNickname: toNickname,
      questions: questions,
      categoryName: match.mode == GameMode.pack ? 'Custom pack' : categoryName,
      difficulty: match.difficulty,
      fromResult: result,
      createdAt: now,
    );
  }
}
