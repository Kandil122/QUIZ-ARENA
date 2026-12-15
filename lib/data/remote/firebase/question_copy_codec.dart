import '../../../domain/models/question_copy.dart';

/// Reads and writes the `QuestionCopy` map shared by `challenges`, `daily`
/// and `shared_packs` (docs/FIRESTORE.md, "Shared value types").
/// Owner: Member D.
abstract final class QuestionCopyCodec {
  static Map<String, Object?> toMap(QuestionCopy question) => <String, Object?>{
    'id': question.id,
    'text': question.text,
    'options': question.options,
    'correctIndex': question.correctIndex,
    'categoryId': question.categoryId,
    'categoryName': question.categoryName,
    'difficulty': question.difficulty,
  };

  static QuestionCopy fromMap(Map<String, dynamic> data) => QuestionCopy(
    id: data['id'] as String? ?? '',
    text: data['text'] as String? ?? '',
    options: (data['options'] as List<dynamic>? ?? const <dynamic>[])
        .map((option) => option as String)
        .toList(),
    correctIndex: (data['correctIndex'] as num?)?.toInt() ?? 0,
    categoryId: (data['categoryId'] as num?)?.toInt(),
    categoryName: data['categoryName'] as String?,
    difficulty: data['difficulty'] as String?,
  );

  static List<QuestionCopy> listFrom(Object? value) =>
      (value as List<dynamic>? ?? const <dynamic>[])
          .map((item) => fromMap(item as Map<String, dynamic>))
          .toList();
}
