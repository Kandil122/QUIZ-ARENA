import 'game_mode.dart';

/// Everything the Game Setup screen collects before a game starts.
///
/// The field list follows docs/GAME_RULES.md. [playerNames] holds one name
/// for a solo game and 2 to 4 names for pass-and-play.
class GameConfig {
  const GameConfig({
    required this.mode,
    required this.amount,
    required this.playerNames,
    this.categoryId,
    this.difficulty,
    this.timePerQuestionSec = defaultTimePerQuestionSec,
    this.packId,
    this.challengeId,
  });

  static const int minAmount = 5;
  static const int maxAmount = 50;
  static const int minPlayers = 2;
  static const int maxPlayers = 4;
  static const int defaultTimePerQuestionSec = 20;

  final GameMode mode;
  final int amount;
  final List<String> playerNames;
  final int? categoryId;

  /// 'easy', 'medium' or 'hard'. Null means any difficulty.
  final String? difficulty;
  final int timePerQuestionSec;
  final String? packId;
  final String? challengeId;

  bool get isPassAndPlay => mode == GameMode.passAndPlay;
}
