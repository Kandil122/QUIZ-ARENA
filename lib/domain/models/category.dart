/// A trivia category, for example "Geography".
///
/// The field list follows the team contract (section 3.4): id, name and an
/// optional question count. Decoding from the API is added by Member A (A-10).
class Category {
  const Category({required this.id, required this.name, this.questionCount});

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
