import '../models/question_copy.dart';
import '../models/shared_pack.dart';

/// Sharing custom question packs by code. Owner: Member D.
///
/// Implemented with Firestore in D-14 (#62). C's pack screens (C-13) use
/// it to share and import packs; imported packs are then saved locally.
abstract interface class SharedPackRemote {
  /// Uploads a snapshot of the pack and returns it with its new
  /// 6-character share code.
  Future<SharedPack> uploadPack({
    required String title,
    required String description,
    required String authorUid,
    required String authorNickname,
    required List<QuestionCopy> questions,
  });

  /// Downloads the pack with [shareCode] (case-insensitive).
  ///
  /// Throws `ValidationException` (A-03) with "No pack with that code" if
  /// there is none.
  Future<SharedPack> downloadPack(String shareCode);
}
