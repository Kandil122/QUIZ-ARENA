import '../models/player_profile.dart';

/// Player profiles and unique nicknames. Owner: Member D.
///
/// Implemented with Firestore in D-08 (#56): `profiles/{uid}` and the
/// `nicknames/{nicknameLower}` reservation documents.
abstract interface class ProfileRepository {
  /// True if nobody has reserved [nickname] yet (case-insensitive).
  Future<bool> isNicknameAvailable(String nickname);

  /// Reserves [nickname] and creates the profile in one transaction, so two
  /// phones can never get the same nickname.
  ///
  /// Throws `Conflict` (A-03) if the nickname is already taken.
  Future<PlayerProfile> createProfile({
    required String uid,
    required String nickname,
  });

  /// The profile, or null if [uid] has none (guests never do).
  Future<PlayerProfile?> getProfile(String uid);

  /// Emits the profile at once, then on every change (score uploads,
  /// streak updates).
  Stream<PlayerProfile?> watchProfile(String uid);

  /// The daily streak for Home. Guests have no profile, so this stays 0.
  Stream<int> watchStreak(String uid);

  /// The uid that owns [nickname], or null. Used to challenge a friend.
  Future<String?> findUidByNickname(String nickname);

  /// Updates the daily streak after a finished game (D-18):
  /// same day → no change, the day after → +1, otherwise → back to 1.
  /// Safe to retry.
  Future<void> recordPlayedToday(String uid, DateTime localDate);
}
