import '../../domain/models/category.dart';
import '../../domain/models/game_mode.dart';
import '../../domain/models/match.dart';
import '../../domain/models/match_answer.dart';
import '../../domain/models/pending_score.dart';
import '../../domain/models/player.dart';
import '../../domain/models/question.dart';
import '../../domain/models/question_pack.dart';

/// Sample local data for Member C's fakes (useFakes = true and tests).
///
/// The device owner is [fakeLocalPlayer]. Fake auth should sign in with
/// [fakeLocalPlayerId] so Results and Profile show this history.

const String fakeLocalPlayerId = 'fake-uid-1';

final Player fakeLocalPlayer = Player(
  id: fakeLocalPlayerId,
  nickname: 'QuizMaster',
  isGuest: false,
  createdAt: DateTime.utc(2026, 11, 20),
);

/// Second pass-and-play player (local, no account).
final Player fakeFriendPlayer = Player(
  id: 'fake-local-friend',
  nickname: 'Sara',
  isGuest: true,
  createdAt: DateTime.utc(2026, 12, 2),
);

/// Same ids as the trivia fake (OpenTDB ids).
const List<Category> fakeCachedCategories = [
  Category(id: 9, name: 'General Knowledge'),
  Category(id: 18, name: 'Science: Computers'),
  Category(id: 22, name: 'Geography'),
];

const List<Question> fakeCachedQuestions = [
  Question(
    id: 'cache-9-1',
    categoryId: 9,
    difficulty: 'easy',
    text: 'How many days are there in a leap year?',
    options: ['365', '366', '364', '367'],
    correctIndex: 1,
    source: QuestionSource.api,
  ),
  Question(
    id: 'cache-9-2',
    categoryId: 9,
    difficulty: 'easy',
    text: 'Which planet is known as the Red Planet?',
    options: ['Venus', 'Mars', 'Jupiter', 'Mercury'],
    correctIndex: 1,
    source: QuestionSource.api,
  ),
  Question(
    id: 'cache-9-3',
    categoryId: 9,
    difficulty: 'medium',
    text: 'How many continents are there?',
    options: ['5', '6', '7', '8'],
    correctIndex: 2,
    source: QuestionSource.api,
  ),
  Question(
    id: 'cache-18-1',
    categoryId: 18,
    difficulty: 'easy',
    text: 'What does "CPU" stand for?',
    options: [
      'Central Processing Unit',
      'Computer Personal Unit',
      'Central Program Utility',
      'Core Processing Unit',
    ],
    correctIndex: 0,
    source: QuestionSource.api,
  ),
  Question(
    id: 'cache-18-2',
    categoryId: 18,
    difficulty: 'medium',
    text: 'Which data structure works first in, first out?',
    options: ['Stack', 'Tree', 'Queue', 'Graph'],
    correctIndex: 2,
    source: QuestionSource.api,
  ),
  Question(
    id: 'cache-22-1',
    categoryId: 22,
    difficulty: 'easy',
    text: 'What is the capital of Egypt?',
    options: ['Alexandria', 'Giza', 'Cairo', 'Luxor'],
    correctIndex: 2,
    source: QuestionSource.api,
  ),
  Question(
    id: 'cache-22-2',
    categoryId: 22,
    difficulty: 'medium',
    text: 'Which is the longest river in Africa?',
    options: ['Congo', 'Niger', 'Zambezi', 'Nile'],
    correctIndex: 3,
    source: QuestionSource.api,
  ),
];

/// A small playable pack (5 questions).
QuestionPack buildFakeLocalPack() {
  const packId = 'fake-pack-1';
  const rows = <(String, List<String>, int)>[
    ('What is 7 x 8?', ['54', '56', '58', '64'], 1),
    ('What is the square root of 81?', ['7', '8', '9', '10'], 2),
    ('What is 15% of 200?', ['20', '25', '30', '35'], 2),
    ('Which number is prime?', ['21', '27', '29', '33'], 2),
    ('What is 2 to the power of 10?', ['512', '1000', '1024', '2048'], 2),
  ];
  return QuestionPack(
    id: packId,
    title: 'Quick Maths',
    description: 'Five warm-up arithmetic questions.',
    authorUid: fakeLocalPlayerId,
    createdAt: DateTime.utc(2026, 12, 1, 18),
    updatedAt: DateTime.utc(2026, 12, 1, 18),
    questions: [
      for (var i = 0; i < rows.length; i++)
        PackQuestion(
          id: '$packId-q$i',
          packId: packId,
          position: i,
          text: rows[i].$1,
          options: rows[i].$2,
          correctIndex: rows[i].$3,
        ),
    ],
  );
}

/// A pack shared by another user, importable with code [fakeSharedPackCode].
const String fakeSharedPackCode = 'QZ7K2M';

QuestionPack buildFakeSharedPack() {
  const packId = 'shared-pack-1';
  const rows = <(String, List<String>, int)>[
    (
      'Which ocean is the largest?',
      ['Atlantic', 'Indian', 'Pacific', 'Arctic'],
      2,
    ),
    ('How many legs does a spider have?', ['6', '8', '10', '12'], 1),
    (
      'What gas do plants absorb?',
      ['Oxygen', 'Nitrogen', 'Hydrogen', 'Carbon dioxide'],
      3,
    ),
    ('Which is the smallest planet?', ['Mercury', 'Mars', 'Venus', 'Pluto'], 0),
    ('What is frozen water called?', ['Steam', 'Ice', 'Dew', 'Fog'], 1),
  ];
  return QuestionPack(
    id: packId,
    title: 'Nature Basics',
    description: 'Shared by a friend.',
    authorUid: 'friend-uid-7',
    shareCode: fakeSharedPackCode,
    createdAt: DateTime.utc(2026, 11, 28),
    updatedAt: DateTime.utc(2026, 11, 28),
    questions: [
      for (var i = 0; i < rows.length; i++)
        PackQuestion(
          id: '$packId-q$i',
          packId: packId,
          position: i,
          text: rows[i].$1,
          options: rows[i].$2,
          correctIndex: rows[i].$3,
        ),
    ],
  );
}

/// A pack this player imported earlier, so the Packs list shows both
/// "mine" and "imported".
const String fakeImportedPackCode = 'GEO4K7';

QuestionPack buildFakeImportedPack() {
  const packId = 'fake-imported-pack-1';
  const rows = <(String, List<String>, int)>[
    ('What is the capital of Japan?', ['Osaka', 'Tokyo', 'Kyoto', 'Nagoya'], 1),
    (
      'What is the capital of Canada?',
      ['Toronto', 'Vancouver', 'Ottawa', 'Montreal'],
      2,
    ),
    (
      'What is the capital of Australia?',
      ['Sydney', 'Canberra', 'Melbourne', 'Perth'],
      1,
    ),
    (
      'What is the capital of Brazil?',
      ['Rio de Janeiro', 'Sao Paulo', 'Salvador', 'Brasilia'],
      3,
    ),
    (
      'What is the capital of Kenya?',
      ['Nairobi', 'Mombasa', 'Kisumu', 'Nakuru'],
      0,
    ),
    (
      'What is the capital of Spain?',
      ['Barcelona', 'Seville', 'Madrid', 'Valencia'],
      2,
    ),
  ];
  return QuestionPack(
    id: packId,
    title: 'World Capitals',
    description: 'Imported from a friend.',
    authorUid: 'friend-uid-3',
    shareCode: fakeImportedPackCode,
    isImported: true,
    createdAt: DateTime.utc(2026, 12, 2, 9),
    updatedAt: DateTime.utc(2026, 12, 2, 9),
    questions: [
      for (var i = 0; i < rows.length; i++)
        PackQuestion(
          id: '$packId-q$i',
          packId: packId,
          position: i,
          text: rows[i].$1,
          options: rows[i].$2,
          correctIndex: rows[i].$3,
        ),
    ],
  );
}

/// One saved match in the sample history.
class FakeSavedMatch {
  FakeSavedMatch(this.match, this.answers, this.players);

  final Match match;
  final List<MatchAnswer> answers;
  final List<Player> players;
}

/// Four finished matches of [fakeLocalPlayer]: solo (General Knowledge),
/// solo (Geography), pass-and-play with [fakeFriendPlayer] (Computers) and
/// a pack game. Newest is the pack game.
List<FakeSavedMatch> buildFakeHistory() {
  final general = fakeCachedQuestions.where((q) => q.categoryId == 9).toList();
  final computers = fakeCachedQuestions
      .where((q) => q.categoryId == 18)
      .toList();
  final geography = fakeCachedQuestions
      .where((q) => q.categoryId == 22)
      .toList();
  final pack = buildFakeLocalPack().toQuestions();

  return <FakeSavedMatch>[
    _soloMatch(
      id: 'fake-match-1',
      mode: GameMode.solo,
      categoryId: 9,
      difficulty: 'easy',
      questions: general,
      chosen: const [1, 1, 0],
      startedAt: DateTime.utc(2026, 12, 3, 19),
    ),
    _soloMatch(
      id: 'fake-match-2',
      mode: GameMode.solo,
      categoryId: 22,
      questions: geography,
      chosen: const [2, 3],
      startedAt: DateTime.utc(2026, 12, 4, 20),
    ),
    _passAndPlayMatch(
      id: 'fake-match-3',
      questions: computers,
      startedAt: DateTime.utc(2026, 12, 5, 21),
    ),
    _soloMatch(
      id: 'fake-match-4',
      mode: GameMode.pack,
      packId: 'fake-pack-1',
      questions: pack,
      chosen: const [1, 2, null, 2, 1],
      startedAt: DateTime.utc(2026, 12, 6, 18),
    ),
  ];
}

/// The score of 'fake-match-2', still waiting for upload (Home badge
/// shows 1).
PendingScore buildFakePendingScore() {
  final saved = buildFakeHistory()[1];
  return PendingScore.fromMatch(
    saved.match,
    scoreId: 'fake-score-2',
    nickname: fakeLocalPlayer.nickname,
    weekId: '2026-W49',
  );
}

const int _pointsPerCorrect = 15;
const int _msPerAnswer = 6000;

FakeSavedMatch _soloMatch({
  required String id,
  required GameMode mode,
  required List<Question> questions,
  required List<int?> chosen,
  required DateTime startedAt,
  int? categoryId,
  String? difficulty,
  String? packId,
}) {
  final answers = <MatchAnswer>[
    for (var i = 0; i < questions.length; i++)
      MatchAnswer.fromQuestion(
        matchId: id,
        playerId: fakeLocalPlayerId,
        questionIndex: i,
        question: questions[i],
        chosenIndex: chosen[i],
        timeTakenMs: _msPerAnswer + i * 1000,
        skipped: chosen[i] == null,
        usedFiftyFifty: i == 0,
        points: chosen[i] == questions[i].correctIndex ? _pointsPerCorrect : 0,
      ),
  ];
  final correct = answers.where((a) => a.isCorrect).length;
  return FakeSavedMatch(
    Match(
      id: id,
      playerId: fakeLocalPlayerId,
      mode: mode,
      categoryId: categoryId,
      difficulty: difficulty,
      packId: packId,
      totalQuestions: questions.length,
      points: correct * _pointsPerCorrect,
      correctCount: correct,
      startedAt: startedAt,
      finishedAt: startedAt.add(const Duration(minutes: 2)),
    ),
    answers,
    <Player>[fakeLocalPlayer],
  );
}

FakeSavedMatch _passAndPlayMatch({
  required String id,
  required List<Question> questions,
  required DateTime startedAt,
}) {
  final players = <Player>[fakeLocalPlayer, fakeFriendPlayer];
  final answers = <MatchAnswer>[];
  for (var i = 0; i < questions.length; i++) {
    for (final player in players) {
      final isOwner = player.id == fakeLocalPlayerId;
      final chosen = isOwner || i == 0 ? questions[i].correctIndex : 0;
      answers.add(
        MatchAnswer.fromQuestion(
          matchId: id,
          playerId: player.id,
          questionIndex: i,
          question: questions[i],
          chosenIndex: chosen,
          timeTakenMs: _msPerAnswer,
          points: chosen == questions[i].correctIndex ? _pointsPerCorrect : 0,
        ),
      );
    }
  }
  final ownerCorrect = answers
      .where((a) => a.playerId == fakeLocalPlayerId && a.isCorrect)
      .length;
  return FakeSavedMatch(
    Match(
      id: id,
      playerId: fakeLocalPlayerId,
      mode: GameMode.passAndPlay,
      categoryId: 18,
      totalQuestions: questions.length,
      points: ownerCorrect * _pointsPerCorrect,
      correctCount: ownerCorrect,
      startedAt: startedAt,
      finishedAt: startedAt.add(const Duration(minutes: 3)),
    ),
    answers,
    players,
  );
}
