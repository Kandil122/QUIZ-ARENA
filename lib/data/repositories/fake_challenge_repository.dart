import 'dart:async';

import '../../core/errors/app_exception.dart';
import '../../domain/models/challenge.dart';
import '../../domain/models/game_result.dart';
import '../../domain/repositories/challenge_repository.dart';
import 'fake_social_data.dart';
import 'fake_social_stream.dart';

/// In-memory [ChallengeRepository] for layouts and tests. Owner: Member D.
///
/// Like the real transaction (D-12), only the first completed attempt
/// counts. A second attempt throws [Conflict] (A-03).
class FakeChallengeRepository implements ChallengeRepository {
  FakeChallengeRepository({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  /// Seeded with [FakeSocialData.challenges], for building screens.
  factory FakeChallengeRepository.withSampleData({DateTime Function()? clock}) {
    final repository = FakeChallengeRepository(clock: clock);
    for (final challenge in FakeSocialData.challenges()) {
      repository._challenges[challenge.challengeId] = challenge;
    }
    return repository;
  }

  final DateTime Function() _clock;
  final Map<String, Challenge> _challenges = {};

  /// challengeId → attemptId of the recorded attempt.
  final Map<String, String> _attempts = {};
  final StreamController<void> _changes = StreamController.broadcast();

  /// Same cap as the real listeners (docs/FIRESTORE.md, section 5).
  static const int listLimit = 30;

  @override
  Future<void> createChallenge(Challenge challenge) async {
    _challenges[challenge.challengeId] = challenge;
    _changes.add(null);
  }

  @override
  Stream<List<Challenge>> watchIncoming(String uid) =>
      watchValue(_changes.stream, () => _newestFirst((c) => c.toUid == uid));

  @override
  Stream<List<Challenge>> watchSent(String uid) =>
      watchValue(_changes.stream, () => _newestFirst((c) => c.fromUid == uid));

  @override
  Future<Challenge?> getChallenge(String challengeId) async =>
      _challenges[challengeId];

  @override
  Future<void> submitAttempt({
    required String challengeId,
    required String attemptId,
    required GameResult result,
  }) async {
    final challenge = _challenges[challengeId];
    if (challenge == null) {
      throw const NoResults('This challenge no longer exists.');
    }

    final recorded = _attempts[challengeId];
    if (recorded == attemptId) return; // retry of an upload that worked
    if (recorded != null) {
      throw const Conflict('You have already played this challenge.');
    }

    _attempts[challengeId] = attemptId;
    _challenges[challengeId] = challenge.complete(result, _clock());
    _changes.add(null);
  }

  /// Closes the change stream. Call from tests' tearDown.
  Future<void> dispose() => _changes.close();

  List<Challenge> _newestFirst(bool Function(Challenge) test) =>
      (_challenges.values.where(test).toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt)))
          .take(listLimit)
          .toList();
}
