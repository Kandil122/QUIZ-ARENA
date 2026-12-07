/// Where a question came from.
enum QuestionSource { api, pack }

/// One multiple-choice trivia question with 4 options (a test checks this,
/// because a const constructor cannot check a list length).
///
/// The field list follows the team contract (section 3.4). [difficulty] is
/// 'easy', 'medium' or 'hard'. Decoding from the API is added by Member A
/// (A-10).
class Question {
  const Question({
    required this.id,
    required this.categoryId,
    required this.difficulty,
    required this.text,
    required this.options,
    required this.correctIndex,
    required this.source,
  }) : assert(correctIndex >= 0 && correctIndex < 4);

  final String id;
  final int categoryId;
  final String difficulty;
  final String text;
  final List<String> options;
  final int correctIndex;
  final QuestionSource source;

  String get correctAnswer => options[correctIndex];

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Question) return false;
    if (other.options.length != options.length) return false;
    for (var i = 0; i < options.length; i++) {
      if (other.options[i] != options[i]) return false;
    }
    return other.id == id &&
        other.categoryId == categoryId &&
        other.difficulty == difficulty &&
        other.text == text &&
        other.correctIndex == correctIndex &&
        other.source == source;
  }

  @override
  int get hashCode => Object.hash(
    id,
    categoryId,
    difficulty,
    text,
    Object.hashAll(options),
    correctIndex,
    source,
  );

  @override
  String toString() => 'Question($id)';
}
