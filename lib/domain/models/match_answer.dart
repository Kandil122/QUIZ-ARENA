import 'question.dart';

/// One player's answer to one question in a match. Owner: Member C.
/// Table: `match_answers`.
///
/// The question is copied ([questionText], [options], [correctIndex]) so
/// Results & Review still works after the cache is reset or a pack is
/// deleted.
class MatchAnswer {
  MatchAnswer({
    required this.matchId,
    required this.playerId,
    required this.questionIndex,
    required this.questionId,
    required this.questionSource,
    required this.questionText,
    required List<String> options,
    required this.correctIndex,
    required this.isCorrect,
    required this.timeTakenMs,
    this.id,
    this.chosenIndex,
    this.usedFiftyFifty = false,
    this.skipped = false,
    this.points = 0,
  }) : assert(options.length == 4, 'A question has exactly 4 options'),
       assert(correctIndex >= 0 && correctIndex < 4),
       assert(chosenIndex == null || (chosenIndex >= 0 && chosenIndex < 4)),
       options = List<String>.unmodifiable(options);

  /// Builds the answer from the [question] that was shown.
  factory MatchAnswer.fromQuestion({
    required String matchId,
    required String playerId,
    required int questionIndex,
    required Question question,
    required int? chosenIndex,
    required int timeTakenMs,
    bool usedFiftyFifty = false,
    bool skipped = false,
    int points = 0,
  }) => MatchAnswer(
    matchId: matchId,
    playerId: playerId,
    questionIndex: questionIndex,
    questionId: question.id,
    questionSource: question.source,
    questionText: question.text,
    options: question.options,
    correctIndex: question.correctIndex,
    chosenIndex: chosenIndex,
    isCorrect: chosenIndex == question.correctIndex,
    timeTakenMs: timeTakenMs,
    usedFiftyFifty: usedFiftyFifty,
    skipped: skipped,
    points: points,
  );

  factory MatchAnswer.fromMap(Map<String, Object?> map) => MatchAnswer(
    id: map['id'] as int?,
    matchId: map['match_id']! as String,
    playerId: map['player_id']! as String,
    questionIndex: map['question_index']! as int,
    questionId: map['question_id']! as String,
    questionSource: QuestionSource.values.byName(
      map['question_source']! as String,
    ),
    questionText: map['question_text']! as String,
    options: <String>[
      map['option_0']! as String,
      map['option_1']! as String,
      map['option_2']! as String,
      map['option_3']! as String,
    ],
    correctIndex: map['correct_index']! as int,
    chosenIndex: map['chosen_index'] as int?,
    isCorrect: map['is_correct'] == 1,
    timeTakenMs: map['time_taken_ms']! as int,
    usedFiftyFifty: map['used_fifty_fifty'] == 1,
    skipped: map['skipped'] == 1,
    points: map['points']! as int,
  );

  /// Null until the row is inserted (AUTOINCREMENT).
  final int? id;
  final String matchId;
  final String playerId;
  final int questionIndex;
  final String questionId;
  final QuestionSource questionSource;
  final String questionText;
  final List<String> options;
  final int correctIndex;

  /// Null when the question was skipped or timed out.
  final int? chosenIndex;
  final bool isCorrect;
  final int timeTakenMs;
  final bool usedFiftyFifty;
  final bool skipped;
  final int points;

  String get correctAnswer => options[correctIndex];

  String? get chosenAnswer =>
      chosenIndex == null ? null : options[chosenIndex!];

  /// The `match_answers` row. `id` is left out while it is null so SQLite
  /// assigns it.
  Map<String, Object?> toMap() => <String, Object?>{
    if (id != null) 'id': id,
    'match_id': matchId,
    'player_id': playerId,
    'question_index': questionIndex,
    'question_id': questionId,
    'question_source': questionSource.name,
    'question_text': questionText,
    'option_0': options[0],
    'option_1': options[1],
    'option_2': options[2],
    'option_3': options[3],
    'correct_index': correctIndex,
    'chosen_index': chosenIndex,
    'is_correct': isCorrect ? 1 : 0,
    'time_taken_ms': timeTakenMs,
    'used_fifty_fifty': usedFiftyFifty ? 1 : 0,
    'skipped': skipped ? 1 : 0,
    'points': points,
  };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! MatchAnswer) return false;
    for (var i = 0; i < 4; i++) {
      if (other.options[i] != options[i]) return false;
    }
    return other.id == id &&
        other.matchId == matchId &&
        other.playerId == playerId &&
        other.questionIndex == questionIndex &&
        other.questionId == questionId &&
        other.questionSource == questionSource &&
        other.questionText == questionText &&
        other.correctIndex == correctIndex &&
        other.chosenIndex == chosenIndex &&
        other.isCorrect == isCorrect &&
        other.timeTakenMs == timeTakenMs &&
        other.usedFiftyFifty == usedFiftyFifty &&
        other.skipped == skipped &&
        other.points == points;
  }

  @override
  int get hashCode => Object.hash(
    id,
    matchId,
    playerId,
    questionIndex,
    questionId,
    questionSource,
    questionText,
    Object.hashAll(options),
    correctIndex,
    chosenIndex,
    isCorrect,
    timeTakenMs,
    usedFiftyFifty,
    skipped,
    points,
  );

  @override
  String toString() => 'MatchAnswer($matchId #$questionIndex, $playerId)';
}
