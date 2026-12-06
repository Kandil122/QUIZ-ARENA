import '../models/challenge.dart';
import '../models/game_result.dart';

/// Friend challenges. Owner: Member D.
///
/// Implemented with Firestore in D-12 (#60).
abstract interface class ChallengeRepository {
  /// Stores the challenge with its full question set.
  Future<void> createChallenge(Challenge challenge);

  /// Challenges sent to [uid], newest first, at most 30.
  Stream<List<Challenge>> watchIncoming(String uid);

  /// Challenges sent by [uid], newest first, at most 30.
  Stream<List<Challenge>> watchSent(String uid);

  /// The challenge, or null if it doesn't exist.
  Future<Challenge?> getChallenge(String challengeId);

  /// Records the challenged friend's only attempt and completes the
  /// challenge.
  ///
  /// The same [attemptId] again is a retry and completes normally.
  /// A different [attemptId] is a second attempt and throws
  /// `ConflictException` (A-03): only the first completed attempt counts.
  Future<void> submitAttempt({
    required String challengeId,
    required String attemptId,
    required GameResult result,
  });
}
