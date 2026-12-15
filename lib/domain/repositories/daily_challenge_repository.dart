import '../models/daily_challenge.dart';

/// The daily challenge (C-16, #123). Owner: Member C.
/// Used by the Home card and the daily challenge screen.
///
/// Everyone gets the same questions on the same day, and each player can
/// play it once per day. Finishing a daily game is saved like any other
/// game (`MatchRepository.saveMatch` with `GameMode.daily`), which also
/// queues its score for the leaderboard.
abstract interface class DailyChallengeRepository {
  /// Today's question set.
  ///
  /// Reads the local copy first, so a set that was loaded once plays
  /// offline. Otherwise reads `daily/{today}`; when it is missing, fetches
  /// [DailyChallenge.questionCount] questions and creates the document in
  /// a transaction that only writes while it is still missing, so two
  /// players racing both end up with the same set.
  ///
  /// Throws `Network` when the set was never loaded and the phone is
  /// offline, and `Auth` when nobody is signed in.
  Future<DailyChallenge> getToday();

  /// Whether [playerId] already played today's challenge: a match with
  /// mode `daily` that started today (local time).
  Future<bool> hasPlayedToday(String playerId);
}
