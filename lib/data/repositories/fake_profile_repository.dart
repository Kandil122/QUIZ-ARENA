import 'dart:async';

import '../../domain/models/player_profile.dart';
import '../../domain/repositories/profile_repository.dart';
import 'fake_social_data.dart';
import 'fake_social_stream.dart';

/// In-memory [ProfileRepository] for layouts and tests. Owner: Member D.
///
/// A taken nickname throws [StateError] until the shared
/// `ConflictException` (A-03, #85) exists.
class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository({Iterable<PlayerProfile> profiles = const []}) {
    profiles.forEach(_put);
  }

  /// Seeded with [FakeSocialData.players], for building screens.
  factory FakeProfileRepository.withSampleData() =>
      FakeProfileRepository(profiles: FakeSocialData.players);

  final Map<String, PlayerProfile> _profiles = {};

  /// nicknameLower → uid, like the `nicknames` collection.
  final Map<String, String> _nicknames = {};
  final StreamController<void> _changes = StreamController.broadcast();

  @override
  Future<bool> isNicknameAvailable(String nickname) async =>
      !_nicknames.containsKey(_key(nickname));

  @override
  Future<PlayerProfile> createProfile({
    required String uid,
    required String nickname,
  }) async {
    if (_nicknames.containsKey(_key(nickname))) {
      throw StateError('The nickname "${nickname.trim()}" is already taken.');
    }
    final profile = PlayerProfile(uid: uid, nickname: nickname.trim());
    _put(profile);
    _changes.add(null);
    return profile;
  }

  @override
  Future<PlayerProfile?> getProfile(String uid) async => _profiles[uid];

  @override
  Stream<PlayerProfile?> watchProfile(String uid) =>
      watchValue(_changes.stream, () => _profiles[uid]);

  @override
  Future<String?> findUidByNickname(String nickname) async =>
      _nicknames[_key(nickname)];

  @override
  Future<void> recordPlayedToday(String uid, DateTime localDate) async {
    final profile = _profiles[uid];
    if (profile == null) return;

    final today = _day(localDate);
    if (profile.lastPlayedDate == today) return;

    final yesterday = _day(localDate.subtract(const Duration(days: 1)));
    final streak = profile.lastPlayedDate == yesterday
        ? profile.dailyStreak + 1
        : 1;
    _profiles[uid] = profile.copyWith(
      dailyStreak: streak,
      bestDailyStreak: streak > profile.bestDailyStreak
          ? streak
          : profile.bestDailyStreak,
      lastPlayedDate: today,
    );
    _changes.add(null);
  }

  /// Adds a finished game to the player's stats. Called by
  /// `FakeLeaderboardRepository.submitScore`, like the real score
  /// transaction updates `profiles/{uid}`.
  void addGameStats(
    String uid, {
    required int points,
    required int correct,
    required int answered,
  }) {
    final profile = _profiles[uid];
    if (profile == null) return;
    _profiles[uid] = profile.copyWith(
      totalPoints: profile.totalPoints + points,
      gamesPlayed: profile.gamesPlayed + 1,
      totalCorrect: profile.totalCorrect + correct,
      totalAnswered: profile.totalAnswered + answered,
    );
    _changes.add(null);
  }

  /// All profiles, for the fake global leaderboard.
  Iterable<PlayerProfile> get all => _profiles.values;

  /// Notifies listeners when profile stats change.
  Stream<void> get changes => _changes.stream;

  /// Closes the change stream. Call from tests' tearDown.
  Future<void> dispose() => _changes.close();

  void _put(PlayerProfile profile) {
    _profiles[profile.uid] = profile;
    _nicknames[profile.nicknameLower] = profile.uid;
  }

  String _key(String nickname) => nickname.trim().toLowerCase();

  /// `yyyy-MM-dd` of the local calendar day.
  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
