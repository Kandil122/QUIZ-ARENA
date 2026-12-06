/// A full, self-contained copy of one question, stored inside challenges,
/// daily challenges and shared packs. Owner: Member D.
///
/// It never depends on the API or on anyone's local cache, so every player
/// sees exactly the same text and option order.
class QuestionCopy {
  const QuestionCopy({
    required this.id,
    required this.text,
    required this.options,
    required this.correctIndex,
    this.categoryId,
    this.categoryName,
    this.difficulty,
  });

  /// Stable id, the same as the local `Question.id`.
  final String id;

  /// Already decoded (no URL encoding).
  final String text;

  /// Exactly 4 options, already shuffled once.
  final List<String> options;

  /// Index of the correct option in [options], 0–3.
  final int correctIndex;

  /// Null for custom-pack questions.
  final int? categoryId;
  final String? categoryName;

  /// `easy`, `medium` or `hard`, or null for custom packs.
  final String? difficulty;

  @override
  bool operator ==(Object other) {
    if (other is! QuestionCopy) return false;
    if (other.options.length != options.length) return false;
    for (var i = 0; i < options.length; i++) {
      if (other.options[i] != options[i]) return false;
    }
    return other.id == id &&
        other.text == text &&
        other.correctIndex == correctIndex &&
        other.categoryId == categoryId &&
        other.categoryName == categoryName &&
        other.difficulty == difficulty;
  }

  @override
  int get hashCode => Object.hash(
    id,
    text,
    Object.hashAll(options),
    correctIndex,
    categoryId,
    categoryName,
    difficulty,
  );

  @override
  String toString() => 'QuestionCopy($id)';
}
