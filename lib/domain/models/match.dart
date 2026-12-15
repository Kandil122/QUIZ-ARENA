import 'game_mode.dart';
import 'match_answer.dart';

/// One finished game. Owner: Member C. Table: `matches`.
///
/// [playerId] is the device owner; [points] and [correctCount] are that
/// player's totals. [players] holds every player's totals (one entry for
/// solo games, 2–4 for pass-and-play). It is not a column: the repository
/// builds it from `match_answers`.
class Match {
  Match({
    required this.id,
    required this.playerId,
    required this.mode,
    required this.totalQuestions,
    required this.points,
    required this.correctCount,
    required this.startedAt,
    required this.finishedAt,
    this.categoryId,
    this.difficulty,
    this.packId,
    this.challengeId,
    List<MatchPlayerScore> players = const <MatchPlayerScore>[],
  }) : players = List<MatchPlayerScore>.unmodifiable(players);

  /// Reads a `matches` row. [players] is passed in separately because it
  /// comes from `match_answers`.
  factory Match.fromMap(
    Map<String, Object?> map, {
    List<MatchPlayerScore> players = const <MatchPlayerScore>[],
  }) => Match(
    id: map['id']! as String,
    playerId: map['player_id']! as String,
    mode: GameMode.fromName(map['mode']! as String),
    categoryId: map['category_id'] as int?,
    difficulty: map['difficulty'] as String?,
    packId: map['pack_id'] as String?,
    challengeId: map['challenge_id'] as String?,
    totalQuestions: map['total_questions']! as int,
    points: map['points']! as int,
    correctCount: map['correct_count']! as int,
    startedAt: _readTime(map['started_at']),
    finishedAt: _readTime(map['finished_at']),
    players: players,
  );

  final String id;
  final String playerId;
  final GameMode mode;
  final int? categoryId;
  final String? difficulty;
  final String? packId;
  final String? challengeId;
  final int totalQuestions;
  final int points;
  final int correctCount;
  final DateTime startedAt;
  final DateTime finishedAt;
  final List<MatchPlayerScore> players;

  Duration get duration => finishedAt.difference(startedAt);

  /// The `matches` row. [players] is not included.
  Map<String, Object?> toMap() => <String, Object?>{
    'id': id,
    'player_id': playerId,
    'mode': mode.name,
    'category_id': categoryId,
    'difficulty': difficulty,
    'pack_id': packId,
    'challenge_id': challengeId,
    'total_questions': totalQuestions,
    'points': points,
    'correct_count': correctCount,
    'started_at': startedAt.millisecondsSinceEpoch,
    'finished_at': finishedAt.millisecondsSinceEpoch,
  };

  Match copyWith({List<MatchPlayerScore>? players}) => Match(
    id: id,
    playerId: playerId,
    mode: mode,
    categoryId: categoryId,
    difficulty: difficulty,
    packId: packId,
    challengeId: challengeId,
    totalQuestions: totalQuestions,
    points: points,
    correctCount: correctCount,
    startedAt: startedAt,
    finishedAt: finishedAt,
    players: players ?? this.players,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Match &&
          other.id == id &&
          other.playerId == playerId &&
          other.mode == mode &&
          other.categoryId == categoryId &&
          other.difficulty == difficulty &&
          other.packId == packId &&
          other.challengeId == challengeId &&
          other.totalQuestions == totalQuestions &&
          other.points == points &&
          other.correctCount == correctCount &&
          other.startedAt == startedAt &&
          other.finishedAt == finishedAt &&
          _listEquals(other.players, players);

  @override
  int get hashCode => Object.hash(
    id,
    playerId,
    mode,
    categoryId,
    difficulty,
    packId,
    challengeId,
    totalQuestions,
    points,
    correctCount,
    startedAt,
    finishedAt,
    Object.hashAll(players),
  );

  @override
  String toString() => 'Match($id, ${mode.name}, $points pts)';
}

/// One player's totals in a match. Read-only, built from `match_answers`.
class MatchPlayerScore {
  const MatchPlayerScore({
    required this.playerId,
    required this.nickname,
    required this.points,
    required this.correct,
  });

  final String playerId;
  final String nickname;
  final int points;
  final int correct;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MatchPlayerScore &&
          other.playerId == playerId &&
          other.nickname == nickname &&
          other.points == points &&
          other.correct == correct;

  @override
  int get hashCode => Object.hash(playerId, nickname, points, correct);

  @override
  String toString() => 'MatchPlayerScore($nickname, $points)';
}

/// A match with every answer, for Results & Review and history detail.
class MatchDetail {
  MatchDetail({required this.match, required List<MatchAnswer> answers})
    : answers = List<MatchAnswer>.unmodifiable(answers);

  final Match match;

  /// Ordered by question index, then player.
  final List<MatchAnswer> answers;

  /// Answers of one player, in question order.
  List<MatchAnswer> answersOf(String playerId) =>
      answers.where((answer) => answer.playerId == playerId).toList();
}

/// Accuracy of one player in one category, for the Profile charts.
class CategoryAccuracy {
  const CategoryAccuracy({
    required this.categoryId,
    required this.answered,
    required this.correct,
    this.categoryName,
  });

  /// Null groups pack games and "any category" games.
  final int? categoryId;

  /// The category's name from the local `categories` table, for chart
  /// labels. Null for the pack / "any category" group, or when the
  /// category is no longer cached.
  final String? categoryName;

  /// Answered questions (skipped ones are not counted).
  final int answered;
  final int correct;

  /// 0.0–1.0, or 0 when nothing was answered.
  double get accuracy => answered == 0 ? 0 : correct / answered;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CategoryAccuracy &&
          other.categoryId == categoryId &&
          other.categoryName == categoryName &&
          other.answered == answered &&
          other.correct == correct;

  @override
  int get hashCode => Object.hash(categoryId, categoryName, answered, correct);

  @override
  String toString() =>
      'CategoryAccuracy(${categoryName ?? categoryId}, $correct/$answered)';
}

DateTime _readTime(Object? value) =>
    DateTime.fromMillisecondsSinceEpoch(value! as int, isUtc: true);

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
