/// The three stages of a game (see docs/GAME_RULES.md, section 5).
///
/// Owner: Member B.
enum GameState {
  /// The player is still choosing category, difficulty and so on.
  setup,

  /// Questions are being shown and answered.
  playing,

  /// All questions are done and the results can be shown.
  finished,
}
