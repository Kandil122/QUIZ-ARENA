/// How a match was played. Stored by [name] in `matches.mode`.
///
/// [daily] is the Home screen daily challenge (C-16, `daily/{date}` in
/// Firestore).
enum GameMode {
  solo,
  passAndPlay,
  challenge,
  pack,
  daily;

  /// Only games on API questions reach the leaderboards (docs/FIRESTORE.md,
  /// `scores`). Pass-and-play and custom packs are never uploaded.
  bool get countsForLeaderboard =>
      this == GameMode.solo ||
      this == GameMode.challenge ||
      this == GameMode.daily;

  static GameMode fromName(String name) =>
      GameMode.values.firstWhere((mode) => mode.name == name);
}
