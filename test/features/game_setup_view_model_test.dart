import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/repositories/fake_trivia_data.dart';
import 'package:quiz_arena/data/repositories/fake_trivia_repository.dart';
import 'package:quiz_arena/domain/models/category.dart';
import 'package:quiz_arena/domain/models/game_mode.dart';
import 'package:quiz_arena/domain/models/question.dart';
import 'package:quiz_arena/domain/repositories/trivia_repository.dart';
import 'package:quiz_arena/features/game_setup/game_setup_view_model.dart';

class _FlakyTriviaRepository implements TriviaRepository {
  bool shouldFail = true;

  @override
  Future<List<Category>> getCategories({bool forceRefresh = false}) async {
    if (shouldFail) throw const Network();
    return fakeCategories;
  }

  @override
  Future<List<Question>> getQuestions({
    required int amount,
    int? categoryId,
    String? difficulty,
  }) async => const <Question>[];

  @override
  Future<void> resetSession() async {}
}

GameSetupViewModel _buildViewModel({
  bool passAndPlay = false,
  int? initialCategoryId,
  String? initialDifficulty,
}) {
  return GameSetupViewModel(
    repository: FakeTriviaRepository(random: Random(1)),
    passAndPlay: passAndPlay,
    initialCategoryId: initialCategoryId,
    initialDifficulty: initialDifficulty,
  );
}

void main() {
  group('loading categories', () {
    test('starts loading, then holds the 3 sample categories', () async {
      final viewModel = _buildViewModel();

      expect(viewModel.loadState, SetupLoadState.loading);
      expect(viewModel.canStart, isFalse);

      await viewModel.loadCategories();

      expect(viewModel.loadState, SetupLoadState.ready);
      expect(viewModel.categories, hasLength(3));
      expect(viewModel.canStart, isTrue);
      viewModel.dispose();
    });

    test('keeps an error message and can retry', () async {
      final repository = _FlakyTriviaRepository();
      final viewModel = GameSetupViewModel(repository: repository);

      await viewModel.loadCategories();

      expect(viewModel.loadState, SetupLoadState.error);
      expect(viewModel.errorMessage, const Network().message);
      expect(viewModel.canStart, isFalse);

      repository.shouldFail = false;
      await viewModel.loadCategories();

      expect(viewModel.loadState, SetupLoadState.ready);
      expect(viewModel.errorMessage, isNull);
      viewModel.dispose();
    });

    test('forgets an initial category that does not exist', () async {
      final viewModel = _buildViewModel(initialCategoryId: 999);

      await viewModel.loadCategories();

      expect(viewModel.categoryId, isNull);
      viewModel.dispose();
    });

    test('keeps an initial category that exists', () async {
      final viewModel = _buildViewModel(initialCategoryId: 22);

      await viewModel.loadCategories();

      expect(viewModel.categoryId, 22);
      viewModel.dispose();
    });
  });

  group('choices', () {
    test('an unknown initial difficulty is ignored', () {
      final viewModel = _buildViewModel(initialDifficulty: 'extreme');

      expect(viewModel.difficulty, isNull);
      viewModel.dispose();
    });

    test('amount stays between 5 and 50', () {
      final viewModel = _buildViewModel();

      viewModel.setAmount(2);
      expect(viewModel.amount, 5);
      viewModel.setAmount(80);
      expect(viewModel.amount, 50);
      viewModel.setAmount(25);
      expect(viewModel.amount, 25);
      viewModel.dispose();
    });

    test('player count stays between 2 and 4', () {
      final viewModel = _buildViewModel();

      viewModel.setPlayerCount(1);
      expect(viewModel.playerCount, 2);
      viewModel.setPlayerCount(9);
      expect(viewModel.playerCount, 4);
      viewModel.dispose();
    });

    test('notifies its listeners when a choice changes', () {
      final viewModel = _buildViewModel();
      var calls = 0;
      viewModel.addListener(() => calls++);

      viewModel.selectDifficulty('hard');
      viewModel.selectCategory(9);
      viewModel.setAmount(20);

      expect(calls, 3);
      viewModel.dispose();
    });
  });

  group('starting a game', () {
    test('pass-and-play needs a name in every shown field', () async {
      final viewModel = _buildViewModel(passAndPlay: true);
      await viewModel.loadCategories();

      expect(viewModel.canStart, isFalse);

      viewModel.nameController(0).text = 'Mona';
      expect(viewModel.canStart, isFalse);

      viewModel.nameController(1).text = '   ';
      expect(viewModel.canStart, isFalse);

      viewModel.nameController(1).text = 'Sara';
      expect(viewModel.canStart, isTrue);
      viewModel.dispose();
    });

    test('names in hidden fields do not matter', () async {
      final viewModel = _buildViewModel(passAndPlay: true);
      await viewModel.loadCategories();
      viewModel.nameController(0).text = 'Mona';
      viewModel.nameController(1).text = 'Sara';

      viewModel.setPlayerCount(3);
      expect(viewModel.canStart, isFalse);

      viewModel.setPlayerCount(2);
      expect(viewModel.canStart, isTrue);
      viewModel.dispose();
    });

    test('builds a solo config', () async {
      final viewModel = _buildViewModel();
      await viewModel.loadCategories();
      viewModel.selectCategory(22);
      viewModel.selectDifficulty('easy');
      viewModel.setAmount(15);

      final config = viewModel.buildConfig();

      expect(config.mode, GameMode.solo);
      expect(config.categoryId, 22);
      expect(config.difficulty, 'easy');
      expect(config.amount, 15);
      expect(config.playerNames, <String>['Player 1']);
      expect(config.timePerQuestionSec, 20);
      viewModel.dispose();
    });

    test('builds a pass-and-play config with trimmed names', () async {
      final viewModel = _buildViewModel(passAndPlay: true);
      await viewModel.loadCategories();
      viewModel.setPlayerCount(3);
      viewModel.nameController(0).text = ' Mona ';
      viewModel.nameController(1).text = 'Sara';
      viewModel.nameController(2).text = 'Omar';
      viewModel.nameController(3).text = 'Not shown';

      final config = viewModel.buildConfig();

      expect(config.mode, GameMode.passAndPlay);
      expect(config.isPassAndPlay, isTrue);
      expect(config.playerNames, <String>['Mona', 'Sara', 'Omar']);
      expect(config.categoryId, isNull);
      expect(config.difficulty, isNull);
      viewModel.dispose();
    });
  });

  group('checking the input', () {
    test('the same name twice is not allowed (any case)', () async {
      final viewModel = _buildViewModel(passAndPlay: true);
      await viewModel.loadCategories();
      viewModel.nameController(0).text = 'Mona';
      viewModel.nameController(1).text = ' mona ';

      expect(viewModel.canStart, isFalse);
      expect(viewModel.nameError(0), isNull);
      expect(viewModel.nameError(1), 'This name is already used');

      viewModel.nameController(1).text = 'Sara';
      expect(viewModel.nameError(1), isNull);
      expect(viewModel.canStart, isTrue);
      viewModel.dispose();
    });

    test('an empty name shows an error only after it was used', () async {
      final viewModel = _buildViewModel(passAndPlay: true);
      await viewModel.loadCategories();

      expect(viewModel.nameError(0), isNull);

      viewModel.nameController(0).text = 'Mona';
      viewModel.nameController(0).text = '';
      expect(viewModel.nameError(0), 'Enter a name');
      viewModel.dispose();
    });

    test('there are no name errors in a solo game', () async {
      final viewModel = _buildViewModel();
      await viewModel.loadCategories();

      expect(viewModel.nameError(0), isNull);
      expect(viewModel.formError, isNull);
      expect(viewModel.canStart, isTrue);
      viewModel.dispose();
    });
  });

  group('playing a question pack', () {
    test('the config keeps the pack id', () async {
      final viewModel = GameSetupViewModel(
        repository: FakeTriviaRepository(random: Random(1)),
        packId: 'pack-1',
      );
      await viewModel.loadCategories();

      final config = viewModel.buildConfig();

      expect(config.mode, GameMode.pack);
      expect(config.packId, 'pack-1');
      viewModel.dispose();
    });

    test('a pack with friends is still pass-and-play and keeps the id', () {
      final viewModel = GameSetupViewModel(
        repository: FakeTriviaRepository(random: Random(1)),
        passAndPlay: true,
        packId: 'pack-1',
      );
      viewModel.nameController(0).text = 'Mona';
      viewModel.nameController(1).text = 'Sara';

      final config = viewModel.buildConfig();

      expect(config.mode, GameMode.passAndPlay);
      expect(config.packId, 'pack-1');
      viewModel.dispose();
    });
  });
}
