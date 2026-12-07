import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/domain/models/category.dart';
import 'package:quiz_arena/domain/models/game_config.dart';
import 'package:quiz_arena/domain/models/game_mode.dart';
import 'package:quiz_arena/domain/models/question.dart';
import 'package:quiz_arena/domain/repositories/trivia_repository.dart';
import 'package:quiz_arena/features/question/question_view_model.dart';

import '../support/static_trivia_repository.dart';

const GameConfig _config = GameConfig(
  mode: GameMode.solo,
  amount: 3,
  playerNames: <String>['Player 1'],
);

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

Future<QuestionViewModel> _loadedViewModel() async {
  final viewModel = QuestionViewModel(
    repository: StaticTriviaRepository(),
    config: _config,
  );
  await viewModel.load();
  return viewModel;
}

void main() {
  group('loading', () {
    test('starts loading, then holds the questions', () async {
      final viewModel = QuestionViewModel(
        repository: StaticTriviaRepository(),
        config: _config,
      );

      expect(viewModel.loadState, QuestionLoadState.loading);

      await viewModel.load();

      expect(viewModel.loadState, QuestionLoadState.ready);
      expect(viewModel.totalQuestions, 3);
      expect(viewModel.questionNumber, 1);
      expect(viewModel.current.id, 't1');
      expect(viewModel.score, 0);
      expect(viewModel.streak, 0);
      viewModel.dispose();
    });

    test('keeps an error message and can retry', () async {
      final repository = _FlakyTriviaRepository();
      final viewModel = QuestionViewModel(
        repository: repository,
        config: _config,
      );

      await viewModel.load();

      expect(viewModel.loadState, QuestionLoadState.error);
      expect(viewModel.errorMessage, const NoResults().message);

      repository.shouldFail = false;
      await viewModel.load();

      expect(viewModel.loadState, QuestionLoadState.ready);
      expect(viewModel.errorMessage, isNull);
      viewModel.dispose();
    });

    test('shows a fixed preview of the timer', () async {
      final viewModel = await _loadedViewModel();

      expect(viewModel.totalSeconds, 20);
      expect(viewModel.secondsLeft, 14);
      viewModel.dispose();
    });
  });

  group('answering', () {
    test('a correct answer adds the points and grows the streak', () async {
      final viewModel = await _loadedViewModel();

      viewModel.selectOption(1);

      expect(viewModel.answered, isTrue);
      expect(viewModel.score, 10);
      expect(viewModel.streak, 1);
      expect(viewModel.statusOf(1), OptionStatus.correct);
      expect(viewModel.statusOf(0), OptionStatus.dimmed);
      viewModel.dispose();
    });

    test('a wrong answer shows the right one and resets the streak', () async {
      final viewModel = await _loadedViewModel();
      viewModel.selectOption(1);
      viewModel.next();

      viewModel.selectOption(0);

      expect(viewModel.score, 10);
      expect(viewModel.streak, 0);
      expect(viewModel.statusOf(0), OptionStatus.wrong);
      expect(viewModel.statusOf(2), OptionStatus.correct);
      viewModel.dispose();
    });

    test('only the first answer counts', () async {
      final viewModel = await _loadedViewModel();

      viewModel.selectOption(1);
      viewModel.selectOption(0);

      expect(viewModel.score, 10);
      expect(viewModel.statusOf(0), OptionStatus.dimmed);
      viewModel.dispose();
    });

    test('points follow the difficulty', () async {
      final viewModel = await _loadedViewModel();

      viewModel.selectOption(1);
      viewModel.next();
      viewModel.selectOption(2);
      viewModel.next();
      viewModel.selectOption(1);

      expect(viewModel.score, 60);
      expect(viewModel.streak, 3);
      viewModel.dispose();
    });
  });

  group('moving on', () {
    test('next moves to the next question after an answer', () async {
      final viewModel = await _loadedViewModel();
      viewModel.selectOption(1);

      viewModel.next();

      expect(viewModel.questionNumber, 2);
      expect(viewModel.answered, isFalse);
      expect(viewModel.current.id, 't2');
      viewModel.dispose();
    });

    test('next does nothing before an answer', () async {
      final viewModel = await _loadedViewModel();

      viewModel.next();

      expect(viewModel.questionNumber, 1);
      viewModel.dispose();
    });

    test('next does nothing on the last question', () async {
      final viewModel = await _loadedViewModel();
      viewModel.selectOption(1);
      viewModel.next();
      viewModel.selectOption(2);
      viewModel.next();
      viewModel.selectOption(1);

      expect(viewModel.isLast, isTrue);
      viewModel.next();

      expect(viewModel.questionNumber, 3);
      viewModel.dispose();
    });
  });

  group('lifelines', () {
    test('50/50 hides two wrong options and never the right one', () async {
      final viewModel = await _loadedViewModel();

      viewModel.useFiftyFifty();

      final statuses = <OptionStatus>[
        for (var i = 0; i < 4; i++) viewModel.statusOf(i),
      ];
      expect(statuses.where((s) => s == OptionStatus.removed), hasLength(2));
      expect(statuses[1], OptionStatus.idle);
      viewModel.dispose();
    });

    test('a hidden option cannot be chosen', () async {
      final viewModel = await _loadedViewModel();
      viewModel.useFiftyFifty();
      final hidden = <int>[
        for (var i = 0; i < 4; i++)
          if (viewModel.statusOf(i) == OptionStatus.removed) i,
      ];

      viewModel.selectOption(hidden.first);

      expect(viewModel.answered, isFalse);
      viewModel.dispose();
    });

    test('50/50 can be used once, and not after answering', () async {
      final viewModel = await _loadedViewModel();

      viewModel.useFiftyFifty();
      expect(viewModel.canUseFiftyFifty, isFalse);

      viewModel.selectOption(1);
      viewModel.next();
      expect(viewModel.canUseFiftyFifty, isFalse);
      expect(
        <OptionStatus>[for (var i = 0; i < 4; i++) viewModel.statusOf(i)],
        everyElement(OptionStatus.idle),
      );
      viewModel.dispose();
    });

    test('50/50 is not allowed after answering', () async {
      final viewModel = await _loadedViewModel();
      viewModel.selectOption(1);

      expect(viewModel.canUseFiftyFifty, isFalse);
      viewModel.dispose();
    });

    test('skip moves on without points and can be used once', () async {
      final viewModel = await _loadedViewModel();

      viewModel.skip();

      expect(viewModel.questionNumber, 2);
      expect(viewModel.score, 0);
      expect(viewModel.canSkip, isFalse);
      viewModel.skip();
      expect(viewModel.questionNumber, 2);
      viewModel.dispose();
    });

    test('skip is not offered on the last question', () async {
      final viewModel = await _loadedViewModel();
      viewModel.selectOption(1);
      viewModel.next();
      viewModel.selectOption(2);
      viewModel.next();

      expect(viewModel.isLast, isTrue);
      expect(viewModel.canSkip, isFalse);
      viewModel.dispose();
    });
  });

  group('results', () {
    test('a solo game opens the solo demo match', () async {
      final viewModel = await _loadedViewModel();

      expect(viewModel.resultsMatchId, 'fake-match-1');
      viewModel.dispose();
    });

    test('a pass-and-play game opens the pass-and-play demo match', () async {
      final viewModel = QuestionViewModel(
        repository: StaticTriviaRepository(),
        config: const GameConfig(
          mode: GameMode.passAndPlay,
          amount: 3,
          playerNames: <String>['Mona', 'Sara'],
        ),
      );
      await viewModel.load();

      expect(viewModel.resultsMatchId, 'fake-match-3');
      viewModel.dispose();
    });
  });
}
