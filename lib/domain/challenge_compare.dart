import 'models/challenge.dart';
import 'models/game_result.dart';

/// Who won a friend challenge (`challenge_compare`). Owner: Member D.
///
/// Results are ranked by points, then correct answers, then the lower total
/// time. Only when all three are equal is it a tie.
enum ChallengeOutcome { win, loss, tie }

/// What separated the two results.
enum DecidedBy { points, correct, time, tie }

/// The outcome for one side of a challenge, and why.
class ChallengeComparison {
  const ChallengeComparison(this.outcome, this.decidedBy);

  final ChallengeOutcome outcome;
  final DecidedBy decidedBy;

  @override
  bool operator ==(Object other) =>
      other is ChallengeComparison &&
      other.outcome == outcome &&
      other.decidedBy == decidedBy;

  @override
  int get hashCode => Object.hash(outcome, decidedBy);

  @override
  String toString() =>
      'ChallengeComparison(${outcome.name}, ${decidedBy.name})';
}

/// Positive when [a] beats [b], negative when [b] wins, 0 on a tie.
int compareResults(GameResult a, GameResult b) {
  if (a.points != b.points) return a.points.compareTo(b.points);
  if (a.correct != b.correct) return a.correct.compareTo(b.correct);
  // Less time is better, so the order is reversed.
  return b.timeTakenMs.compareTo(a.timeTakenMs);
}

/// The outcome for [mine] against [theirs].
ChallengeComparison compareChallenge(GameResult mine, GameResult theirs) {
  final DecidedBy decidedBy;
  if (mine.points != theirs.points) {
    decidedBy = DecidedBy.points;
  } else if (mine.correct != theirs.correct) {
    decidedBy = DecidedBy.correct;
  } else if (mine.timeTakenMs != theirs.timeTakenMs) {
    decidedBy = DecidedBy.time;
  } else {
    decidedBy = DecidedBy.tie;
  }
  final order = compareResults(mine, theirs);
  final outcome = order > 0
      ? ChallengeOutcome.win
      : order < 0
      ? ChallengeOutcome.loss
      : ChallengeOutcome.tie;
  return ChallengeComparison(outcome, decidedBy);
}

/// One player's view of a challenge.
extension ChallengeSides on Challenge {
  /// True when [uid] is the challenged friend.
  bool isReceivedBy(String uid) => toUid == uid;

  /// [uid]'s result, or null while the friend has not played.
  GameResult? resultOf(String uid) => isReceivedBy(uid) ? toResult : fromResult;

  /// The other player's result, or null while the friend has not played.
  GameResult? opponentResultOf(String uid) =>
      isReceivedBy(uid) ? fromResult : toResult;

  String opponentNicknameOf(String uid) =>
      isReceivedBy(uid) ? fromNickname : toNickname;

  /// The comparison for [uid], or null until both have played.
  ChallengeComparison? comparisonFor(String uid) {
    final mine = resultOf(uid);
    final theirs = opponentResultOf(uid);
    if (!isCompleted || mine == null || theirs == null) return null;
    return compareChallenge(mine, theirs);
  }
}
