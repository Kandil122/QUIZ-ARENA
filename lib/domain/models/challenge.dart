import 'game_result.dart';
import 'question_copy.dart';

/// `pending` until the challenged friend finishes, then `completed`.
enum ChallengeStatus { pending, completed }

/// A friend challenge: `challenges/{challengeId}` in Firestore.
/// Owner: Member D.
///
/// It stores the exact question set, so the friend answers identical
/// questions in the identical option order.
class Challenge {
  const Challenge({
    required this.challengeId,
    required this.fromUid,
    required this.fromNickname,
    required this.toUid,
    required this.toNickname,
    required this.questions,
    required this.fromResult,
    required this.createdAt,
    this.categoryName,
    this.difficulty,
    this.toResult,
    this.status = ChallengeStatus.pending,
    this.completedAt,
  });

  /// UUID v4 created on the challenger's phone.
  final String challengeId;
  final String fromUid;
  final String fromNickname;
  final String toUid;
  final String toNickname;

  /// Full copies, 5–50 items.
  final List<QuestionCopy> questions;
  final String? categoryName;
  final String? difficulty;

  /// The challenger's result on [questions].
  final GameResult fromResult;

  /// Filled when the friend finishes.
  final GameResult? toResult;
  final ChallengeStatus status;
  final DateTime createdAt;
  final DateTime? completedAt;

  bool get isCompleted => status == ChallengeStatus.completed;

  /// Marks the challenge as finished by the friend.
  Challenge complete(GameResult result, DateTime at) {
    return Challenge(
      challengeId: challengeId,
      fromUid: fromUid,
      fromNickname: fromNickname,
      toUid: toUid,
      toNickname: toNickname,
      questions: questions,
      categoryName: categoryName,
      difficulty: difficulty,
      fromResult: fromResult,
      toResult: result,
      status: ChallengeStatus.completed,
      createdAt: createdAt,
      completedAt: at,
    );
  }

  @override
  String toString() =>
      'Challenge($challengeId, $fromNickname → $toNickname, ${status.name})';
}
