/// A trivia category, for example "Geography".
///
/// Includes an optional question count and decodes url3986 API names.
class Category {
  const Category({required this.id, required this.name, this.questionCount});

  factory Category.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final questionCount = json['question_count'];

    if (id is! int || name is! String) {
      throw const FormatException('Invalid trivia category.');
    }
    if (questionCount != null && questionCount is! int) {
      throw const FormatException('Invalid trivia category question count.');
    }

    return Category(
      id: id,
      name: Uri.decodeComponent(name),
      questionCount: questionCount is int ? questionCount : null,
    );
  }

  final int id;
  final String name;
  final int? questionCount;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Category &&
          other.id == id &&
          other.name == name &&
          other.questionCount == questionCount;

  @override
  int get hashCode => Object.hash(id, name, questionCount);

  @override
  String toString() => 'Category($id, $name)';
}
