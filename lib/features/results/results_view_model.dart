import 'package:flutter/foundation.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/models/match.dart';
import '../../domain/models/match_answer.dart';
import '../../domain/repositories/match_repository.dart';

enum ResultsLoadState { loading, ready, empty, error }

/// One player's numbers on the Results screen.
class PlayerSummary {
  const PlayerSummary({
    required this.playerId,
    required this.nickname,
    required this.points,
    required this.correct,
    required this.wrong,
    required this.skipped,
    required this.total,
    required this.averageSeconds,
  });

  final String playerId;
  final String nickname;
  final int points;
  final int correct;
  final int wrong;
  final int skipped;
  final int total;

  /// Average time of the answered questions, 0 when none were answered.
  final double averageSeconds;
}

/// State of the Results screen: one saved match and the chosen player.
///
/// It is provided above the screen, so rotating the device keeps the
/// chosen player.
class ResultsViewModel extends ChangeNotifier {
  ResultsViewModel({required this._repository, required this.matchId});

  final MatchRepository _repository;
  final String matchId;

  ResultsLoadState _loadState = ResultsLoadState.loading;
  String? _errorMessage;
  MatchDetail? _detail;
  String? _selectedPlayerId;
  bool _disposed = false;

  ResultsLoadState get loadState => _loadState;
  String? get errorMessage => _errorMessage;
  Match get match => _detail!.match;
  bool get isPassAndPlay => _detail!.match.players.length > 1;

  /// Everyone who played, best score first. Never empty once loaded.
  List<PlayerSummary> get players => _players;
  List<PlayerSummary> _players = const <PlayerSummary>[];

  /// The player whose answers and numbers are shown.
  PlayerSummary get selected => _players.firstWhere(
    (player) => player.playerId == _selectedPlayerId,
    orElse: () => _players.first,
  );

  /// Highest score, only in pass-and-play. Null on a tie.
  PlayerSummary? get winner {
    if (!isPassAndPlay) return null;
    final best = _players.first.points;
    final top = _players.where((player) => player.points == best);
    return top.length == 1 ? top.first : null;
  }

  /// Everyone with the highest score, only in pass-and-play. More than
  /// one player means a tie, and then they share the win.
  List<PlayerSummary> get winners {
    if (!isPassAndPlay) return const <PlayerSummary>[];
    final best = _players.first.points;
    return _players.where((player) => player.points == best).toList();
  }

  /// A line like "Sara wins!" or "It's a tie: Sara and Omar". Null in a
  /// solo game.
  String? get headline {
    final top = winners;
    if (top.isEmpty) return null;
    if (top.length == 1) return '${top.first.nickname} wins!';
    final names = top.map((player) => player.nickname).toList();
    final last = names.removeLast();
    return "It's a tie: ${names.join(', ')} and $last";
  }

  /// The selected player's answers, in question order.
  List<MatchAnswer> get review => _detail!.answersOf(selected.playerId);

  Future<void> load() async {
    _loadState = ResultsLoadState.loading;
    _errorMessage = null;
    _notify();
    try {
      final detail = await _repository.getMatchDetail(matchId);
      if (detail == null) {
        _detail = null;
        _errorMessage = null;
        _loadState = ResultsLoadState.empty;
      } else {
        _detail = detail;
        _players = _summarize(detail);
        _selectedPlayerId ??= detail.match.playerId;
        _loadState = ResultsLoadState.ready;
      }
    } catch (error) {
      _errorMessage = AppException.fromError(error).message;
      _loadState = ResultsLoadState.error;
    }
    _notify();
  }

  void selectPlayer(String playerId) {
    if (_loadState != ResultsLoadState.ready) return;
    if (!_players.any((player) => player.playerId == playerId)) return;
    if (_selectedPlayerId == playerId) return;
    _selectedPlayerId = playerId;
    _notify();
  }

  static List<PlayerSummary> _summarize(MatchDetail detail) {
    final scores = detail.match.players;
    final summaries = <PlayerSummary>[
      for (final score in scores)
        _summaryOf(
          detail.answersOf(score.playerId),
          playerId: score.playerId,
          nickname: score.nickname,
          points: score.points,
        ),
    ];
    if (summaries.isEmpty) {
      summaries.add(
        _summaryOf(
          detail.answersOf(detail.match.playerId),
          playerId: detail.match.playerId,
          nickname: 'You',
          points: detail.match.points,
        ),
      );
    }
    summaries.sort((a, b) => b.points.compareTo(a.points));
    return summaries;
  }

  static PlayerSummary _summaryOf(
    List<MatchAnswer> answers, {
    required String playerId,
    required String nickname,
    required int points,
  }) {
    final correct = answers.where((a) => a.isCorrect).length;
    final skipped = answers.where((a) => a.skipped).length;
    final answered = answers.where((a) => !a.skipped).toList();
    final totalMs = answered.fold<int>(0, (sum, a) => sum + a.timeTakenMs);
    return PlayerSummary(
      playerId: playerId,
      nickname: nickname,
      points: points,
      correct: correct,
      wrong: answers.length - correct - skipped,
      skipped: skipped,
      total: answers.length,
      averageSeconds: answered.isEmpty ? 0 : totalMs / answered.length / 1000,
    );
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
