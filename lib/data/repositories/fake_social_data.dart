import '../../domain/models/player_profile.dart';

/// Sample social data for building screens with `useFakes`.
/// Owner: Member D.
abstract final class FakeSocialData {
  /// Registered players shown on the fake leaderboards.
  static const List<PlayerProfile> players = [
    PlayerProfile(
      uid: 'sample-1',
      nickname: 'NileNinja',
      totalPoints: 18450,
      gamesPlayed: 62,
      totalCorrect: 471,
      totalAnswered: 620,
      dailyStreak: 9,
      bestDailyStreak: 14,
    ),
    PlayerProfile(
      uid: 'sample-2',
      nickname: 'QuizPharaoh',
      totalPoints: 16120,
      gamesPlayed: 55,
      totalCorrect: 402,
      totalAnswered: 550,
      dailyStreak: 4,
      bestDailyStreak: 11,
    ),
    PlayerProfile(
      uid: 'sample-3',
      nickname: 'TriviaTarek',
      totalPoints: 12980,
      gamesPlayed: 47,
      totalCorrect: 329,
      totalAnswered: 470,
      dailyStreak: 2,
      bestDailyStreak: 6,
    ),
    PlayerProfile(
      uid: 'sample-4',
      nickname: 'Mariam_Q',
      totalPoints: 12980,
      gamesPlayed: 44,
      totalCorrect: 335,
      totalAnswered: 440,
      dailyStreak: 7,
      bestDailyStreak: 7,
    ),
    PlayerProfile(
      uid: 'sample-5',
      nickname: 'BrainyBassel',
      totalPoints: 9875,
      gamesPlayed: 38,
      totalCorrect: 251,
      totalAnswered: 380,
      dailyStreak: 1,
      bestDailyStreak: 5,
    ),
    PlayerProfile(
      uid: 'sample-6',
      nickname: 'SaharSmart',
      totalPoints: 7340,
      gamesPlayed: 30,
      totalCorrect: 189,
      totalAnswered: 300,
      bestDailyStreak: 3,
    ),
    PlayerProfile(
      uid: 'sample-7',
      nickname: 'KhaledKnows',
      totalPoints: 5210,
      gamesPlayed: 22,
      totalCorrect: 128,
      totalAnswered: 220,
      dailyStreak: 3,
      bestDailyStreak: 3,
    ),
    PlayerProfile(
      uid: 'sample-8',
      nickname: 'Yara42',
      totalPoints: 2960,
      gamesPlayed: 14,
      totalCorrect: 77,
      totalAnswered: 140,
      bestDailyStreak: 2,
    ),
  ];

  /// Best single-game points this week, by uid, for the weekly tab.
  static const Map<String, int> weeklyBestPoints = {
    'sample-2': 1480,
    'sample-4': 1395,
    'sample-1': 1310,
    'sample-7': 1120,
    'sample-3': 990,
    'sample-6': 845,
  };
}
