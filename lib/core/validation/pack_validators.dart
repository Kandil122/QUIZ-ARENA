import '../../domain/models/question_pack.dart';

/// Rules for custom question packs. Owner: Member C (C-12, #45).
///
/// Every method returns an error message for the player, or null when the
/// value is fine. The pack editor shows these messages inline, and
/// `PackRepositoryImpl` runs [pack] again before anything is stored, so an
/// invalid question can never be saved or played.
///
/// Options are compared trimmed and ignoring capital letters, so "Cairo"
/// and " cairo " count as the same answer.
abstract final class PackValidators {
  /// Every question has exactly this many options.
  static const int optionCount = 4;

  /// A pack can be saved with fewer questions, but needs this many to play.
  static const int minQuestionsToPlay = QuestionPack.minQuestionsToPlay;

  static const int minQuestionsToSave = 1;
  static const int maxQuestions = 50;
  static const int titleMaxLength = 60;
  static const int descriptionMaxLength = 200;
  static const int questionMaxLength = 200;
  static const int optionMaxLength = 80;

  /// The pack title: required, at most [titleMaxLength] characters.
  static String? title(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Give the pack a title.';
    if (text.length > titleMaxLength) {
      return 'Keep the title under ${titleMaxLength + 1} characters.';
    }
    return null;
  }

  /// The description is optional, at most [descriptionMaxLength] characters.
  static String? description(String? value) {
    if ((value ?? '').trim().length > descriptionMaxLength) {
      return 'Keep the description under ${descriptionMaxLength + 1} '
          'characters.';
    }
    return null;
  }

  /// The question text: required, at most [questionMaxLength] characters.
  static String? questionText(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Write the question.';
    if (text.length > questionMaxLength) {
      return 'Keep the question under ${questionMaxLength + 1} characters.';
    }
    return null;
  }

  /// One error (or null) for each option, in the same order as [options].
  ///
  /// An option is wrong when it is empty, too long, or the same as an
  /// option above it. A missing option (fewer than [optionCount]) counts as
  /// empty, so the list always has [optionCount] entries.
  static List<String?> optionErrors(List<String> options) {
    final seen = <String, int>{};
    return <String?>[
      for (var i = 0; i < optionCount; i++)
        _optionError(i < options.length ? options[i] : '', i, seen),
    ];
  }

  static String? _optionError(String value, int index, Map<String, int> seen) {
    final text = value.trim();
    if (text.isEmpty) return 'Fill in this option.';
    if (text.length > optionMaxLength) {
      return 'Keep this option under ${optionMaxLength + 1} characters.';
    }
    final key = text.toLowerCase();
    final first = seen[key];
    if (first != null) return 'Same as option ${optionLabel(first)}.';
    seen[key] = index;
    return null;
  }

  /// The first problem with the options, or null. Also fails when there
  /// are more than [optionCount] options.
  static String? options(List<String> options) {
    if (options.length > optionCount) {
      return 'A question has exactly $optionCount options.';
    }
    for (final error in optionErrors(options)) {
      if (error != null) return error;
    }
    return null;
  }

  /// Exactly one option is correct: [index] must point at one of the
  /// [optionCount] options.
  static String? correctIndex(int? index) {
    if (index == null || index < 0 || index >= optionCount) {
      return 'Mark the correct answer.';
    }
    return null;
  }

  /// The first problem with one question, or null when it can be saved.
  static String? question({
    required String text,
    required List<String> options,
    required int? correctIndex,
  }) =>
      questionText(text) ??
      PackValidators.options(options) ??
      PackValidators.correctIndex(correctIndex);

  /// Same as [question], for a stored [PackQuestion].
  static String? packQuestion(PackQuestion question) => PackValidators.question(
    text: question.text,
    options: question.options,
    correctIndex: question.correctIndex,
  );

  /// How many questions a pack may be saved with: 1 to [maxQuestions].
  static String? questionCount(int count) {
    if (count < minQuestionsToSave) return 'Add at least one question.';
    if (count > maxQuestions) {
      return 'A pack can have at most $maxQuestions questions.';
    }
    return null;
  }

  /// The first problem that stops [pack] from being saved, or null.
  /// Question errors name the question, such as "Question 3: Write the
  /// question."
  static String? pack(QuestionPack pack) {
    final error =
        title(pack.title) ??
        description(pack.description) ??
        questionCount(pack.questions.length);
    if (error != null) return error;
    for (var i = 0; i < pack.questions.length; i++) {
      final questionError = packQuestion(pack.questions[i]);
      if (questionError != null) return 'Question ${i + 1}: $questionError';
    }
    return null;
  }

  /// The first problem that stops [pack] from being played, or null: it
  /// must be valid and have at least [minQuestionsToPlay] questions.
  static String? playable(QuestionPack pack) {
    final count = pack.questions.length;
    if (count < minQuestionsToPlay) {
      return 'Add at least $minQuestionsToPlay questions to play this pack.';
    }
    return PackValidators.pack(pack);
  }
}

/// "A", "B", "C" or "D".
String optionLabel(int index) => String.fromCharCode(0x41 + index);
