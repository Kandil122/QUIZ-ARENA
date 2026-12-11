import '../../domain/repositories/profile_repository.dart';
import '../../domain/streak_rules.dart';

/// Remembers the daily streak on the phone, then writes it for a registered
/// player when the network is available. Owner: Member D.
///
/// Guests never leave the phone. An offline game stays in [local] with
/// [needsSync] until [sync].
class DailyStreakKeeper {
  DailyStreakKeeper({required this._profiles, StreakState? stored})
    : local = stored ?? const StreakState();

  final ProfileRepository _profiles;
  StreakState local;
  bool needsSync = false;

  /// Home (A-15) listens to this for a registered player.
  Stream<int> watchStreak(String uid) => _profiles.watchStreak(uid);

  Future<StreakState> recordFinishedGame({
    required String? uid,
    required bool isGuest,
    required DateTime localNow,
    required bool online,
  }) async {
    local = nextStreak(local, localNow);
    if (isGuest || uid == null) {
      needsSync = false;
      return local;
    }
    if (!online) {
      needsSync = true;
      return local;
    }
    try {
      await _profiles.recordPlayedToday(uid, localNow);
      needsSync = false;
    } on Exception {
      // The phone already has the new streak. Sync writes it later.
      needsSync = true;
    }
    return local;
  }

  /// Writes the stored day once the connection is back.
  Future<void> sync(String uid) async {
    final played = local.lastPlayedDate;
    if (!needsSync || played == null) return;
    final parts = played.split('-');
    await _profiles.recordPlayedToday(
      uid,
      DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2])),
    );
    needsSync = false;
  }
}
