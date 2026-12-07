import '../models/question_pack.dart';

/// Custom question packs, stored locally. Owner: Member C.
/// Used by: C (Packs screens) and B (pack games).
///
/// Backed by the `question_packs` and `pack_questions` tables. Errors are
/// thrown as `AppException`s: `NoResults` when a pack or share code does
/// not exist, `Storage` for database errors.
abstract class PackRepository {
  /// All local packs (created and imported), most recently updated first.
  Future<List<QuestionPack>> list();

  /// The pack with its questions, or null if there is none with that id.
  Future<QuestionPack?> get(String id);

  /// Saves a new pack with its questions and returns it as stored.
  Future<QuestionPack> create(QuestionPack pack);

  /// Replaces the pack and all its questions, and returns it as stored.
  /// Throws `NoResults` if the pack does not exist.
  Future<QuestionPack> update(QuestionPack pack);

  /// Deletes the pack and its questions. Unknown ids are ignored.
  Future<void> delete(String id);

  /// Uploads a snapshot of the pack (D's `SharedPackRemote`) and returns
  /// its 6-character share code, which is also saved on the local pack.
  Future<String> share(String id);

  /// Downloads the pack shared under [code], saves it locally as imported
  /// and returns it. Throws `NoResults` if no pack has that code.
  Future<QuestionPack> importByCode(String code);
}
