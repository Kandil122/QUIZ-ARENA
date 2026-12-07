/// A registered player's public profile: `profiles/{uid}` in Firestore.
/// Owner: Member D.
///
/// Guests have no profile. The email is never stored here; it stays in
/// Firebase Auth.
class PlayerProfile {
  const PlayerProfile({
    required this.uid,
    required this.nickname,
    this.totalPoints = 0,
    this.gamesPlayed = 0,
    this.totalCorrect = 0,
    this.totalAnswered = 0,
    this.dailyStreak = 0,
    this.bestDailyStreak = 0,
    this.lastPlayedDate,
  });

  final String uid;

  /// As the player typed it at registration, 3–15 characters.
  final String nickname;

  /// Global leaderboard sort key. Changed only by the score upload.
  final int totalPoints;
  final int gamesPlayed;
  final int totalCorrect;
  final int totalAnswered;

  /// Days in a row with at least one finished game.
  final int dailyStreak;
  final int bestDailyStreak;

  /// Local calendar day of the last finished game, `yyyy-MM-dd`.
  final String? lastPlayedDate;

  /// Lower-cased nickname: the id of the `nicknames` reservation document.
  String get nicknameLower => nickname.trim().toLowerCase();

  /// Share of answered questions that were correct, from 0.0 to 1.0.
  double get accuracy => totalAnswered == 0 ? 0 : totalCorrect / totalAnswered;

  PlayerProfile copyWith({
    int? totalPoints,
    int? gamesPlayed,
    int? totalCorrect,
    int? totalAnswered,
    int? dailyStreak,
    int? bestDailyStreak,
    String? lastPlayedDate,
  }) {
    return PlayerProfile(
      uid: uid,
      nickname: nickname,
      totalPoints: totalPoints ?? this.totalPoints,
      gamesPlayed: gamesPlayed ?? this.gamesPlayed,
      totalCorrect: totalCorrect ?? this.totalCorrect,
      totalAnswered: totalAnswered ?? this.totalAnswered,
      dailyStreak: dailyStreak ?? this.dailyStreak,
      bestDailyStreak: bestDailyStreak ?? this.bestDailyStreak,
      lastPlayedDate: lastPlayedDate ?? this.lastPlayedDate,
    );
  }

  @override
  String toString() => 'PlayerProfile($nickname, $totalPoints pts)';
}
