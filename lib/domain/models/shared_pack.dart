import 'question_copy.dart';

/// A custom question pack shared by a code: `shared_packs/{shareCode}`.
/// Owner: Member D.
///
/// A shared pack never changes. Editing a pack and sharing it again
/// creates a new code, so a friend's imported copy stays the same.
class SharedPack {
  const SharedPack({
    required this.shareCode,
    required this.title,
    required this.description,
    required this.authorUid,
    required this.authorNickname,
    required this.questions,
    required this.createdAt,
  });

  /// 6 characters from [shareCodeAlphabet].
  final String shareCode;
  final String title;
  final String description;
  final String authorUid;
  final String authorNickname;

  /// Category and difficulty are null for custom questions.
  final List<QuestionCopy> questions;
  final DateTime createdAt;

  int get questionCount => questions.length;

  /// Length of every share code.
  static const int shareCodeLength = 6;

  /// Letters and digits used in share codes. 0/O and 1/I/L are left out
  /// so a code read aloud or typed by hand can't be misread.
  static const String shareCodeAlphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

  @override
  String toString() => 'SharedPack($shareCode, $title, $questionCount q)';
}
