import 'dart:math';

/// Where a question came from.
enum QuestionSource { api, pack }

/// One multiple-choice trivia question with 4 options (a test checks this,
/// because a const constructor cannot check a list length).
///
/// [difficulty] is 'easy', 'medium' or 'hard'. [fromJson] decodes the API's
/// url3986 fields and shuffles the correct answer with three incorrect ones.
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

  factory Question.fromJson(
    Map<String, dynamic> json, {
    required int categoryId,
    Random? random,
  }) {
    String decodeField(String key) {
      final value = json[key];
      if (value is! String) {
        throw FormatException('Trivia question is missing "$key".');
      }
      return Uri.decodeComponent(value);
    }

    final text = decodeField('question');
    final difficulty = decodeField('difficulty');
    final correctAnswer = decodeField('correct_answer');
    final incorrectAnswers = json['incorrect_answers'];
    if (incorrectAnswers is! List || incorrectAnswers.length != 3) {
      throw const FormatException(
        'A multiple-choice trivia question must have three incorrect answers.',
      );
    }

    final shuffledAnswers = <(String, bool)>[
      for (final answer in incorrectAnswers)
        if (answer is String)
          (Uri.decodeComponent(answer), false)
        else
          throw const FormatException('Invalid trivia answer.'),
      (correctAnswer, true),
    ]..shuffle(random);
    final options = shuffledAnswers
        .map((answer) => answer.$1)
        .toList(growable: false);

    return Question(
      id: 'opentdb-$categoryId-${Uri.encodeComponent(text)}',
      categoryId: categoryId,
      difficulty: difficulty,
      text: text,
      options: options,
      correctIndex: shuffledAnswers.indexWhere((answer) => answer.$2),
      source: QuestionSource.api,
    );
  }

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
