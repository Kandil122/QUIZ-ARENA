import '../../core/validation/pack_validators.dart';
import 'question.dart';

/// A custom question pack. Owner: Member C. Table: `question_packs`, with
/// its [questions] in `pack_questions`.
class QuestionPack {
  QuestionPack({
    required this.id,
    required this.title,
    required this.authorUid,
    required this.createdAt,
    required this.updatedAt,
    this.description = '',
    this.shareCode,
    this.isImported = false,
    List<PackQuestion> questions = const <PackQuestion>[],
  }) : questions = List<PackQuestion>.unmodifiable(questions);

  /// Reads a `question_packs` row. [questions] come from `pack_questions`.
  factory QuestionPack.fromMap(
    Map<String, Object?> map, {
    List<PackQuestion> questions = const <PackQuestion>[],
  }) => QuestionPack(
    id: map['id']! as String,
    title: map['title']! as String,
    description: map['description']! as String,
    authorUid: map['author_uid']! as String,
    shareCode: map['share_code'] as String?,
    isImported: map['is_imported'] == 1,
    createdAt: _readTime(map['created_at']),
    updatedAt: _readTime(map['updated_at']),
    questions: questions,
  );

  /// Minimum number of questions before a pack can be played (C-12).
  static const int minQuestionsToPlay = 5;

  final String id;
  final String title;
  final String description;
  final String authorUid;
  final String? shareCode;
  final bool isImported;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Ordered by [PackQuestion.position].
  final List<PackQuestion> questions;

  /// True when the pack has at least [minQuestionsToPlay] questions and
  /// every one of them passes [PackValidators] (C-12).
  bool get isPlayable => PackValidators.playable(this) == null;

  /// The questions as game [Question]s (`source = pack`).
  List<Question> toQuestions() =>
      questions.map((question) => question.toQuestion()).toList();

  /// The `question_packs` row. [questions] are saved separately.
  Map<String, Object?> toMap() => <String, Object?>{
    'id': id,
    'title': title,
    'description': description,
    'author_uid': authorUid,
    'share_code': shareCode,
    'is_imported': isImported ? 1 : 0,
    'created_at': createdAt.millisecondsSinceEpoch,
    'updated_at': updatedAt.millisecondsSinceEpoch,
  };

  QuestionPack copyWith({
    String? title,
    String? description,
    String? shareCode,
    bool? isImported,
    DateTime? updatedAt,
    List<PackQuestion>? questions,
  }) => QuestionPack(
    id: id,
    title: title ?? this.title,
    description: description ?? this.description,
    authorUid: authorUid,
    shareCode: shareCode ?? this.shareCode,
    isImported: isImported ?? this.isImported,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    questions: questions ?? this.questions,
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! QuestionPack) return false;
    if (other.questions.length != questions.length) return false;
    for (var i = 0; i < questions.length; i++) {
      if (other.questions[i] != questions[i]) return false;
    }
    return other.id == id &&
        other.title == title &&
        other.description == description &&
        other.authorUid == authorUid &&
        other.shareCode == shareCode &&
        other.isImported == isImported &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    description,
    authorUid,
    shareCode,
    isImported,
    createdAt,
    updatedAt,
    Object.hashAll(questions),
  );

  @override
  String toString() => 'QuestionPack($id, $title)';
}

/// One question of a [QuestionPack]. Owner: Member C. Table:
/// `pack_questions`.
class PackQuestion {
  PackQuestion({
    required this.id,
    required this.packId,
    required this.position,
    required this.text,
    required List<String> options,
    required this.correctIndex,
  }) : assert(options.length == 4, 'A question has exactly 4 options'),
       assert(correctIndex >= 0 && correctIndex < 4),
       options = List<String>.unmodifiable(options);

  factory PackQuestion.fromMap(Map<String, Object?> map) => PackQuestion(
    id: map['id']! as String,
    packId: map['pack_id']! as String,
    position: map['position']! as int,
    text: map['question_text']! as String,
    options: <String>[
      map['option_0']! as String,
      map['option_1']! as String,
      map['option_2']! as String,
      map['option_3']! as String,
    ],
    correctIndex: map['correct_index']! as int,
  );

  /// Pack questions use sentinel values for category and difficulty.
  static const int noCategoryId = 0;
  static const String noDifficulty = '';

  final String id;
  final String packId;
  final int position;
  final String text;
  final List<String> options;
  final int correctIndex;

  /// A game [Question] with `source = pack`. [Question.categoryId] and
  /// [Question.difficulty] are not nullable, so they get [noCategoryId] and
  /// [noDifficulty].
  Question toQuestion() => Question(
    id: id,
    categoryId: noCategoryId,
    difficulty: noDifficulty,
    text: text,
    options: options,
    correctIndex: correctIndex,
    source: QuestionSource.pack,
  );

  Map<String, Object?> toMap() => <String, Object?>{
    'id': id,
    'pack_id': packId,
    'position': position,
    'question_text': text,
    'option_0': options[0],
    'option_1': options[1],
    'option_2': options[2],
    'option_3': options[3],
    'correct_index': correctIndex,
  };

  PackQuestion copyWith({
    String? packId,
    int? position,
    String? text,
    List<String>? options,
    int? correctIndex,
  }) => PackQuestion(
    id: id,
    packId: packId ?? this.packId,
    position: position ?? this.position,
    text: text ?? this.text,
    options: options ?? this.options,
    correctIndex: correctIndex ?? this.correctIndex,
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! PackQuestion) return false;
    for (var i = 0; i < 4; i++) {
      if (other.options[i] != options[i]) return false;
    }
    return other.id == id &&
        other.packId == packId &&
        other.position == position &&
        other.text == text &&
        other.correctIndex == correctIndex;
  }

  @override
  int get hashCode => Object.hash(
    id,
    packId,
    position,
    text,
    Object.hashAll(options),
    correctIndex,
  );

  @override
  String toString() => 'PackQuestion($packId #$position)';
}

DateTime _readTime(Object? value) =>
    DateTime.fromMillisecondsSinceEpoch(value! as int, isUtc: true);
