import 'package:flutter/widgets.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/models/category.dart';
import '../../domain/models/game_config.dart';
import '../../domain/models/game_mode.dart';
import '../../domain/repositories/trivia_repository.dart';

enum SetupLoadState { loading, ready, error }

/// State of the Game Setup screen.
///
/// It is provided above the screen, so rotating the device keeps the
/// choices. The player name fields use controllers held here for the same
/// reason. Full validation is added in B-09.
class GameSetupViewModel extends ChangeNotifier {
  GameSetupViewModel({
    required this._repository,
    this._passAndPlay = false,
    int? initialCategoryId,
    String? initialDifficulty,
  }) : _categoryId = initialCategoryId,
       _difficulty = difficulties.contains(initialDifficulty)
           ? initialDifficulty
           : null {
    for (final controller in _nameControllers) {
      controller.addListener(_notify);
    }
  }

  static const List<String> difficulties = <String>['easy', 'medium', 'hard'];

  final TriviaRepository _repository;
  final List<TextEditingController> _nameControllers =
      List<TextEditingController>.generate(
        GameConfig.maxPlayers,
        (_) => TextEditingController(),
      );

  SetupLoadState _loadState = SetupLoadState.loading;
  String? _errorMessage;
  List<Category> _categories = const <Category>[];
  int? _categoryId;
  String? _difficulty;
  int _amount = 10;
  bool _passAndPlay;
  int _playerCount = GameConfig.minPlayers;
  bool _disposed = false;

  SetupLoadState get loadState => _loadState;
  String? get errorMessage => _errorMessage;
  List<Category> get categories => _categories;

  /// Null means any category.
  int? get categoryId => _categoryId;

  /// Null means any difficulty.
  String? get difficulty => _difficulty;
  int get amount => _amount;
  bool get passAndPlay => _passAndPlay;
  int get playerCount => _playerCount;

  TextEditingController nameController(int index) => _nameControllers[index];

  /// The Start button is enabled when the categories are loaded and, for
  /// pass-and-play, every shown name field has text.
  bool get canStart {
    if (_loadState != SetupLoadState.ready) return false;
    if (!_passAndPlay) return true;
    for (var i = 0; i < _playerCount; i++) {
      if (_nameControllers[i].text.trim().isEmpty) return false;
    }
    return true;
  }

  Future<void> loadCategories() async {
    _loadState = SetupLoadState.loading;
    _errorMessage = null;
    _notify();
    try {
      _categories = await _repository.getCategories();
      final stillThere = _categories.any((c) => c.id == _categoryId);
      if (!stillThere) _categoryId = null;
      _loadState = SetupLoadState.ready;
    } catch (error) {
      _errorMessage = AppException.fromError(error).message;
      _loadState = SetupLoadState.error;
    }
    _notify();
  }

  void selectCategory(int? categoryId) {
    _categoryId = categoryId;
    _notify();
  }

  void selectDifficulty(String? difficulty) {
    _difficulty = difficulty;
    _notify();
  }

  void setAmount(int value) {
    final clamped = value.clamp(GameConfig.minAmount, GameConfig.maxAmount);
    _amount = clamped.toInt();
    _notify();
  }

  void setPassAndPlay(bool value) {
    _passAndPlay = value;
    _notify();
  }

  void setPlayerCount(int value) {
    final clamped = value.clamp(GameConfig.minPlayers, GameConfig.maxPlayers);
    _playerCount = clamped.toInt();
    _notify();
  }

  /// The choices as a [GameConfig], ready for the Question screen.
  GameConfig buildConfig() {
    final names = <String>[];
    if (_passAndPlay) {
      for (var i = 0; i < _playerCount; i++) {
        names.add(_nameControllers[i].text.trim());
      }
    } else {
      names.add('Player 1');
    }
    return GameConfig(
      mode: _passAndPlay ? GameMode.passAndPlay : GameMode.solo,
      amount: _amount,
      playerNames: names,
      categoryId: _categoryId,
      difficulty: _difficulty,
    );
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final controller in _nameControllers) {
      controller.dispose();
    }
    super.dispose();
  }
}
