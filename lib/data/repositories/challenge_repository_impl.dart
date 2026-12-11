import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/models/challenge.dart';
import '../../domain/models/game_result.dart';
import '../../domain/models/question_copy.dart';
import '../../domain/repositories/challenge_repository.dart';
import '../remote/firebase/firestore_paths.dart';

/// [ChallengeRepository] on Firestore. Owner: Member D.
///
/// A challenge stores the exact question copies. [submitAttempt] accepts
/// the same attempt id again and rejects a different one.
class ChallengeRepositoryImpl implements ChallengeRepository {
  ChallengeRepositoryImpl(this._firestore);

  final FirebaseFirestore _firestore;

  /// Same cap as the listeners in docs/FIRESTORE.md, section 5.
  static const int listLimit = 30;

  @override
  Future<void> createChallenge(Challenge challenge) => _guard(() async {
    await _firestore
        .doc(FirestorePaths.challenge(challenge.challengeId))
        .set(_challengeMap(challenge));
  });

  @override
  Stream<List<Challenge>> watchIncoming(String uid) => _list('toUid', uid);

  @override
  Stream<List<Challenge>> watchSent(String uid) => _list('fromUid', uid);

  @override
  Future<Challenge?> getChallenge(String challengeId) => _guard(() async {
    final snap = await _firestore
        .doc(FirestorePaths.challenge(challengeId))
        .get();
    return snap.exists ? _challengeFrom(snap) : null;
  });

  @override
  Future<void> submitAttempt({
    required String challengeId,
    required String attemptId,
    required GameResult result,
  }) => _guard(() async {
    final challengeRef = _firestore.doc(FirestorePaths.challenge(challengeId));
    final attemptRef = _firestore.doc(
      FirestorePaths.attempt(challengeId, result.uid),
    );

    await _firestore.runTransaction((tx) async {
      final challenge = await tx.get(challengeRef);
      if (!challenge.exists) {
        throw const NoResults('This challenge no longer exists.');
      }
      final recorded = await tx.get(attemptRef);
      if (recorded.exists) {
        if (recorded.data()?['attemptId'] == attemptId) return;
        throw const Conflict('You have already played this challenge.');
      }

      tx
        ..set(attemptRef, <String, Object?>{
          'attemptId': attemptId,
          'uid': result.uid,
          'result': _resultMap(result),
          'createdAt': FieldValue.serverTimestamp(),
        })
        ..update(challengeRef, <String, Object?>{
          'toResult': _resultMap(result),
          'status': ChallengeStatus.completed.name,
          'completedAt': FieldValue.serverTimestamp(),
        });
    });
  });

  Stream<List<Challenge>> _list(String field, String uid) {
    return _firestore
        .collection(FirestorePaths.challenges)
        .where(field, isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(listLimit)
        .snapshots()
        .map((snap) => snap.docs.map(_challengeFrom).toList());
  }

  static Map<String, Object?> _challengeMap(Challenge challenge) =>
      <String, Object?>{
        'challengeId': challenge.challengeId,
        'fromUid': challenge.fromUid,
        'fromNickname': challenge.fromNickname,
        'toUid': challenge.toUid,
        'toNickname': challenge.toNickname,
        'questions': challenge.questions.map(_questionMap).toList(),
        'categoryName': challenge.categoryName,
        'difficulty': challenge.difficulty,
        'fromResult': _resultMap(challenge.fromResult),
        'toResult': challenge.toResult == null
            ? null
            : _resultMap(challenge.toResult!),
        'status': challenge.status.name,
        'createdAt': Timestamp.fromDate(challenge.createdAt),
        'completedAt': challenge.completedAt == null
            ? null
            : Timestamp.fromDate(challenge.completedAt!),
      };

  static Challenge _challengeFrom(DocumentSnapshot<Map<String, dynamic>> snap) {
    final data = snap.data() ?? const <String, dynamic>{};
    final questions = (data['questions'] as List<dynamic>? ?? const [])
        .map((item) => _questionFrom(item as Map<String, dynamic>))
        .toList();
    return Challenge(
      challengeId: data['challengeId'] as String? ?? snap.id,
      fromUid: data['fromUid'] as String? ?? '',
      fromNickname: data['fromNickname'] as String? ?? '',
      toUid: data['toUid'] as String? ?? '',
      toNickname: data['toNickname'] as String? ?? '',
      questions: questions,
      categoryName: data['categoryName'] as String?,
      difficulty: data['difficulty'] as String?,
      fromResult: _resultFrom(data['fromResult'] as Map<String, dynamic>),
      toResult: data['toResult'] == null
          ? null
          : _resultFrom(data['toResult'] as Map<String, dynamic>),
      status: data['status'] == ChallengeStatus.completed.name
          ? ChallengeStatus.completed
          : ChallengeStatus.pending,
      createdAt: _date(data['createdAt']),
      completedAt: data['completedAt'] == null
          ? null
          : _date(data['completedAt']),
    );
  }

  static Map<String, Object?> _questionMap(QuestionCopy question) =>
      <String, Object?>{
        'id': question.id,
        'text': question.text,
        'options': question.options,
        'correctIndex': question.correctIndex,
        'categoryId': question.categoryId,
        'categoryName': question.categoryName,
        'difficulty': question.difficulty,
      };

  static QuestionCopy _questionFrom(Map<String, dynamic> data) => QuestionCopy(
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

  static Map<String, Object?> _resultMap(GameResult result) =>
      <String, Object?>{
        'uid': result.uid,
        'nickname': result.nickname,
        'points': result.points,
        'correct': result.correct,
        'total': result.total,
        'timeTakenMs': result.timeTakenMs,
        'completedAt': Timestamp.fromDate(result.completedAt),
      };

  static GameResult _resultFrom(Map<String, dynamic> data) => GameResult(
    uid: data['uid'] as String? ?? '',
    nickname: data['nickname'] as String? ?? '',
    points: (data['points'] as num?)?.toInt() ?? 0,
    correct: (data['correct'] as num?)?.toInt() ?? 0,
    total: (data['total'] as num?)?.toInt() ?? 0,
    timeTakenMs: (data['timeTakenMs'] as num?)?.toInt() ?? 0,
    completedAt: _date(data['completedAt']),
  );

  static DateTime _date(Object? value) => switch (value) {
    final Timestamp timestamp => timestamp.toDate(),
    final DateTime date => date,
    _ => DateTime.fromMillisecondsSinceEpoch(0),
  };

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
