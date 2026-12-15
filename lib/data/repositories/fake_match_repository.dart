import '../../core/errors/app_exception.dart';
import '../../domain/models/match.dart';
import '../../domain/models/match_answer.dart';
import '../../domain/models/pending_score.dart';
import '../../domain/models/player.dart';
import '../../domain/models/profile_stats.dart';
import '../../domain/repositories/match_repository.dart';
import '../../domain/repositories/pending_score_queue.dart';
import 'fake_local_data.dart';

/// In-memory [MatchRepository]. Starts with [buildFakeHistory] unless
/// [seedHistory] is false, so Results and Profile have data to show.
class FakeMatchRepository implements MatchRepository {
  FakeMatchRepository({this.pendingScores, bool seedHistory = true}) {
    if (seedHistory) {
      for (final saved in buildFakeHistory()) {
        _store(saved.match, saved.answers, saved.players);
      }
    }
  }

  /// Where [saveMatch] queues the pending score, if one is given.
  final PendingScoreQueue? pendingScores;
  final Map<String, Player> _players = <String, Player>{};
  final Map<String, Match> _matches = <String, Match>{};
  final Map<String, List<MatchAnswer>> _answers = <String, List<MatchAnswer>>{};
  int _nextAnswerId = 1;

  @override
  Future<void> saveMatch(
    Match match,
    List<MatchAnswer> answers, {
    required List<Player> players,
    PendingScore? pendingScore,
  }) async {
    if (_matches.containsKey(match.id)) {
      throw const Conflict('This match was already saved.');
    }
    final playerIds = players.map((p) => p.id).toSet();
    final valid =
        playerIds.contains(match.playerId) &&
        answers.every(
          (a) => a.matchId == match.id && playerIds.contains(a.playerId),
        ) &&
        (pendingScore == null || pendingScore.matchId == match.id);
    if (!valid) {
      throw const Validation('The match data is not consistent.');
    }

    _store(match, answers, players);
    if (pendingScore != null) {
      await pendingScores?.enqueue(pendingScore);
    }
  }

  @override
  Future<List<Match>> getHistory(
    String playerId, {
    int limit = 20,
    int offset = 0,
  }) async {
    final history =
        _matches.values.where((m) => m.playerId == playerId).toList()
          ..sort((a, b) => b.finishedAt.compareTo(a.finishedAt));
    return history.skip(offset).take(limit).toList();
  }

  @override
  Future<MatchDetail?> getMatchDetail(String matchId) async {
    final match = _matches[matchId];
    if (match == null) return null;
    return MatchDetail(match: match, answers: _answers[matchId]!);
  }

  @override
  Future<List<CategoryAccuracy>> getAccuracyStats(String playerId) async {
    final answered = <int?, int>{};
    final correct = <int?, int>{};
    for (final match in _matches.values) {
      for (final answer in _answers[match.id]!) {
        if (answer.playerId != playerId || answer.skipped) continue;
        final key = match.categoryId;
        answered[key] = (answered[key] ?? 0) + 1;
        if (answer.isCorrect) correct[key] = (correct[key] ?? 0) + 1;
      }
    }
    final names = <int, String>{
      for (final category in fakeCachedCategories) category.id: category.name,
    };
    final stats = <CategoryAccuracy>[
      for (final key in answered.keys)
        CategoryAccuracy(
          categoryId: key,
          categoryName: names[key],
          answered: answered[key]!,
          correct: correct[key] ?? 0,
        ),
    ];
    stats.sort((a, b) {
      if (a.categoryId == null) return 1;
      if (b.categoryId == null) return -1;
      return a.categoryId!.compareTo(b.categoryId!);
    });
    return stats;
  }

  @override
  Future<List<WeeklyGames>> getGamesPerWeek(
    String playerId, {
    int weeks = 8,
    DateTime? now,
  }) async {
    final bounds = WeeklyGames.boundaries(now ?? DateTime.now(), weeks);
    return <WeeklyGames>[
      for (var i = 0; i < weeks; i++)
        WeeklyGames(
          weekStart: bounds[i],
          games: _matches.values
              .where(
                (m) =>
                    m.playerId == playerId &&
                    !m.finishedAt.isBefore(bounds[i]) &&
                    m.finishedAt.isBefore(bounds[i + 1]),
              )
              .length,
        ),
    ];
  }

  @override
  Future<AnswerTimeStats> getAnswerTimeStats(String playerId) async {
    var answered = 0;
    var totalMs = 0;
    for (final answers in _answers.values) {
      for (final answer in answers) {
        if (answer.playerId != playerId || answer.skipped) continue;
        answered++;
        totalMs += answer.timeTakenMs;
      }
    }
    if (answered == 0) return AnswerTimeStats.empty;
    return AnswerTimeStats(answered: answered, averageMs: totalMs / answered);
  }

  void _store(Match match, List<MatchAnswer> answers, List<Player> players) {
    for (final player in players) {
      _players[player.id] = player;
    }
    final sorted =
        <MatchAnswer>[
          for (final answer in answers)
            MatchAnswer.fromMap({...answer.toMap(), 'id': _nextAnswerId++}),
        ]..sort((a, b) {
          final byIndex = a.questionIndex.compareTo(b.questionIndex);
          if (byIndex != 0) return byIndex;
          return players
              .indexWhere((p) => p.id == a.playerId)
              .compareTo(players.indexWhere((p) => p.id == b.playerId));
        });
    _answers[match.id] = sorted;
    _matches[match.id] = match.copyWith(
      players: <MatchPlayerScore>[
        for (final player in players)
          if (sorted.any((a) => a.playerId == player.id) ||
              player.id == match.playerId)
            MatchPlayerScore(
              playerId: player.id,
              nickname: player.nickname,
              points: sorted
                  .where((a) => a.playerId == player.id)
                  .fold(0, (sum, a) => sum + a.points),
              correct: sorted
                  .where((a) => a.playerId == player.id && a.isCorrect)
                  .length,
            ),
      ],
    );
  }
}
