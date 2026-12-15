import 'package:flutter/widgets.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/app_exception.dart';
import '../../core/validation/pack_validators.dart';
import '../../domain/models/question_pack.dart';
import '../../domain/repositories/pack_repository.dart';

export '../../core/validation/pack_validators.dart' show optionLabel;

enum PackEditorStatus { loading, ready, notFound, error }

/// Limits on what a player can type, taken from [PackValidators].
abstract final class PackEditorLimits {
  static const int titleLength = PackValidators.titleMaxLength;
  static const int descriptionLength = PackValidators.descriptionMaxLength;
  static const int questionLength = PackValidators.questionMaxLength;
  static const int optionLength = PackValidators.optionMaxLength;
  static const int maxQuestions = PackValidators.maxQuestions;
}

/// One question while it is being edited. Its text lives in controllers so
/// nothing typed is lost when the layout changes.
class QuestionDraft {
  QuestionDraft._({
    required this.id,
    required String text,
    required List<String> options,
    required this.correctIndex,
  }) : text = TextEditingController(text: text),
       options = List<TextEditingController>.unmodifiable(
         options.map((option) => TextEditingController(text: option)),
       );

  factory QuestionDraft.empty() => QuestionDraft._(
    id: const Uuid().v4(),
    text: '',
    options: const <String>['', '', '', ''],
    correctIndex: 0,
  );

  factory QuestionDraft.fromQuestion(PackQuestion question) => QuestionDraft._(
    id: question.id,
    text: question.text,
    options: question.options,
    correctIndex: question.correctIndex,
  );

  static const int optionCount = PackValidators.optionCount;

  final String id;
  final TextEditingController text;
  final List<TextEditingController> options;
  int correctIndex;

  /// Every controller of this question, to rebuild when any text changes.
  Listenable get listenable => Listenable.merge(<Listenable>[text, ...options]);

  List<String> get _optionTexts => <String>[
    for (final option in options) option.text,
  ];

  /// Error for the question text, or null.
  String? get textError => PackValidators.questionText(text.text);

  /// Error for the option at [index], or null. A repeated option names the
  /// option above it that it repeats.
  String? optionError(int index) =>
      PackValidators.optionErrors(_optionTexts)[index];

  /// Error for the correct answer, or null.
  String? get correctError => PackValidators.correctIndex(correctIndex);

  bool get hasErrors =>
      PackValidators.question(
        text: text.text,
        options: _optionTexts,
        correctIndex: correctIndex,
      ) !=
      null;

  PackQuestion toQuestion({required String packId, required int position}) =>
      PackQuestion(
        id: id,
        packId: packId,
        position: position,
        text: text.text.trim(),
        options: <String>[for (final option in options) option.text.trim()],
        correctIndex: correctIndex,
      );

  void dispose() {
    text.dispose();
    for (final option in options) {
      option.dispose();
    }
  }
}

/// State of the pack editor. Owner: Member C (C-04).
///
/// Provided above the screen by the route and holds every text controller,
/// so the typed text survives rotation and the phone/wide switch.
class PackEditorViewModel extends ChangeNotifier {
  PackEditorViewModel({
    required this.repository,
    required this.authorUid,
    this.packId,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    title.addListener(_markChanged);
    description.addListener(_markChanged);
  }

  final PackRepository repository;
  final String authorUid;

  /// The pack being edited, or null for a new pack.
  final String? packId;
  final DateTime Function() _clock;

  final TextEditingController title = TextEditingController();
  final TextEditingController description = TextEditingController();
  final List<QuestionDraft> _questions = <QuestionDraft>[];
  final List<QuestionDraft> _removed = <QuestionDraft>[];

  PackEditorStatus _status = PackEditorStatus.loading;
  String? _errorMessage;
  QuestionPack? _original;
  int _selectedIndex = 0;
  bool _showErrors = false;
  bool _hasChanges = false;
  bool _saving = false;
  bool _loading = false;
  bool _disposed = false;

  bool get isNew => packId == null;
  PackEditorStatus get status => _status;
  String? get errorMessage => _errorMessage;
  List<QuestionDraft> get questions => List.unmodifiable(_questions);

  /// The question shown on the right in the wide layout.
  int get selectedIndex => _selectedIndex;
  QuestionDraft? get selectedQuestion =>
      _questions.isEmpty ? null : _questions[_selectedIndex];

  /// Errors are shown once the player has tried to save.
  bool get showErrors => _showErrors;
  bool get hasUnsavedChanges => _hasChanges;
  bool get isSaving => _saving;
  bool get canAddQuestion => _questions.length < PackEditorLimits.maxQuestions;

  String? get titleError => PackValidators.title(title.text);

  String? get descriptionError => PackValidators.description(description.text);

  String? get questionsError => PackValidators.questionCount(_questions.length);

  bool get isValid =>
      titleError == null &&
      descriptionError == null &&
      questionsError == null &&
      !_questions.any((question) => question.hasErrors);

  /// Whether the pack, as typed now, could be played once saved.
  bool get isPlayable =>
      isValid && _questions.length >= PackValidators.minQuestionsToPlay;

  /// Loads the pack to edit, or starts a new pack with one empty question.
  /// Safe to call again after an error.
  Future<void> load() async {
    if (_loading) return;
    _loading = true;
    _status = PackEditorStatus.loading;
    _errorMessage = null;
    _notify();

    final id = packId;
    if (id == null) {
      _setQuestions(<QuestionDraft>[QuestionDraft.empty()]);
      _status = PackEditorStatus.ready;
    } else {
      try {
        final pack = await repository.get(id);
        if (pack == null || pack.isImported) {
          _status = PackEditorStatus.notFound;
        } else {
          _original = pack;
          title.text = pack.title;
          description.text = pack.description;
          _setQuestions(pack.questions.map(QuestionDraft.fromQuestion));
          _status = PackEditorStatus.ready;
        }
      } on Object catch (error) {
        _status = PackEditorStatus.error;
        _errorMessage = AppException.fromStorageError(error).message;
      }
    }
    // Filling the fields is not a change made by the player.
    _hasChanges = false;
    _loading = false;
    _notify();
  }

  void select(int index) {
    if (index < 0 || index >= _questions.length || index == _selectedIndex) {
      return;
    }
    _selectedIndex = index;
    _notify();
  }

  /// Adds an empty question at the end and selects it.
  void addQuestion() {
    if (!canAddQuestion) return;
    _questions.add(_listen(QuestionDraft.empty()));
    _selectedIndex = _questions.length - 1;
    _markChanged();
  }

  void removeQuestion(int index) {
    if (index < 0 || index >= _questions.length) return;
    // Disposed with the editor: its fields may still be on screen.
    _removed.add(_questions.removeAt(index));
    if (_selectedIndex >= _questions.length) {
      _selectedIndex = _questions.isEmpty ? 0 : _questions.length - 1;
    } else if (_selectedIndex > index) {
      _selectedIndex--;
    }
    _markChanged();
  }

  /// Moves the question at [index] one place up (-1) or down (+1).
  void moveQuestion(int index, int offset) {
    final target = index + offset;
    if (index < 0 ||
        index >= _questions.length ||
        target < 0 ||
        target >= _questions.length) {
      return;
    }
    final question = _questions.removeAt(index);
    _questions.insert(target, question);
    if (_selectedIndex == index) _selectedIndex = target;
    _markChanged();
  }

  void setCorrectIndex(QuestionDraft question, int index) {
    if (question.correctIndex == index) return;
    question.correctIndex = index;
    _markChanged();
  }

  /// Saves the pack. Returns null and shows the errors when something is
  /// missing. Throws an [AppException] if storing it fails.
  Future<QuestionPack?> save() async {
    if (_saving) return null;
    if (!isValid) {
      _showErrors = true;
      final firstInvalid = _questions.indexWhere((q) => q.hasErrors);
      if (firstInvalid >= 0) _selectedIndex = firstInvalid;
      _notify();
      return null;
    }

    _saving = true;
    _notify();
    try {
      final saved = await _store();
      _original = saved;
      _hasChanges = false;
      return saved;
    } on Object catch (error) {
      throw AppException.fromStorageError(error);
    } finally {
      _saving = false;
      _notify();
    }
  }

  Future<QuestionPack> _store() {
    final now = _clock();
    final original = _original;
    final id = original?.id ?? const Uuid().v4();
    final questions = <PackQuestion>[
      for (var i = 0; i < _questions.length; i++)
        _questions[i].toQuestion(packId: id, position: i),
    ];
    if (original == null) {
      return repository.create(
        QuestionPack(
          id: id,
          title: title.text.trim(),
          description: description.text.trim(),
          authorUid: authorUid,
          createdAt: now,
          updatedAt: now,
          questions: questions,
        ),
      );
    }
    return repository.update(
      original.copyWith(
        title: title.text.trim(),
        description: description.text.trim(),
        updatedAt: now,
        questions: questions,
      ),
    );
  }

  void _setQuestions(Iterable<QuestionDraft> drafts) {
    _removed.addAll(_questions);
    _questions
      ..clear()
      ..addAll(drafts.map(_listen));
    _selectedIndex = 0;
  }

  QuestionDraft _listen(QuestionDraft draft) {
    draft.listenable.addListener(_markChanged);
    return draft;
  }

  void _markChanged() {
    if (_loading) return;
    _hasChanges = true;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    title.dispose();
    description.dispose();
    for (final question in <QuestionDraft>[..._questions, ..._removed]) {
      question.dispose();
    }
    super.dispose();
  }
}
