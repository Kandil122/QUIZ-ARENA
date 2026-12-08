import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/repositories/fake_pack_repository.dart';
import 'package:quiz_arena/domain/models/question_pack.dart';
import 'package:quiz_arena/features/question_packs/pack_editor_view_model.dart';

class _BrokenPackRepository extends FakePackRepository {
  @override
  Future<QuestionPack> create(QuestionPack pack) async =>
      throw StateError('disk error');
}

void _fill(QuestionDraft question, String text, List<String> options) {
  question.text.text = text;
  for (var i = 0; i < options.length; i++) {
    question.options[i].text = options[i];
  }
}

void main() {
  late FakePackRepository repository;

  setUp(() => repository = FakePackRepository(random: Random(7)));

  PackEditorViewModel editor({String? packId}) {
    final viewModel = PackEditorViewModel(
      repository: repository,
      authorUid: 'fake-uid-1',
      packId: packId,
    );
    addTearDown(viewModel.dispose);
    return viewModel;
  }

  test('a new pack starts with one empty question and no changes', () async {
    final viewModel = editor();
    await viewModel.load();

    expect(viewModel.status, PackEditorStatus.ready);
    expect(viewModel.isNew, isTrue);
    expect(viewModel.questions, hasLength(1));
    expect(viewModel.hasUnsavedChanges, isFalse);
    expect(viewModel.isValid, isFalse);
  });

  test('saving an incomplete pack shows errors and stores nothing', () async {
    final viewModel = editor();
    await viewModel.load();
    viewModel.title.text = 'Space';

    expect(await viewModel.save(), isNull);
    expect(viewModel.showErrors, isTrue);
    expect(viewModel.titleError, isNull);
    expect(viewModel.questions.single.textError, isNotNull);
    expect(await repository.list(), hasLength(2));
  });

  test('duplicate options are reported', () async {
    final viewModel = editor();
    await viewModel.load();
    _fill(viewModel.questions.single, 'Q?', ['Mars', 'mars ', 'Venus', 'X']);

    expect(viewModel.questions.single.optionError(0), isNull);
    expect(viewModel.questions.single.optionError(1), 'Same as option A.');
  });

  test('saves a new pack with its questions in order', () async {
    final viewModel = editor();
    await viewModel.load();
    viewModel
      ..title.text = '  Space  '
      ..description.text = 'Planets and stars';
    _fill(viewModel.questions.single, 'Red planet?', [
      'Venus',
      'Mars',
      'A',
      'B',
    ]);
    viewModel
      ..setCorrectIndex(viewModel.questions.single, 1)
      ..addQuestion();
    _fill(viewModel.questions[1], 'Closest star?', ['Sun', 'Vega', 'C', 'D']);
    viewModel.moveQuestion(1, -1);
    expect(viewModel.hasUnsavedChanges, isTrue);

    final saved = await viewModel.save();

    expect(saved, isNotNull);
    expect(saved!.title, 'Space');
    expect(saved.authorUid, 'fake-uid-1');
    expect(saved.questions.map((q) => q.text), [
      'Closest star?',
      'Red planet?',
    ]);
    expect(saved.questions[1].correctIndex, 1);
    expect(viewModel.hasUnsavedChanges, isFalse);
    expect(await repository.get(saved.id), saved);
  });

  test('editing loads the pack and updates it', () async {
    final viewModel = editor(packId: 'fake-pack-1');
    await viewModel.load();

    expect(viewModel.isNew, isFalse);
    expect(viewModel.title.text, 'Quick Maths');
    final count = viewModel.questions.length;
    expect(count, greaterThan(1));
    expect(viewModel.hasUnsavedChanges, isFalse);

    viewModel.removeQuestion(0);
    viewModel.title.text = 'Quicker Maths';
    final saved = await viewModel.save();

    expect(saved!.questions, hasLength(count - 1));
    expect((await repository.get('fake-pack-1'))!.title, 'Quicker Maths');
  });

  test('imported and unknown packs cannot be edited', () async {
    final packs = await repository.list();
    final imported = packs.firstWhere((pack) => pack.isImported);

    final importedEditor = editor(packId: imported.id);
    await importedEditor.load();
    expect(importedEditor.status, PackEditorStatus.notFound);

    final missing = editor(packId: 'nope');
    await missing.load();
    expect(missing.status, PackEditorStatus.notFound);
  });

  test('removing the selected last question selects the new last', () async {
    final viewModel = editor();
    await viewModel.load();
    viewModel
      ..addQuestion()
      ..addQuestion();
    expect(viewModel.selectedIndex, 2);

    viewModel.removeQuestion(2);
    expect(viewModel.selectedIndex, 1);
    viewModel
      ..removeQuestion(0)
      ..removeQuestion(0);
    expect(viewModel.questions, isEmpty);
    expect(viewModel.questionsError, isNotNull);
    expect(viewModel.selectedQuestion, isNull);
  });

  test('a storage error is thrown as an AppException', () async {
    final viewModel = PackEditorViewModel(
      repository: _BrokenPackRepository(),
      authorUid: 'fake-uid-1',
    );
    addTearDown(viewModel.dispose);
    await viewModel.load();
    viewModel.title.text = 'Space';
    _fill(viewModel.questions.single, 'Q?', ['A', 'B', 'C', 'D']);

    await expectLater(viewModel.save(), throwsA(isA<AppException>()));
    expect(viewModel.isSaving, isFalse);
    expect(viewModel.hasUnsavedChanges, isTrue);
  });
}
