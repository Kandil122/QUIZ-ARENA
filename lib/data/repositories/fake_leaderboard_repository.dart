import 'dart:async';

import '../../domain/models/leaderboard_entry.dart';
import '../../domain/models/score_submission.dart';
import '../../domain/repositories/leaderboard_repository.dart';
import 'fake_profile_repository.dart';
import 'fake_social_data.dart';
import 'fake_social_stream.dart';

/// In-memory [LeaderboardRepository] for layouts and tests. Owner: Member D.
///
/// Follows the same rules as the real Firestore transaction (D-10, D-11):
/// a repeated `scoreId` is ignored, and a lower weekly score never
/// replaces a higher one. C's sync tests can rely on that.
class FakeLeaderboardRepository implements LeaderboardRepository {
  FakeLeaderboardRepository({FakeProfileRepository? profiles})
    : profiles = profiles ?? FakeProfileRepository(),
      _sampleWeekly = false;

  /// Seeded with [FakeSocialData]: every week shows the sample weekly
  /// rankings until a real score is submitted for it.
  FakeLeaderboardRepository.withSampleData()
    : profiles = FakeProfileRepository.withSampleData(),
      _sampleWeekly = true;

  /// Player stats live here, like `profiles/{uid}.totalPoints`.
  final FakeProfileRepository profiles;
  final bool _sampleWeekly;

  /// Every uploaded score, like the `scores` collection.
  final Map<String, ScoreSubmission> _scores = {};

  /// weekId → uid → best entry, like `weekly/{weekId}/entries`.
  final Map<String, Map<String, ({String nickname, int bestPoints})>> _weekly =
      {};
  final StreamController<void> _weeklyChanges = StreamController.broadcast();

  /// Number of uploads actually counted (retries excluded), for tests.
  int get countedScores => _scores.length;

  @override
  Stream<List<LeaderboardEntry>> watchGlobal({int limit = 50}) => watchValue(
    profiles.changes,
    () => LeaderboardEntry.ranked(
      profiles.all.map(
        (p) => (uid: p.uid, nickname: p.nickname, points: p.totalPoints),
      ),
    ).take(limit).toList(),
  );

  @override
  Stream<List<LeaderboardEntry>> watchWeekly(String weekId, {int limit = 50}) =>
      watchValue(
        _weeklyChanges.stream,
        () => LeaderboardEntry.ranked(
          _weekEntries(weekId).entries.map(
            (e) => (
              uid: e.key,
              nickname: e.value.nickname,
              points: e.value.bestPoints,
            ),
          ),
        ).take(limit).toList(),
      );

  @override
  Future<void> submitScore(ScoreSubmission score) async {
    // Step 1 of the real transaction: already counted → success, no change.
    if (_scores.containsKey(score.scoreId)) return;

    _scores[score.scoreId] = score;
    profiles.addGameStats(
      score.uid,
      points: score.points,
      correct: score.correct,
      answered: score.total,
    );

    final week = _weekly.putIfAbsent(
      score.weekId,
      () => Map.of(_weekEntries(score.weekId)),
    );
    final best = week[score.uid];
    if (best == null || score.points > best.bestPoints) {
      week[score.uid] = (nickname: score.nickname, bestPoints: score.points);
      _weeklyChanges.add(null);
    }
  }

  /// Closes the change streams. Call from tests' tearDown.
  Future<void> dispose() async {
    await _weeklyChanges.close();
    await profiles.dispose();
  }

  Map<String, ({String nickname, int bestPoints})> _weekEntries(String weekId) {
    final week = _weekly[weekId];
    if (week != null || !_sampleWeekly) return week ?? const {};
    final nicknames = {
      for (final p in FakeSocialData.players) p.uid: p.nickname,
    };
    return {
      for (final e in FakeSocialData.weeklyBestPoints.entries)
        e.key: (nickname: nicknames[e.key] ?? e.key, bestPoints: e.value),
    };
  }
}
