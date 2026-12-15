import 'dart:async';

import 'package:flutter/foundation.dart' show ValueChanged;
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/local/app_database.dart';
import 'package:quiz_arena/data/repositories/fake_match_repository.dart';
import 'package:quiz_arena/data/repositories/fake_pack_repository.dart';
import 'package:quiz_arena/data/repositories/fake_pending_score_queue.dart';
import 'package:quiz_arena/data/repositories/fake_profile_repository.dart';
import 'package:quiz_arena/data/repositories/match_repository_impl.dart';
import 'package:quiz_arena/data/sync/pending_score_queue_impl.dart';
import 'package:quiz_arena/domain/models/category.dart';
import 'package:quiz_arena/domain/models/game_config.dart';
import 'package:quiz_arena/domain/models/game_mode.dart';
import 'package:quiz_arena/domain/models/match.dart';
import 'package:quiz_arena/domain/models/match_answer.dart';
import 'package:quiz_arena/domain/models/pending_score.dart';
import 'package:quiz_arena/domain/models/player.dart';
import 'package:quiz_arena/domain/models/player_profile.dart';
import 'package:quiz_arena/domain/models/question.dart';
import 'package:quiz_arena/domain/repositories/match_repository.dart';
import 'package:quiz_arena/domain/repositories/profile_repository.dart';
import 'package:quiz_arena/domain/repositories/trivia_repository.dart';
import 'package:quiz_arena/features/question/game_view_model.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/static_trivia_repository.dart';

final DateTime _start = DateTime(2026, 1, 1, 12);

const GameConfig _solo = GameConfig(
  mode: GameMode.solo,
  amount: 3,
  playerNames: <String>['Player 1'],
);

const GameConfig _friends = GameConfig(
  mode: GameMode.passAndPlay,
  amount: 3,
  playerNames: <String>['Sara', 'Omar'],
);

/// Fails the first save, like a database that was busy.
class _FlakyMatchRepository extends FakeMatchRepository {
  _FlakyMatchRepository({super.pendingScores}) : super(seedHistory: false);

  bool shouldFail = true;
  int saveCalls = 0;

  @override
  Future<void> saveMatch(
    Match match,
    List<MatchAnswer> answers, {
    required List<Player> players,
    PendingScore? pendingScore,
  }) async {
    saveCalls++;
    if (shouldFail) throw const Storage();
    return super.saveMatch(
      match,
      answers,
      players: players,
      pendingScore: pendingScore,
    );
  }
}

class _FlakyTriviaRepository implements TriviaRepository {
  bool shouldFail = true;

  @override
  Future<List<Category>> getCategories({bool forceRefresh = false}) async =>
      const <Category>[];

  @override
  Future<List<Question>> getQuestions({
    required int amount,
    int? categoryId,
    String? difficulty,
  }) async {
    if (shouldFail) throw const NoResults();
    return testQuestions;
  }

  @override
  Future<void> resetSession() async {}
}

class _OfflineProfileRepository extends FakeProfileRepository {
  @override
  Future<PlayerProfile?> getProfile(String uid) async => throw const Network();
}

/// A clock that only moves when the test moves it.
class FakeClock extends GameClock {
  FakeClock(this.time);

  DateTime time;

  @override
  DateTime now() => time;

  void advance(Duration duration) {
    time = time.add(duration);
  }
}

GameViewModel _makeViewModel({
  required FakeClock clock,
  GameConfig config = _solo,
  MatchRepository? matches,
  ProfileRepository? profiles,
  bool canCompete = false,
  TriviaRepository? trivia,
  ValueChanged<Match>? onSaved,
}) {
  return GameViewModel(
    trivia: trivia ?? StaticTriviaRepository(),
    matches: matches ?? FakeMatchRepository(seedHistory: false),
    packs: FakePackRepository(),
    profiles: profiles ?? FakeProfileRepository(),
    config: config,
    ownerId: 'owner-1',
    canCompete: canCompete,
    clock: clock,
    onSaved: onSaved,
  );
}

// Makes a view-model and loads the questions.
Future<GameViewModel> _loaded(
  FakeClock clock, {
  GameConfig config = _solo,
  MatchRepository? matches,
  ProfileRepository? profiles,
  bool canCompete = false,
  TriviaRepository? trivia,
  ValueChanged<Match>? onSaved,
}) async {
  final viewModel = _makeViewModel(
    clock: clock,
    config: config,
    matches: matches,
    profiles: profiles,
    canCompete: canCompete,
    trivia: trivia,
    onSaved: onSaved,
  );
  await viewModel.load();
  return viewModel;
}

// Lets the save (which runs in the background) finish.
Future<void> _waitForSave(GameViewModel viewModel) async {
  bool isTerminal() =>
      viewModel.saveState == SaveState.saved ||
      viewModel.saveState == SaveState.failed;
  if (isTerminal()) return;

  final completed = Completer<void>();
  void listener() {
    if (isTerminal() && !completed.isCompleted) completed.complete();
  }

  viewModel.addListener(listener);
  listener();
  try {
    await completed.future;
  } finally {
    viewModel.removeListener(listener);
  }
}

// Answers the current question with the right option.
void _answerRight(GameViewModel viewModel) {
  viewModel.selectOption(viewModel.current.correctIndex);
}

// Plays a solo game of 3 questions to the end (all answers right).
Future<void> _playSoloGame(GameViewModel viewModel) async {
  for (var i = 0; i < 3; i++) {
    _answerRight(viewModel);
    if (!viewModel.isFinished) viewModel.next();
  }
  await _waitForSave(viewModel);
}

// Plays a pass-and-play game of 3 questions and 2 players to the end.
Future<void> _playFriendsGame(GameViewModel viewModel) async {
  for (var turn = 0; turn < 6; turn++) {
    viewModel.confirmHandOff();
    _answerRight(viewModel);
    if (!viewModel.isFinished) viewModel.next();
  }
  await _waitForSave(viewModel);
}

FakeClock _newClock() => FakeClock(_start);

void main() {
  setUpAll(sqfliteFfiInit);

  group('loading', () {
    test('starts loading, then holds the questions', () async {
      final viewModel = _makeViewModel(clock: _newClock());
      expect(viewModel.loadState, GameLoadState.loading);

      await viewModel.load();

      expect(viewModel.loadState, GameLoadState.ready);
      expect(viewModel.current.id, 't1');
      expect(viewModel.totalQuestions, 3);
      expect(viewModel.questionNumber, 1);
      viewModel.dispose();
    });

    test('an error can be retried', () async {
      final trivia = _FlakyTriviaRepository();
      final viewModel = _makeViewModel(clock: _newClock(), trivia: trivia);

      await viewModel.load();
      expect(viewModel.loadState, GameLoadState.error);
      expect(viewModel.errorMessage, isNotEmpty);

      trivia.shouldFail = false;
      await viewModel.load();
      expect(viewModel.loadState, GameLoadState.ready);
      viewModel.dispose();
    });
  });

  group('the timer', () {
    test('counts down from the deadline', () async {
      final clock = _newClock();
      final viewModel = await _loaded(clock);
      expect(viewModel.secondsLeft, 20);

      clock.advance(const Duration(seconds: 5));

      expect(viewModel.secondsLeft, 15);
      viewModel.dispose();
    });

    test('tells the screen when the second changes', () async {
      final clock = _newClock();
      final viewModel = await _loaded(clock);
      var changes = 0;
      viewModel.addListener(() => changes++);

      viewModel.checkTime();
      expect(changes, 0); // same second, nothing to show

      clock.advance(const Duration(seconds: 1));
      viewModel.checkTime();
      expect(changes, 1);
      viewModel.dispose();
    });

    test('time running out counts as a wrong answer', () async {
      final clock = _newClock();
      final viewModel = await _loaded(clock);

      clock.advance(const Duration(seconds: 21));
      viewModel.checkTime();

      expect(viewModel.answered, isTrue);
      expect(viewModel.score, 0);
      expect(viewModel.streak, 0);
      expect(viewModel.feedback, contains("Time's up"));
      expect(viewModel.statusOf(1), OptionStatus.correct);
      expect(viewModel.secondsLeft, 0);
      viewModel.dispose();
    });

    test('stops after an answer, so the clock does not move on', () async {
      final clock = _newClock();
      final viewModel = await _loaded(clock);
      clock.advance(const Duration(seconds: 5));

      _answerRight(viewModel);
      final left = viewModel.secondsLeft;
      clock.advance(const Duration(seconds: 30));
      viewModel.checkTime();

      expect(viewModel.secondsLeft, left);
      // easy question: 10 points + a time bonus of 4
      expect(viewModel.score, 14);
      viewModel.dispose();
    });

    test('starts again for the next question', () async {
      final clock = _newClock();
      final viewModel = await _loaded(clock);
      clock.advance(const Duration(seconds: 5));
      _answerRight(viewModel);

      viewModel.next();
      expect(viewModel.secondsLeft, 20);

      clock.advance(const Duration(seconds: 2));
      expect(viewModel.secondsLeft, 18);
      viewModel.dispose();
    });

    test('the time is the same when the screen is built again', () async {
      final clock = _newClock();
      final viewModel = await _loaded(clock);

      // Nobody is listening (the screen is rebuilt after a rotation).
      clock.advance(const Duration(seconds: 7));

      expect(viewModel.secondsLeft, 13);
      viewModel.dispose();
    });
  });

  group('playing', () {
    test('answers and 50/50 work through the session', () async {
      final viewModel = await _loaded(_newClock());

      viewModel.useFiftyFifty();
      expect(viewModel.canUseFiftyFifty, isFalse);
      final removed = <int>[];
      for (var i = 0; i < 4; i++) {
        if (viewModel.statusOf(i) == OptionStatus.removed) removed.add(i);
      }
      expect(removed, hasLength(2));

      // A removed option is ignored.
      viewModel.selectOption(removed.first);
      expect(viewModel.answered, isFalse);

      _answerRight(viewModel);
      expect(viewModel.answered, isTrue);
      expect(viewModel.statusOf(1), OptionStatus.correct);
      expect(viewModel.feedback, startsWith('Correct'));
      viewModel.dispose();
    });

    test('Skip is off when there is no spare question', () async {
      // The fake gives only 3 questions, and all of them are used.
      final viewModel = await _loaded(_newClock());

      expect(viewModel.canSkip, isFalse);
      viewModel.dispose();
    });

    test('Skip uses a spare question when there is one', () async {
      final clock = _newClock();
      final viewModel = await _loaded(
        clock,
        trivia: StaticTriviaRepository(<Question>[
          ...testQuestions,
          testQuestions.first,
        ]),
      );
      expect(viewModel.canSkip, isTrue);

      clock.advance(const Duration(seconds: 6));
      viewModel.skip();

      expect(viewModel.canSkip, isFalse);
      expect(viewModel.score, 0);
      expect(viewModel.answered, isFalse);
      expect(viewModel.secondsLeft, 20);
      viewModel.dispose();
    });
  });

  group('saving the game', () {
    test('saves the match once the last question is answered', () async {
      final matches = FakeMatchRepository(seedHistory: false);
      final viewModel = await _loaded(_newClock(), matches: matches);
      expect(viewModel.resultsMatchId, isNull);

      await _playSoloGame(viewModel);

      expect(viewModel.isFinished, isTrue);
      expect(viewModel.saveState, SaveState.saved);
      final detail = await matches.getMatchDetail(viewModel.resultsMatchId!);
      expect(detail, isNotNull);
      expect(detail!.match.mode, GameMode.solo);
      expect(detail.match.playerId, 'owner-1');
      expect(detail.match.totalQuestions, 3);
      expect(detail.match.correctCount, 3);
      expect(detail.answers, hasLength(3));
      viewModel.dispose();
    });

    test('a signed-in player also gets a pending leaderboard score', () async {
      final queue = FakePendingScoreQueue();
      final matches = FakeMatchRepository(
        pendingScores: queue,
        seedHistory: false,
      );
      final viewModel = await _loaded(
        _newClock(),
        matches: matches,
        canCompete: true,
      );

      await _playSoloGame(viewModel);

      expect(queue.all, hasLength(1));
      expect(queue.all.first.matchId, viewModel.resultsMatchId);
      expect(queue.all.first.uid, 'owner-1');
      viewModel.dispose();
    });

    test('a guest keeps the history but queues no score', () async {
      final queue = FakePendingScoreQueue();
      final matches = FakeMatchRepository(
        pendingScores: queue,
        seedHistory: false,
      );
      final viewModel = await _loaded(_newClock(), matches: matches);

      await _playSoloGame(viewModel);

      expect(viewModel.saveState, SaveState.saved);
      expect(queue.all, isEmpty);
      viewModel.dispose();
    });

    test('an offline profile lookup does not block the local save', () async {
      final database = AppDatabase(factory: databaseFactoryFfi);
      addTearDown(database.close);
      final queue = PendingScoreQueueImpl(database, uploader: (_) async {});
      addTearDown(queue.dispose);
      final matches = MatchRepositoryImpl(database);
      final viewModel = await _loaded(
        _newClock(),
        matches: matches,
        profiles: _OfflineProfileRepository(),
        canCompete: true,
      );

      await _playSoloGame(viewModel);

      expect(viewModel.saveState, SaveState.saved);
      expect(await matches.getHistory('owner-1'), hasLength(1));
      final pending = await queue.pending();
      expect(pending, hasLength(1));
      expect(pending.single.matchId, viewModel.resultsMatchId);
      expect(pending.single.nickname, 'Player 1');
      viewModel.dispose();
    });

    test('a guest game persists history without a pending score', () async {
      final database = AppDatabase(factory: databaseFactoryFfi);
      addTearDown(database.close);
      final queue = PendingScoreQueueImpl(database, uploader: (_) async {});
      addTearDown(queue.dispose);
      final matches = MatchRepositoryImpl(database);
      final viewModel = await _loaded(_newClock(), matches: matches);

      await _playSoloGame(viewModel);

      expect(viewModel.saveState, SaveState.saved);
      expect(await matches.getHistory('owner-1'), hasLength(1));
      expect(await queue.pending(), isEmpty);
      viewModel.dispose();
    });

    test('pass-and-play never queues a leaderboard score', () async {
      final queue = FakePendingScoreQueue();
      final matches = FakeMatchRepository(
        pendingScores: queue,
        seedHistory: false,
      );
      final viewModel = await _loaded(
        _newClock(),
        config: _friends,
        matches: matches,
        canCompete: true,
      );

      await _playFriendsGame(viewModel);

      expect(viewModel.saveState, SaveState.saved);
      expect(queue.all, isEmpty);
      viewModel.dispose();
    });

    test('a failed save can be tried again, with one pending score', () async {
      final queue = FakePendingScoreQueue();
      final matches = _FlakyMatchRepository(pendingScores: queue);
      final viewModel = await _loaded(
        _newClock(),
        matches: matches,
        canCompete: true,
      );

      await _playSoloGame(viewModel);
      expect(viewModel.saveState, SaveState.failed);
      expect(viewModel.saveError, isNotEmpty);
      expect(viewModel.resultsMatchId, isNull);

      matches.shouldFail = false;
      await viewModel.retrySave();

      expect(viewModel.saveState, SaveState.saved);
      expect(matches.saveCalls, 2);
      expect(queue.all, hasLength(1));
      viewModel.dispose();
    });

    test('tells the app once when the game is saved', () async {
      final saved = <Match>[];
      final viewModel = await _loaded(_newClock(), onSaved: saved.add);

      await _playSoloGame(viewModel);
      await viewModel.retrySave();

      expect(saved, hasLength(1));
      expect(saved.single.id, viewModel.resultsMatchId);
      viewModel.dispose();
    });

    test('is not saved twice', () async {
      final matches = _FlakyMatchRepository();
      matches.shouldFail = false;
      final viewModel = await _loaded(_newClock(), matches: matches);
      await _playSoloGame(viewModel);

      await viewModel.retrySave();

      expect(matches.saveCalls, 1);
      viewModel.dispose();
    });
  });

  group('pass-and-play', () {
    test('every turn starts with a hand-off and no running timer', () async {
      final clock = _newClock();
      final viewModel = await _loaded(clock, config: _friends);

      expect(viewModel.isHandOff, isTrue);
      expect(viewModel.playerName, 'Sara');
      clock.advance(const Duration(seconds: 30));
      viewModel.checkTime();
      expect(viewModel.isHandOff, isTrue);
      expect(viewModel.answered, isFalse);

      viewModel.confirmHandOff();
      expect(viewModel.isHandOff, isFalse);
      expect(viewModel.secondsLeft, 20);
      viewModel.dispose();
    });

    test('players take turns and the answer is hidden from the next', () async {
      final viewModel = await _loaded(_newClock(), config: _friends);
      viewModel.confirmHandOff();
      _answerRight(viewModel);
      expect(viewModel.score, greaterThan(0));

      viewModel.next();

      expect(viewModel.playerName, 'Omar');
      expect(viewModel.isHandOff, isTrue);
      expect(viewModel.current.id, 't1');
      expect(viewModel.score, 0);
      expect(viewModel.statusOf(1), OptionStatus.idle);
      expect(viewModel.feedback, isNull);
      viewModel.dispose();
    });

    test('the first player gets the next question after the second', () async {
      final viewModel = await _loaded(_newClock(), config: _friends);
      viewModel.confirmHandOff();
      _answerRight(viewModel);
      viewModel.next();
      viewModel.confirmHandOff();
      _answerRight(viewModel);

      viewModel.next();

      expect(viewModel.playerName, 'Sara');
      expect(viewModel.current.id, 't2');
      expect(viewModel.questionNumber, 2);
      viewModel.dispose();
    });

    test('the match is saved with every player', () async {
      final matches = FakeMatchRepository(seedHistory: false);
      final viewModel = await _loaded(
        _newClock(),
        config: _friends,
        matches: matches,
      );

      await _playFriendsGame(viewModel);

      final detail = await matches.getMatchDetail(viewModel.resultsMatchId!);
      expect(detail!.match.mode, GameMode.passAndPlay);
      expect(detail.answers, hasLength(6));
      expect(detail.match.players, hasLength(2));
      viewModel.dispose();
    });
  });
}
