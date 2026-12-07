import 'dart:math';

import '../../domain/models/question_copy.dart';
import '../../domain/models/shared_pack.dart';
import '../../domain/repositories/shared_pack_remote.dart';

/// In-memory [SharedPackRemote] for layouts and tests. Owner: Member D.
///
/// An unknown code throws [StateError] until the shared
/// `ValidationException` (A-03, #85) exists.
class FakeSharedPackRemote implements SharedPackRemote {
  FakeSharedPackRemote({Random? random, DateTime Function()? clock})
    : _random = random ?? Random(),
      _clock = clock ?? DateTime.now;

  final Random _random;
  final DateTime Function() _clock;

  /// shareCode → pack, like the `shared_packs` collection.
  final Map<String, SharedPack> _packs = {};

  @override
  Future<SharedPack> uploadPack({
    required String title,
    required String description,
    required String authorUid,
    required String authorNickname,
    required List<QuestionCopy> questions,
  }) async {
    // Like the real upload: pick a new code until one is free.
    var code = _newCode();
    while (_packs.containsKey(code)) {
      code = _newCode();
    }
    final pack = SharedPack(
      shareCode: code,
      title: title,
      description: description,
      authorUid: authorUid,
      authorNickname: authorNickname,
      questions: List.unmodifiable(questions),
      createdAt: _clock(),
    );
    _packs[code] = pack;
    return pack;
  }

  @override
  Future<SharedPack> downloadPack(String shareCode) async {
    final pack = _packs[shareCode.trim().toUpperCase()];
    if (pack == null) throw StateError('No pack with that code.');
    return pack;
  }

  String _newCode() {
    const alphabet = SharedPack.shareCodeAlphabet;
    return String.fromCharCodes(
      List.generate(
        SharedPack.shareCodeLength,
        (_) => alphabet.codeUnitAt(_random.nextInt(alphabet.length)),
      ),
    );
  }
}
