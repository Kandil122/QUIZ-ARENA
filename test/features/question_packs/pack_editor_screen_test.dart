import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/data/repositories/fake_pack_repository.dart';
import 'package:quiz_arena/domain/models/question_pack.dart';
import 'package:quiz_arena/features/question_packs/pack_editor_screen.dart';
import 'package:quiz_arena/features/question_packs/pack_editor_view_model.dart';

const Size _phone = Size(400, 800);
const Size _wide = Size(1200, 800);

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
}

Future<PackEditorViewModel> _pumpEditor(
  WidgetTester tester, {
  required Size size,
  String? packId,
  ThemeData? theme,
  List<QuestionPack>? saved,
}) async {
  _setSize(tester, size);
  addTearDown(tester.view.reset);

  final viewModel = PackEditorViewModel(
    repository: FakePackRepository(random: Random(2)),
    authorUid: 'fake-uid-1',
    packId: packId,
  );
  addTearDown(viewModel.dispose);
  await viewModel.load();
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light(),
      home: ChangeNotifierProvider<PackEditorViewModel>.value(
        value: viewModel,
        child: PackEditorScreen(onSaved: (pack) => saved?.add(pack)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return viewModel;
}

Finder _field(String key) => find.byKey(ValueKey<String>(key));

void main() {
  testWidgets('phone: new pack shows details and one question', (tester) async {
    final viewModel = await _pumpEditor(tester, size: _phone);
    final id = viewModel.questions.single.id;

    expect(find.text('New pack'), findsOneWidget);
    expect(_field('pack-title'), findsOneWidget);
    expect(_field('pack-description'), findsOneWidget);
    expect(find.text('Question 1'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      expect(_field('option-$id-$i'), findsOneWidget);
    }
    expect(find.text('Correct answer'), findsOneWidget);
    expect(
      find.text('Add 4 more to play this pack (5 needed).'),
      findsOneWidget,
    );
  });

  testWidgets('phone: marks the correct answer and adds questions', (
    tester,
  ) async {
    final viewModel = await _pumpEditor(tester, size: _phone);
    final question = viewModel.questions.single;

    await tester.tap(find.byKey(ValueKey<String>('correct-${question.id}-2')));
    await tester.pump();
    expect(question.correctIndex, 2);
    expect(find.byTooltip('Option C is the correct answer'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Add question'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Add question'));
    await tester.pumpAndSettle();
    expect(viewModel.questions, hasLength(2));
    expect(find.text('Questions (2)'), findsOneWidget);
  });

  testWidgets('typed text survives rotation to the wide layout and back', (
    tester,
  ) async {
    final viewModel = await _pumpEditor(tester, size: _phone);
    final id = viewModel.questions.single.id;

    await tester.enterText(_field('pack-title'), 'Space trivia');
    await tester.enterText(_field('question-text-$id'), 'Red planet?');
    await tester.enterText(_field('option-$id-1'), 'Mars');

    _setSize(tester, _wide);
    await tester.pumpAndSettle();
    expect(find.text('Space trivia'), findsOneWidget);
    expect(find.text('Mars'), findsOneWidget);
    // The question list on the left previews the question text.
    expect(find.text('Red planet?'), findsNWidgets(2));

    _setSize(tester, _phone);
    await tester.pumpAndSettle();
    expect(find.text('Space trivia'), findsOneWidget);
    expect(find.text('Red planet?'), findsOneWidget);
    expect(find.text('Mars'), findsOneWidget);
  });

  testWidgets('wide: picks a question from the list (dark theme)', (
    tester,
  ) async {
    final viewModel = await _pumpEditor(
      tester,
      size: _wide,
      packId: 'fake-pack-1',
      theme: AppTheme.dark(),
    );

    final context = tester.element(find.byType(PackEditorScreen));
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(find.text('Edit pack'), findsOneWidget);
    expect(find.text('Question 1'), findsOneWidget);

    final second = viewModel.questions[1];
    await tester.tap(find.text(second.text.text).first);
    await tester.pumpAndSettle();

    expect(viewModel.selectedIndex, 1);
    expect(find.text('Question 2'), findsOneWidget);
    expect(_field('question-text-${second.id}'), findsOneWidget);
  });

  testWidgets('save highlights missing fields, then saves', (tester) async {
    final saved = <QuestionPack>[];
    final viewModel = await _pumpEditor(tester, size: _phone, saved: saved);
    final id = viewModel.questions.single.id;

    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(find.text('Give the pack a title.'), findsOneWidget);
    expect(find.text('Write the question.'), findsOneWidget);
    expect(find.text('Fix the highlighted fields first.'), findsOneWidget);
    expect(saved, isEmpty);

    await tester.enterText(_field('pack-title'), 'Space');
    await tester.enterText(_field('question-text-$id'), 'Red planet?');
    for (final (i, option) in ['Venus', 'Mars', 'Earth', 'Moon'].indexed) {
      await tester.enterText(_field('option-$id-$i'), option);
    }
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    expect(saved.single.title, 'Space');
    expect(saved.single.questions.single.options[1], 'Mars');
  });

  testWidgets('back with unsaved changes asks before discarding', (
    tester,
  ) async {
    _setSize(tester, _phone);
    addTearDown(tester.view.reset);
    final viewModel = PackEditorViewModel(
      repository: FakePackRepository(),
      authorUid: 'fake-uid-1',
    );
    addTearDown(viewModel.dispose);
    await viewModel.load();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      ChangeNotifierProvider<PackEditorViewModel>.value(
                        value: viewModel,
                        child: PackEditorScreen(onSaved: (_) {}),
                      ),
                ),
              ),
              child: const Text('Open editor'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open editor'));
    await tester.pumpAndSettle();

    await tester.enterText(_field('pack-title'), 'Draft');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);

    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('Draft'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.byType(PackEditorScreen), findsNothing);
    expect(find.text('Open editor'), findsOneWidget);
  });

  testWidgets('imported packs show a message instead of the editor', (
    tester,
  ) async {
    final repository = FakePackRepository();
    final imported = (await repository.list()).firstWhere((p) => p.isImported);
    _setSize(tester, _phone);
    addTearDown(tester.view.reset);
    final viewModel = PackEditorViewModel(
      repository: repository,
      authorUid: 'fake-uid-1',
      packId: imported.id,
    );
    addTearDown(viewModel.dispose);
    await viewModel.load();

    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider<PackEditorViewModel>.value(
          value: viewModel,
          child: PackEditorScreen(onSaved: (_) {}),
        ),
      ),
    );

    expect(find.textContaining('cannot be edited'), findsOneWidget);
    expect(find.text('Save'), findsNothing);
  });
}
