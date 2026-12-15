import 'question.dart';
import 'question_copy.dart';

/// The day's shared question set (C-16, #123). Owner: Member C.
///
/// Stored once in Firestore at `daily/{date}` by the first player of the
/// day, and cached in SQLite (`daily_challenges`) so it plays offline once
/// it was loaded. Every player sees the same questions in the same order.
class DailyChallenge {
  const DailyChallenge({
    required this.date,
    required this.questions,
    required this.createdBy,
  });

  /// Number of questions in a new daily set (docs/FIRESTORE.md, 2.8).
  static const int questionCount = 10;

  /// The fewest questions the security rules accept for a daily set.
  static const int minQuestions = 5;

  /// Local calendar day, `yyyy-MM-dd`. Also the Firestore document id.
  final String date;

  /// The questions, already shuffled once.
  final List<QuestionCopy> questions;

  /// uid of the player who created the set.
  final String createdBy;

  /// The questions in the form the game plays.
  List<Question> toQuestions() => <Question>[
    for (final copy in questions)
      Question(
        id: copy.id,
        categoryId: copy.categoryId ?? 0,
        difficulty: copy.difficulty ?? 'medium',
        text: copy.text,
        options: copy.options,
        correctIndex: copy.correctIndex,
        source: QuestionSource.api,
      ),
  ];

  @override
  bool operator ==(Object other) {
    if (other is! DailyChallenge) return false;
    if (other.questions.length != questions.length) return false;
    for (var i = 0; i < questions.length; i++) {
      if (other.questions[i] != questions[i]) return false;
    }
    return other.date == date && other.createdBy == createdBy;
  }

  @override
  int get hashCode => Object.hash(date, createdBy, Object.hashAll(questions));

  @override
  String toString() => 'DailyChallenge($date, ${questions.length} questions)';
}

/// The `yyyy-MM-dd` id of the local calendar day that holds [time].
String dailyChallengeDateId(DateTime time) {
  final local = time.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return '${local.year.toString().padLeft(4, '0')}-$month-$day';
}

/// Start (inclusive) and end (exclusive) of the local day that holds
/// [time]. Built from calendar fields, so a daylight saving change still
/// gives the right day.
(DateTime start, DateTime end) localDayBounds(DateTime time) {
  final local = time.toLocal();
  return (
    DateTime(local.year, local.month, local.day),
    DateTime(local.year, local.month, local.day + 1),
  );
}

/// Turns a question from the API into the copy stored in a daily set.
QuestionCopy questionCopyOf(Question question, {String? categoryName}) =>
    QuestionCopy(
      id: question.id,
      text: question.text,
      options: List<String>.unmodifiable(question.options),
      correctIndex: question.correctIndex,
      categoryId: question.categoryId,
      categoryName: categoryName,
      difficulty: question.difficulty,
    );
