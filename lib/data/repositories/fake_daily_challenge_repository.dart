import '../../domain/models/daily_challenge.dart';
import '../../domain/models/game_mode.dart';
import '../../domain/repositories/daily_challenge_repository.dart';
import '../../domain/repositories/match_repository.dart';
import '../../domain/repositories/trivia_repository.dart';

/// In-memory [DailyChallengeRepository] (C-16). Owner: Member C.
///
/// The first [getToday] of a day takes questions from [TriviaRepository];
/// after that the same set is returned all day. [hasPlayedToday] looks for
/// a daily match in [MatchRepository], so it works with the fake history.
class FakeDailyChallengeRepository implements DailyChallengeRepository {
  FakeDailyChallengeRepository({
    required this._trivia,
    required this._matches,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  static const String fakeCreator = 'fake-uid-1';

  final TriviaRepository _trivia;
  final MatchRepository _matches;
  final DateTime Function() _now;
  final Map<String, DailyChallenge> _byDate = <String, DailyChallenge>{};
  Future<DailyChallenge>? _creating;

  @override
  Future<DailyChallenge> getToday() async {
    final date = dailyChallengeDateId(_now());
    final stored = _byDate[date];
    if (stored != null) return stored;
    // Two calls at once share one set, like the Firestore transaction.
    return _creating ??= _create(date).whenComplete(() => _creating = null);
  }

  Future<DailyChallenge> _create(String date) async {
    final questions = await _trivia.getQuestions(
      amount: DailyChallenge.questionCount,
    );
    return _byDate[date] = DailyChallenge(
      date: date,
      questions: questions.map(questionCopyOf).toList(),
      createdBy: fakeCreator,
    );
  }

  @override
  Future<bool> hasPlayedToday(String playerId) async {
    final (start, end) = localDayBounds(_now());
    final history = await _matches.getHistory(playerId, limit: 100);
    return history.any(
      (match) =>
          match.mode == GameMode.daily &&
          !match.startedAt.isBefore(start) &&
          match.startedAt.isBefore(end),
    );
  }
}
