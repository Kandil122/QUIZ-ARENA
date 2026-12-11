import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/models/leaderboard_entry.dart';
import '../../domain/models/score_submission.dart';
import '../../domain/repositories/leaderboard_repository.dart';
import '../remote/firebase/firestore_paths.dart';

/// [LeaderboardRepository] on Firestore. Owner: Member D.
///
/// [submitScore] counts a `scoreId` once. Global order is `totalPoints`,
/// weekly order is `bestPoints`. Both use the automatic single-field
/// indexes in docs/FIRESTORE.md, section 4.
class LeaderboardRepositoryImpl implements LeaderboardRepository {
  LeaderboardRepositoryImpl(this._firestore);

  final FirebaseFirestore _firestore;

  @override
  Stream<List<LeaderboardEntry>> watchGlobal({int limit = 50}) {
    return _firestore
        .collection(FirestorePaths.profiles)
        .orderBy('totalPoints', descending: true)
        .limit(limit)
        .snapshots()
        .map(_ranked);
  }

  @override
  Stream<List<LeaderboardEntry>> watchWeekly(String weekId, {int limit = 50}) {
    return _firestore
        .collection(FirestorePaths.weeklyEntries(weekId))
        .orderBy('bestPoints', descending: true)
        .limit(limit)
        .snapshots()
        .map(_ranked);
  }

  @override
  Future<void> submitScore(ScoreSubmission score) => _guard(() async {
    final scoreRef = _firestore.doc(FirestorePaths.score(score.scoreId));
    final profileRef = _firestore.doc(FirestorePaths.profile(score.uid));
    final weekRef = _firestore.doc(
      FirestorePaths.weeklyEntry(score.weekId, score.uid),
    );

    await _firestore.runTransaction((tx) async {
      final existing = await tx.get(scoreRef);
      if (existing.exists) return;

      final profile = await tx.get(profileRef);
      if (!profile.exists) {
        throw const NoResults('This player has no profile.');
      }
      final week = await tx.get(weekRef);
      final previous = week.data()?['bestPoints'];
      final bestPoints = previous is num ? previous.toInt() : null;

      tx
        ..set(scoreRef, <String, Object?>{
          'scoreId': score.scoreId,
          'uid': score.uid,
          'nickname': score.nickname,
          'matchId': score.matchId,
          'mode': score.mode.name,
          'points': score.points,
          'correct': score.correct,
          'total': score.total,
          'categoryId': score.categoryId,
          'difficulty': score.difficulty,
          'weekId': score.weekId,
          'playedAt': Timestamp.fromDate(score.playedAt),
          'createdAt': FieldValue.serverTimestamp(),
        })
        ..update(profileRef, <String, Object?>{
          'totalPoints': FieldValue.increment(score.points),
          'gamesPlayed': FieldValue.increment(1),
          'totalCorrect': FieldValue.increment(score.correct),
          'totalAnswered': FieldValue.increment(score.total),
          'lastScoreAt': FieldValue.serverTimestamp(),
        });
      // A later, lower game still counts on the global board, but the
      // weekly row keeps the higher score (D-11).
      if (bestPoints == null || score.points > bestPoints) {
        tx.set(weekRef, <String, Object?>{
          'uid': score.uid,
          'nickname': score.nickname,
          'bestPoints': score.points,
          'bestScoreId': score.scoreId,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  });

  static List<LeaderboardEntry> _ranked(
    QuerySnapshot<Map<String, dynamic>> snap,
  ) {
    return LeaderboardEntry.ranked(
      snap.docs.map((doc) {
        final data = doc.data();
        final points = data['totalPoints'] ?? data['bestPoints'];
        return (
          uid: data['uid'] as String? ?? doc.id,
          nickname: data['nickname'] as String? ?? '',
          points: points is num ? points.toInt() : 0,
        );
      }),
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
