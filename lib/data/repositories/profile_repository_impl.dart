import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/errors/app_exception.dart';
import '../../core/validation/profile_validators.dart';
import '../../domain/models/player_profile.dart';
import '../../domain/repositories/profile_repository.dart';
import '../remote/firebase/firestore_paths.dart';

/// [ProfileRepository] on Firestore. Owner: Member D.
///
/// [createProfile] reserves `nicknames/{nicknameLower}` and writes
/// `profiles/{uid}` in one transaction, so two players cannot take the same
/// nickname at the same time.
class ProfileRepositoryImpl implements ProfileRepository {
  ProfileRepositoryImpl(this._firestore);

  final FirebaseFirestore _firestore;

  @override
  Future<bool> isNicknameAvailable(String nickname) => _guard(() async {
    final snap = await _firestore.doc(FirestorePaths.nickname(nickname)).get();
    return !snap.exists;
  });

  @override
  Future<PlayerProfile> createProfile({
    required String uid,
    required String nickname,
  }) => _guard(() async {
    final message = ProfileValidators.nickname(nickname);
    if (message != null) throw Validation(message);

    final trimmed = nickname.trim();
    final nicknameRef = _firestore.doc(FirestorePaths.nickname(trimmed));
    final profileRef = _firestore.doc(FirestorePaths.profile(uid));

    return _firestore.runTransaction((tx) async {
      final reserved = await tx.get(nicknameRef);
      if (reserved.exists) {
        throw Conflict('The nickname "$trimmed" is already taken.');
      }
      final existing = await tx.get(profileRef);
      if (existing.exists) {
        throw const Conflict('This account already has a profile.');
      }

      tx
        ..set(nicknameRef, <String, Object?>{
          'uid': uid,
          'nickname': trimmed,
          'createdAt': FieldValue.serverTimestamp(),
        })
        ..set(profileRef, <String, Object?>{
          'uid': uid,
          'nickname': trimmed,
          'nicknameLower': trimmed.toLowerCase(),
          'createdAt': FieldValue.serverTimestamp(),
          'totalPoints': 0,
          'gamesPlayed': 0,
          'totalCorrect': 0,
          'totalAnswered': 0,
          'dailyStreak': 0,
          'bestDailyStreak': 0,
        });
      return PlayerProfile(uid: uid, nickname: trimmed);
    });
  });

  @override
  Future<PlayerProfile?> getProfile(String uid) => _guard(() async {
    final snap = await _firestore.doc(FirestorePaths.profile(uid)).get();
    return snap.exists ? _profileFrom(snap) : null;
  });

  @override
  Stream<PlayerProfile?> watchProfile(String uid) => _firestore
      .doc(FirestorePaths.profile(uid))
      .snapshots()
      .map((snap) => snap.exists ? _profileFrom(snap) : null);

  @override
  Future<String?> findUidByNickname(String nickname) => _guard(() async {
    final snap = await _firestore.doc(FirestorePaths.nickname(nickname)).get();
    return snap.data()?['uid'] as String?;
  });

  @override
  Future<void> recordPlayedToday(String uid, DateTime localDate) =>
      _guard(() async {
        final today = _day(localDate);
        final ref = _firestore.doc(FirestorePaths.profile(uid));
        await _firestore.runTransaction((tx) async {
          final snap = await tx.get(ref);
          if (!snap.exists) return;

          final profile = _profileFrom(snap);
          if (profile.lastPlayedDate == today) return;

          final yesterday = _day(localDate.subtract(const Duration(days: 1)));
          final streak = profile.lastPlayedDate == yesterday
              ? profile.dailyStreak + 1
              : 1;
          tx.update(ref, <String, Object?>{
            'dailyStreak': streak,
            'bestDailyStreak': streak > profile.bestDailyStreak
                ? streak
                : profile.bestDailyStreak,
            'lastPlayedDate': today,
          });
        });
      });

  static PlayerProfile _profileFrom(
    DocumentSnapshot<Map<String, dynamic>> snap,
  ) {
    final data = snap.data() ?? const <String, dynamic>{};
    return PlayerProfile(
      uid: data['uid'] as String? ?? snap.id,
      nickname: data['nickname'] as String? ?? '',
      totalPoints: _int(data['totalPoints']),
      gamesPlayed: _int(data['gamesPlayed']),
      totalCorrect: _int(data['totalCorrect']),
      totalAnswered: _int(data['totalAnswered']),
      dailyStreak: _int(data['dailyStreak']),
      bestDailyStreak: _int(data['bestDailyStreak']),
      lastPlayedDate: data['lastPlayedDate'] as String?,
    );
  }

  static int _int(Object? value) => value is num ? value.toInt() : 0;

  /// `yyyy-MM-dd` of the local calendar day.
  static String _day(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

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
