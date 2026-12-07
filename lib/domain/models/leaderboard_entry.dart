/// One row of the global or weekly leaderboard. Owner: Member D.
///
/// Global rows come from `profiles` (`totalPoints`), weekly rows from
/// `weekly/{weekId}/entries` (`bestPoints`). Both are shown the same way.
class LeaderboardEntry {
  const LeaderboardEntry({
    required this.rank,
    required this.uid,
    required this.nickname,
    required this.points,
  });

  /// 1 for the top player. Players with equal points share a rank.
  final int rank;
  final String uid;
  final String nickname;
  final int points;

  /// Sorts players by points (best first, then nickname) and numbers them.
  /// Equal points share a rank and the next rank is skipped: 1, 1, 3.
  static List<LeaderboardEntry> ranked(
    Iterable<({String uid, String nickname, int points})> players,
  ) {
    final sorted = players.toList()
      ..sort((a, b) {
        final byPoints = b.points.compareTo(a.points);
        return byPoints != 0
            ? byPoints
            : a.nickname.toLowerCase().compareTo(b.nickname.toLowerCase());
      });
    final entries = <LeaderboardEntry>[];
    for (var i = 0; i < sorted.length; i++) {
      final p = sorted[i];
      final sharesRank = i > 0 && sorted[i - 1].points == p.points;
      entries.add(
        LeaderboardEntry(
          rank: sharesRank ? entries[i - 1].rank : i + 1,
          uid: p.uid,
          nickname: p.nickname,
          points: p.points,
        ),
      );
    }
    return entries;
  }

  @override
  bool operator ==(Object other) =>
      other is LeaderboardEntry &&
      other.rank == rank &&
      other.uid == uid &&
      other.nickname == nickname &&
      other.points == points;

  @override
  int get hashCode => Object.hash(rank, uid, nickname, points);

  @override
  String toString() => 'LeaderboardEntry(#$rank $nickname $points)';
}
