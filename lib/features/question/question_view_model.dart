import 'package:flutter/foundation.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/models/game_config.dart';
import '../../domain/models/question.dart';
import '../../domain/repositories/trivia_repository.dart';

enum QuestionLoadState { loading, ready, error }

/// How one answer option looks right now.
enum OptionStatus { idle, correct, wrong, dimmed, removed }

/// State of the Question screen.
///
/// It is provided above the screen, so rotating the device keeps the
/// current question, the answer and the lifelines.
///
/// Layout version (MS1): scoring is a simple placeholder and the timer
/// shows a fixed preview value. The real rules and the deadline timer
/// arrive with B-07 and B-08.
class QuestionViewModel extends ChangeNotifier {
  QuestionViewModel({required this._repository, required this.config});

  /// The timer turns to its warning colour at this many seconds or less.
  static const int warningSeconds = 5;

  final TriviaRepository _repository;
  final GameConfig config;

  QuestionLoadState _loadState = QuestionLoadState.loading;
  String? _errorMessage;
  List<Question> _questions = const <Question>[];
  int _index = 0;
  int? _selectedIndex;
  final Set<int> _removed = <int>{};
  bool _fiftyFiftyUsed = false;
  bool _skipUsed = false;
  int _score = 0;
  int _streak = 0;
  bool _disposed = false;

  QuestionLoadState get loadState => _loadState;
  String? get errorMessage => _errorMessage;
  int get totalQuestions => _questions.length;
  int get questionNumber => _index + 1;
  Question get current => _questions[_index];
  int get score => _score;
  int get streak => _streak;
  int get totalSeconds => config.timePerQuestionSec;

  /// The match the Results screen opens for now.
  ///
  /// TODO(B-10): save the real match and return its id.
  String get resultsMatchId =>
      config.isPassAndPlay ? 'fake-match-3' : 'fake-match-1';

  /// Fixed preview value until the real timer (B-08) is built.
  int get secondsLeft => totalSeconds * 7 ~/ 10;

  bool get answered => _selectedIndex != null;
  bool get isLast => _index >= _questions.length - 1;

  bool get canUseFiftyFifty =>
      _loadState == QuestionLoadState.ready && !_fiftyFiftyUsed && !answered;

  bool get canSkip =>
      _loadState == QuestionLoadState.ready &&
      !_skipUsed &&
      !answered &&
      !isLast;

  Future<void> load() async {
    _loadState = QuestionLoadState.loading;
    _errorMessage = null;
    _notify();
    try {
      _questions = await _repository.getQuestions(
        amount: config.amount,
        categoryId: config.categoryId,
        difficulty: config.difficulty,
      );
      _index = 0;
      _selectedIndex = null;
      _removed.clear();
      _loadState = QuestionLoadState.ready;
    } catch (error) {
      _errorMessage = AppException.fromError(error).message;
      _loadState = QuestionLoadState.error;
    }
    _notify();
  }

  OptionStatus statusOf(int optionIndex) {
    if (_removed.contains(optionIndex)) return OptionStatus.removed;
    if (!answered) return OptionStatus.idle;
    if (optionIndex == current.correctIndex) return OptionStatus.correct;
    if (optionIndex == _selectedIndex) return OptionStatus.wrong;
    return OptionStatus.dimmed;
  }

  void selectOption(int optionIndex) {
    if (_loadState != QuestionLoadState.ready) return;
    if (answered || _removed.contains(optionIndex)) return;
    _selectedIndex = optionIndex;
    if (optionIndex == current.correctIndex) {
      _score += _basePoints(current.difficulty);
      _streak++;
    } else {
      _streak = 0;
    }
    _notify();
  }

  /// Hides two wrong options. Placeholder until B-07.
  void useFiftyFifty() {
    if (!canUseFiftyFifty) return;
    _fiftyFiftyUsed = true;
    final wrong = <int>[
      for (var i = 0; i < current.options.length; i++)
        if (i != current.correctIndex) i,
    ];
    _removed.addAll(wrong.take(2));
    _notify();
  }

  /// Moves on without points. Placeholder until B-07.
  void skip() {
    if (!canSkip) return;
    _skipUsed = true;
    _moveToNext();
  }

  /// Moves to the next question after an answer. Does nothing on the last
  /// question: the screen opens the results instead.
  void next() {
    if (!answered || isLast) return;
    _moveToNext();
  }

  void _moveToNext() {
    _index++;
    _selectedIndex = null;
    _removed.clear();
    _notify();
  }

  static int _basePoints(String difficulty) {
    return switch (difficulty) {
      'easy' => 10,
      'medium' => 20,
      _ => 30,
    };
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
