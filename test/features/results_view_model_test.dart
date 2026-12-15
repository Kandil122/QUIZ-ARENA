import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/repositories/fake_local_data.dart';
import 'package:quiz_arena/data/repositories/fake_match_repository.dart';
import 'package:quiz_arena/domain/models/game_mode.dart';
import 'package:quiz_arena/domain/models/match.dart';
import 'package:quiz_arena/domain/models/match_answer.dart';
import 'package:quiz_arena/domain/models/pending_score.dart';
import 'package:quiz_arena/domain/models/player.dart';
import 'package:quiz_arena/domain/models/profile_stats.dart';
import 'package:quiz_arena/domain/repositories/match_repository.dart';
import 'package:quiz_arena/features/results/results_view_model.dart';

import '../support/static_trivia_repository.dart';

class _FailingMatchRepository implements MatchRepository {
  @override
  Future<MatchDetail?> getMatchDetail(String matchId) async {
    throw const Storage('The database is not available.');
  }

  @override
  Future<List<CategoryAccuracy>> getAccuracyStats(String playerId) async =>
      const <CategoryAccuracy>[];

  @override
  Future<List<WeeklyGames>> getGamesPerWeek(
    String playerId, {
    int weeks = 8,
    DateTime? now,
  }) async => const <WeeklyGames>[];

  @override
  Future<AnswerTimeStats> getAnswerTimeStats(String playerId) async =>
      AnswerTimeStats.empty;

  @override
  Future<List<Match>> getHistory(
    String playerId, {
    int limit = 20,
    int offset = 0,
  }) async => const <Match>[];

  @override
  Future<void> saveMatch(
    Match match,
    List<MatchAnswer> answers, {
    required List<Player> players,
    PendingScore? pendingScore,
  }) async {}
}

Future<ResultsViewModel> _load(String matchId) async {
  final viewModel = ResultsViewModel(
    repository: FakeMatchRepository(),
    matchId: matchId,
  );
  await viewModel.load();
  return viewModel;
}

void main() {
  group('loading', () {
    test('starts loading, then holds the match', () async {
      final viewModel = ResultsViewModel(
        repository: FakeMatchRepository(),
        matchId: 'fake-match-1',
      );

      expect(viewModel.loadState, ResultsLoadState.loading);

      await viewModel.load();

      expect(viewModel.loadState, ResultsLoadState.ready);
      expect(viewModel.match.id, 'fake-match-1');
      expect(viewModel.review, hasLength(3));
      viewModel.dispose();
    });

    test('an unknown match is an error with a message', () async {
      final viewModel = await _load('does-not-exist');

      expect(viewModel.loadState, ResultsLoadState.error);
      expect(viewModel.errorMessage, 'This game could not be found.');
      viewModel.dispose();
    });

    test('a repository error keeps its message', () async {
      final viewModel = ResultsViewModel(
        repository: _FailingMatchRepository(),
        matchId: 'fake-match-1',
      );

      await viewModel.load();

      expect(viewModel.loadState, ResultsLoadState.error);
      expect(viewModel.errorMessage, 'The database is not available.');
      viewModel.dispose();
    });
  });

  group('the numbers of one player', () {
    test('count correct, wrong, skipped and the average time', () async {
      final viewModel = await _load('fake-match-4');

      final summary = viewModel.selected;
      expect(summary.total, 5);
      expect(summary.correct, 3);
      expect(summary.wrong, 1);
      expect(summary.skipped, 1);
      expect(summary.points, 45);
      expect(summary.averageSeconds, closeTo(8, 0.001));
      viewModel.dispose();
    });

    test('the three counts add up to the total', () async {
      for (final id in <String>[
        'fake-match-1',
        'fake-match-2',
        'fake-match-3',
        'fake-match-4',
      ]) {
        final viewModel = await _load(id);
        for (final player in viewModel.players) {
          expect(
            player.correct + player.wrong + player.skipped,
            player.total,
            reason: '$id ${player.nickname}',
          );
        }
        viewModel.dispose();
      }
    });

    test('a solo game has one player and no winner', () async {
      final viewModel = await _load('fake-match-1');

      expect(viewModel.isPassAndPlay, isFalse);
      expect(viewModel.players, hasLength(1));
      expect(viewModel.winner, isNull);
      expect(viewModel.selected.nickname, fakeLocalPlayer.nickname);
      viewModel.dispose();
    });
  });

  group('pass-and-play', () {
    test('lists both players, best score first', () async {
      final viewModel = await _load('fake-match-3');

      expect(viewModel.isPassAndPlay, isTrue);
      expect(viewModel.players, hasLength(2));
      expect(
        viewModel.players.first.points,
        greaterThanOrEqualTo(viewModel.players.last.points),
      );
      viewModel.dispose();
    });

    test('the winner is the player with the most points', () async {
      final viewModel = await _load('fake-match-3');

      final best = viewModel.players.first;
      final other = viewModel.players.last;
      if (best.points > other.points) {
        expect(viewModel.winner?.playerId, best.playerId);
      } else {
        expect(viewModel.winner, isNull);
      }
      viewModel.dispose();
    });

    test('selecting a player changes the review', () async {
      final viewModel = await _load('fake-match-3');
      final friend = viewModel.players.firstWhere(
        (p) => p.playerId == fakeFriendPlayer.id,
      );

      expect(viewModel.selected.playerId, fakeLocalPlayerId);

      viewModel.selectPlayer(friend.playerId);

      expect(viewModel.selected.playerId, friend.playerId);
      expect(
        viewModel.review.every((a) => a.playerId == friend.playerId),
        isTrue,
      );
      viewModel.dispose();
    });

    test('selecting someone who did not play changes nothing', () async {
      final viewModel = await _load('fake-match-3');

      viewModel.selectPlayer('nobody');

      expect(viewModel.selected.playerId, fakeLocalPlayerId);
      viewModel.dispose();
    });

    test('a reload keeps the chosen player', () async {
      final viewModel = await _load('fake-match-3');
      viewModel.selectPlayer(fakeFriendPlayer.id);

      await viewModel.load();

      expect(viewModel.selected.playerId, fakeFriendPlayer.id);
      viewModel.dispose();
    });
  });

  group('a tie', () {
    Future<ResultsViewModel> loadTie({required int secondPoints}) async {
      final repository = FakeMatchRepository(seedHistory: false);
      final now = DateTime(2026);
      final match = Match(
        id: 'tie',
        playerId: 'a',
        mode: GameMode.passAndPlay,
        totalQuestions: 1,
        points: 10,
        correctCount: 1,
        startedAt: now,
        finishedAt: now,
      );
      final players = <Player>[
        Player(id: 'a', nickname: 'Sara', isGuest: false, createdAt: now),
        Player(id: 'b', nickname: 'Omar', isGuest: true, createdAt: now),
      ];
      final answers = <MatchAnswer>[
        MatchAnswer.fromQuestion(
          matchId: 'tie',
          playerId: 'a',
          questionIndex: 0,
          question: testQuestions.first,
          chosenIndex: 1,
          timeTakenMs: 1000,
          points: 10,
        ),
        MatchAnswer.fromQuestion(
          matchId: 'tie',
          playerId: 'b',
          questionIndex: 0,
          question: testQuestions.first,
          chosenIndex: 1,
          timeTakenMs: 1000,
          points: secondPoints,
        ),
      ];
      await repository.saveMatch(match, answers, players: players);
      final viewModel = ResultsViewModel(
        repository: repository,
        matchId: 'tie',
      );
      await viewModel.load();
      return viewModel;
    }

    test('players with the same points share the win', () async {
      final viewModel = await loadTie(secondPoints: 10);

      expect(viewModel.winners, hasLength(2));
      expect(viewModel.winner, isNull);
      expect(viewModel.headline, startsWith("It's a tie"));
      expect(viewModel.headline, contains('Sara'));
      expect(viewModel.headline, contains('Omar'));
      viewModel.dispose();
    });

    test('a higher score wins alone', () async {
      final viewModel = await loadTie(secondPoints: 5);

      expect(viewModel.winners.map((p) => p.nickname), <String>['Sara']);
      expect(viewModel.headline, 'Sara wins!');
      viewModel.dispose();
    });

    test('a solo game has no headline', () async {
      final viewModel = await _load('fake-match-1');

      expect(viewModel.headline, isNull);
      expect(viewModel.winners, isEmpty);
      viewModel.dispose();
    });
  });
}
