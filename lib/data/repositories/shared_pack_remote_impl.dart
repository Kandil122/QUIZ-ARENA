import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/errors/app_exception.dart';
import '../../core/validation/pack_validators.dart';
import '../../domain/models/question_copy.dart';
import '../../domain/models/shared_pack.dart';
import '../../domain/repositories/shared_pack_remote.dart';
import '../remote/firebase/firestore_paths.dart';
import '../remote/firebase/question_copy_codec.dart';

/// [SharedPackRemote] on Firestore: `shared_packs/{shareCode}`.
/// Owner: Member D.
///
/// [uploadPack] picks a random code and creates the document in a
/// transaction only if that code is still free. On a collision it tries a
/// new code, so two packs can never share one. Shared packs never change.
class SharedPackRemoteImpl implements SharedPackRemote {
  SharedPackRemoteImpl(this._firestore, {Random? random})
    : _random = random ?? Random.secure();

  final FirebaseFirestore _firestore;
  final Random _random;

  /// 31^6 ≈ 887 million codes, so even one collision is rare. This only
  /// stops an endless loop if something is badly wrong.
  static const int maxCodeAttempts = 5;

  static const String _notFound = 'No pack with that code.';

  @override
  Future<SharedPack> uploadPack({
    required String title,
    required String description,
    required String authorUid,
    required String authorNickname,
    required List<QuestionCopy> questions,
  }) => _guard(() async {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) {
      throw const Validation('Give the pack a title before sharing it.');
    }
    if (questions.isEmpty) {
      throw const Validation('Add at least one question before sharing.');
    }
    if (questions.length > PackValidators.maxQuestions) {
      throw const Validation(
        'A shared pack can have at most ${PackValidators.maxQuestions} '
        'questions.',
      );
    }

    for (var attempt = 0; attempt < maxCodeAttempts; attempt++) {
      final code = _newCode();
      final ref = _firestore.doc(FirestorePaths.sharedPack(code));
      final created = await _firestore.runTransaction((tx) async {
        final existing = await tx.get(ref);
        if (existing.exists) return false;
        tx.set(ref, <String, Object?>{
          'shareCode': code,
          'title': trimmedTitle,
          'description': description.trim(),
          'authorUid': authorUid,
          'authorNickname': authorNickname,
          'questions': questions.map(QuestionCopyCodec.toMap).toList(),
          'questionCount': questions.length,
          'createdAt': FieldValue.serverTimestamp(),
        });
        return true;
      });
      if (created) {
        return SharedPack(
          shareCode: code,
          title: trimmedTitle,
          description: description.trim(),
          authorUid: authorUid,
          authorNickname: authorNickname,
          questions: List.unmodifiable(questions),
          createdAt: DateTime.now(),
        );
      }
    }
    throw const Conflict('Could not create a share code. Please try again.');
  });

  @override
  Future<SharedPack> downloadPack(String shareCode) => _guard(() async {
    final code = shareCode.trim().toUpperCase();
    if (!isValidCode(code)) throw const NoResults(_notFound);

    final snap = await _firestore.doc(FirestorePaths.sharedPack(code)).get();
    final data = snap.data();
    if (!snap.exists || data == null) throw const NoResults(_notFound);
    return _packFrom(code, data);
  });

  /// True when [code] has the length and letters of a share code. Anything
  /// else can't exist, so it is not looked up at all.
  static bool isValidCode(String code) =>
      code.length == SharedPack.shareCodeLength &&
      code.split('').every(SharedPack.shareCodeAlphabet.contains);

  String _newCode() {
    const alphabet = SharedPack.shareCodeAlphabet;
    return String.fromCharCodes(
      List.generate(
        SharedPack.shareCodeLength,
        (_) => alphabet.codeUnitAt(_random.nextInt(alphabet.length)),
      ),
    );
  }

  static SharedPack _packFrom(String code, Map<String, dynamic> data) {
    final createdAt = data['createdAt'];
    return SharedPack(
      shareCode: data['shareCode'] as String? ?? code,
      title: data['title'] as String? ?? '',
      description: data['description'] as String? ?? '',
      authorUid: data['authorUid'] as String? ?? '',
      authorNickname: data['authorNickname'] as String? ?? '',
      questions: List.unmodifiable(
        QuestionCopyCodec.listFrom(data['questions']),
      ),
      createdAt: createdAt is Timestamp
          ? createdAt.toDate()
          : DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AppException {
      rethrow;
    } on FirebaseException catch (error, stackTrace) {
      Error.throwWithStackTrace(AppException.fromError(error), stackTrace);
    }
  }
}
