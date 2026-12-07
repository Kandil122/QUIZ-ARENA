/// Firestore collection and document paths for Quiz Arena.
///
/// Owner: Member D. This is the single place where path strings live, so the
/// data model in `docs/FIRESTORE.md` and the code cannot drift apart.
/// Never type a Firestore path string anywhere else.
abstract final class FirestorePaths {
  // Top-level collections
  static const String profiles = 'profiles';
  static const String nicknames = 'nicknames';
  static const String scores = 'scores';
  static const String weekly = 'weekly';
  static const String challenges = 'challenges';
  static const String sharedPacks = 'shared_packs';
  static const String daily = 'daily';

  // Sub-collections
  static const String entries = 'entries';
  static const String attempts = 'attempts';

  /// `profiles/{uid}`
  static String profile(String uid) => '$profiles/$uid';

  /// `nicknames/{nicknameLower}`: the nickname is lower-cased here so a
  /// caller can never reserve "Adham" and "adham" as two different names.
  static String nickname(String nickname) =>
      '$nicknames/${nickname.trim().toLowerCase()}';

  /// `scores/{scoreId}`
  static String score(String scoreId) => '$scores/$scoreId';

  /// `weekly/{weekId}/entries`, for example `weekly/2026-W49/entries`
  static String weeklyEntries(String weekId) => '$weekly/$weekId/$entries';

  /// `weekly/{weekId}/entries/{uid}`
  static String weeklyEntry(String weekId, String uid) =>
      '${weeklyEntries(weekId)}/$uid';

  /// `challenges/{challengeId}`
  static String challenge(String challengeId) => '$challenges/$challengeId';

  /// `challenges/{challengeId}/attempts/{uid}`
  static String attempt(String challengeId, String uid) =>
      '${challenge(challengeId)}/$attempts/$uid';

  /// `shared_packs/{shareCode}`: share codes are stored upper-case.
  static String sharedPack(String shareCode) =>
      '$sharedPacks/${shareCode.trim().toUpperCase()}';

  /// `daily/{yyyy-MM-dd}`
  static String dailyChallenge(String date) => '$daily/$date';
}
