import 'package:flutter/widgets.dart';

import '../../core/errors/app_exception.dart';
import '../../core/validation/game_validators.dart';
import '../../domain/models/category.dart';
import '../../domain/models/game_config.dart';
import '../../domain/models/game_mode.dart';
import '../../domain/repositories/trivia_repository.dart';

enum SetupLoadState { loading, ready, error }

/// State of the Game Setup screen.
///
/// It is provided above the screen, so rotating the device keeps the
/// choices. The player name fields use controllers held here for the same
/// reason. The input is checked with [GameValidators].
class GameSetupViewModel extends ChangeNotifier {
  GameSetupViewModel({
    required this._repository,
    this._passAndPlay = false,
    this.packId,
    int? initialCategoryId,
    String? initialDifficulty,
  }) : _categoryId = initialCategoryId,
       _difficulty = difficulties.contains(initialDifficulty)
           ? initialDifficulty
           : null {
    for (var i = 0; i < _nameControllers.length; i++) {
      _nameControllers[i].addListener(() => _onNameChanged(i));
    }
  }

  static const List<String> difficulties = <String>['easy', 'medium', 'hard'];

  final TriviaRepository _repository;
  final List<TextEditingController> _nameControllers =
      List<TextEditingController>.generate(
        GameConfig.maxPlayers,
        (_) => TextEditingController(),
      );

  /// Set when the game plays a question pack (from the Packs screen).
  final String? packId;

  // A name field shows "Enter a name" only after the player used it.
  final List<bool> _nameTouched = List<bool>.filled(
    GameConfig.maxPlayers,
    false,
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

  /// The names that are shown now, in order.
  List<String> get _shownNames => <String>[
    for (var i = 0; i < _playerCount; i++) _nameControllers[i].text,
  ];

  /// The error under the name field [index], or null when it is fine (or
  /// when the player did not use the field yet).
  String? nameError(int index) {
    if (!_passAndPlay) return null;
    final error = GameValidators.playerNameErrors(_shownNames)[index];
    if (error == null) return null;
    final isEmpty = _nameControllers[index].text.trim().isEmpty;
    if (isEmpty && !_nameTouched[index]) return null;
    return error;
  }

  /// A problem that is not about one field, for example a wrong number of
  /// questions or players. Null when everything is fine.
  String? get formError {
    final amountError = GameValidators.amount(_amount);
    if (amountError != null) return amountError;
    if (_passAndPlay) return GameValidators.playerCount(_playerCount);
    return null;
  }

  /// The Start button is enabled when the categories are loaded and the
  /// input is valid. Pass-and-play needs 2 to 4 different names.
  bool get canStart {
    if (_loadState != SetupLoadState.ready) return false;
    if (formError != null) return false;
    if (!_passAndPlay) return true;
    return GameValidators.playerNames(_shownNames) == null;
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

  void _onNameChanged(int index) {
    if (_nameControllers[index].text.isNotEmpty) _nameTouched[index] = true;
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
    final GameMode mode;
    if (_passAndPlay) {
      mode = GameMode.passAndPlay;
    } else if (packId != null) {
      mode = GameMode.pack;
    } else {
      mode = GameMode.solo;
    }
    return GameConfig(
      mode: mode,
      amount: _amount,
      playerNames: names,
      categoryId: _categoryId,
      difficulty: _difficulty,
      packId: packId,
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
