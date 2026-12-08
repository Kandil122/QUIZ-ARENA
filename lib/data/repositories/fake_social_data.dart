import '../../domain/models/challenge.dart';
import '../../domain/models/game_result.dart';
import '../../domain/models/player_profile.dart';
import '../../domain/models/question_copy.dart';
import 'fake_local_data.dart';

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
    // The device owner from C's sample data (fakeLocalPlayerId), so the
    // Profile screen's stats, history and challenges belong to one player.
    PlayerProfile(
      uid: fakeLocalPlayerId,
      nickname: 'QuizMaster',
      totalPoints: 8420,
      gamesPlayed: 33,
      totalCorrect: 228,
      totalAnswered: 330,
      dailyStreak: 5,
      bestDailyStreak: 8,
      lastPlayedDate: '2026-12-07',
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
    fakeLocalPlayerId: 1050,
  };

  /// Friend challenges to and from [fakeLocalPlayerId]: one of each status
  /// in both directions, so the Profile challenges tab has every case.
  static List<Challenge> challenges() {
    final me = players.firstWhere((p) => p.uid == fakeLocalPlayerId);
    PlayerProfile player(String uid) => players.firstWhere((p) => p.uid == uid);

    GameResult result(
      PlayerProfile who,
      int points,
      int correct,
      DateTime at,
    ) => GameResult(
      uid: who.uid,
      nickname: who.nickname,
      points: points,
      correct: correct,
      total: _challengeQuestions.length,
      timeTakenMs: 6000 * _challengeQuestions.length,
      completedAt: at,
    );

    Challenge challenge({
      required String id,
      required PlayerProfile from,
      required PlayerProfile to,
      required String category,
      required DateTime createdAt,
      required GameResult fromResult,
      GameResult? toResult,
    }) {
      final pending = Challenge(
        challengeId: id,
        fromUid: from.uid,
        fromNickname: from.nickname,
        toUid: to.uid,
        toNickname: to.nickname,
        questions: _challengeQuestions,
        categoryName: category,
        difficulty: 'medium',
        fromResult: fromResult,
        createdAt: createdAt,
      );
      return toResult == null
          ? pending
          : pending.complete(toResult, toResult.completedAt);
    }

    final nile = player('sample-1');
    final pharaoh = player('sample-2');
    final tarek = player('sample-3');
    final mariam = player('sample-4');
    return <Challenge>[
      challenge(
        id: 'sample-challenge-1',
        from: nile,
        to: me,
        category: 'Geography',
        createdAt: DateTime.utc(2026, 12, 7, 18),
        fromResult: result(nile, 64, 4, DateTime.utc(2026, 12, 7, 18)),
      ),
      challenge(
        id: 'sample-challenge-2',
        from: mariam,
        to: me,
        category: 'General Knowledge',
        createdAt: DateTime.utc(2026, 12, 5, 12),
        fromResult: result(mariam, 58, 4, DateTime.utc(2026, 12, 5, 12)),
        toResult: result(me, 71, 5, DateTime.utc(2026, 12, 5, 20)),
      ),
      challenge(
        id: 'sample-challenge-3',
        from: me,
        to: tarek,
        category: 'Science: Computers',
        createdAt: DateTime.utc(2026, 12, 6, 21),
        fromResult: result(me, 55, 4, DateTime.utc(2026, 12, 6, 21)),
      ),
      challenge(
        id: 'sample-challenge-4',
        from: me,
        to: pharaoh,
        category: 'Geography',
        createdAt: DateTime.utc(2026, 12, 3, 9),
        fromResult: result(me, 47, 3, DateTime.utc(2026, 12, 3, 9)),
        toResult: result(pharaoh, 66, 5, DateTime.utc(2026, 12, 4, 10)),
      ),
    ];
  }

  static const List<QuestionCopy> _challengeQuestions = [
    QuestionCopy(
      id: 'sample-q1',
      text: 'What is the capital of Egypt?',
      options: ['Alexandria', 'Cairo', 'Giza', 'Luxor'],
      correctIndex: 1,
    ),
    QuestionCopy(
      id: 'sample-q2',
      text: 'Which river flows through Cairo?',
      options: ['Nile', 'Amazon', 'Danube', 'Tigris'],
      correctIndex: 0,
    ),
    QuestionCopy(
      id: 'sample-q3',
      text: 'How many continents are there?',
      options: ['5', '6', '7', '8'],
      correctIndex: 2,
    ),
    QuestionCopy(
      id: 'sample-q4',
      text: 'Which ocean is the largest?',
      options: ['Atlantic', 'Indian', 'Arctic', 'Pacific'],
      correctIndex: 3,
    ),
    QuestionCopy(
      id: 'sample-q5',
      text: 'Which desert covers most of North Africa?',
      options: ['Gobi', 'Sahara', 'Kalahari', 'Atacama'],
      correctIndex: 1,
    ),
  ];
}
