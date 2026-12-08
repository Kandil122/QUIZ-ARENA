import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/domain/models/game_config.dart';
import 'package:quiz_arena/domain/models/game_mode.dart';
import 'package:quiz_arena/features/question/question_screen.dart';
import 'package:quiz_arena/features/question/question_view_model.dart';

import '../support/static_trivia_repository.dart';

const Size _phone = Size(400, 800);
const Size _landscape = Size(800, 400);

const GameConfig _config = GameConfig(
  mode: GameMode.solo,
  amount: 3,
  playerNames: <String>['Player 1'],
);

QuestionViewModel _buildViewModel() =>
    QuestionViewModel(repository: StaticTriviaRepository(), config: _config);

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _pumpQuestion(
  WidgetTester tester, {
  required QuestionViewModel viewModel,
  ThemeData? theme,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light(),
      home: ChangeNotifierProvider<QuestionViewModel>(
        create: (_) {
          viewModel.load();
          return viewModel;
        },
        child: const QuestionScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the question, 4 answers and the lifelines', (
    tester,
  ) async {
    _setSize(tester, _phone);

    await _pumpQuestion(tester, viewModel: _buildViewModel());

    expect(find.text('Question 1 of 3'), findsOneWidget);
    expect(find.text('Which planet is the Red Planet?'), findsOneWidget);
    for (final text in <String>['Venus', 'Mars', 'Jupiter', 'Mercury']) {
      expect(find.text(text), findsOneWidget);
    }
    expect(find.text('A'), findsOneWidget);
    expect(find.text('D'), findsOneWidget);
    expect(find.text('50/50'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
    expect(find.byIcon(Icons.volume_up), findsOneWidget);
    expect(find.byIcon(Icons.mic), findsOneWidget);
    expect(find.text('Score 0'), findsOneWidget);
    expect(find.text('Streak 0'), findsOneWidget);
    expect(find.text('14 s'), findsOneWidget);
  });

  testWidgets('answers stack in one column on a phone', (tester) async {
    _setSize(tester, _phone);

    await _pumpQuestion(tester, viewModel: _buildViewModel());

    final first = tester.getTopLeft(find.text('Venus'));
    final second = tester.getTopLeft(find.text('Mars'));
    expect(second.dy, greaterThan(first.dy));
    expect((second.dx - first.dx).abs(), lessThan(1));
  });

  testWidgets('tapping an answer shows the result and the next button', (
    tester,
  ) async {
    _setSize(tester, _phone);
    final viewModel = _buildViewModel();
    await _pumpQuestion(tester, viewModel: viewModel);

    expect(find.text('Next question'), findsNothing);

    await tester.tap(find.text('Mars'));
    await tester.pumpAndSettle();

    expect(find.text('Score 10'), findsOneWidget);
    expect(find.text('Streak 1'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.text('Next question'), findsOneWidget);
  });

  testWidgets('a wrong answer marks it and shows the right one', (
    tester,
  ) async {
    _setSize(tester, _phone);
    await _pumpQuestion(tester, viewModel: _buildViewModel());

    await tester.tap(find.text('Venus'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.cancel), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.text('Score 0'), findsOneWidget);
  });

  testWidgets('50/50 hides two answers and then turns off', (tester) async {
    _setSize(tester, _phone);
    final viewModel = _buildViewModel();
    await _pumpQuestion(tester, viewModel: viewModel);

    await tester.tap(find.text('50/50'));
    await tester.pumpAndSettle();

    final hidden = <int>[
      for (var i = 0; i < 4; i++)
        if (viewModel.statusOf(i) == OptionStatus.removed) i,
    ];
    expect(hidden, hasLength(2));
    expect(hidden, isNot(contains(1)));
    final button = tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.text('50/50'),
        matching: find.bySubtype<OutlinedButton>(),
      ),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('the next button moves to the next question', (tester) async {
    _setSize(tester, _phone);
    await _pumpQuestion(tester, viewModel: _buildViewModel());

    await tester.tap(find.text('Mars'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next question'));
    await tester.pumpAndSettle();

    expect(find.text('Question 2 of 3'), findsOneWidget);
    expect(find.text('How many continents are there?'), findsOneWidget);
    expect(find.text('Score 10'), findsOneWidget);
  });

  testWidgets('shows a loading indicator and then the question', (
    tester,
  ) async {
    _setSize(tester, _phone);
    final viewModel = _buildViewModel();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: ChangeNotifierProvider<QuestionViewModel>.value(
          value: viewModel,
          child: const QuestionScreen(),
        ),
      ),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await viewModel.load();
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Question 1 of 3'), findsOneWidget);
  });

  testWidgets('wide layout shows the answers as a 2x2 grid', (tester) async {
    _setSize(tester, _landscape);

    await _pumpQuestion(tester, viewModel: _buildViewModel());

    final a = tester.getTopLeft(find.text('Venus'));
    final b = tester.getTopLeft(find.text('Mars'));
    final c = tester.getTopLeft(find.text('Jupiter'));
    final d = tester.getTopLeft(find.text('Mercury'));
    expect(b.dy, closeTo(a.dy, 1));
    expect(b.dx, greaterThan(a.dx));
    expect(d.dy, closeTo(c.dy, 1));
    expect(c.dy, greaterThan(a.dy));
    expect(c.dx, closeTo(a.dx, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('wide layout puts the question left of the answers', (
    tester,
  ) async {
    _setSize(tester, _landscape);

    await _pumpQuestion(tester, viewModel: _buildViewModel());

    final question = tester.getTopLeft(
      find.text('Which planet is the Red Planet?'),
    );
    final answer = tester.getTopLeft(find.text('Venus'));
    expect(question.dx, lessThan(400));
    expect(answer.dx, greaterThan(400));
  });

  testWidgets('rotation keeps the question, the answer and the lifeline', (
    tester,
  ) async {
    _setSize(tester, _phone);
    final viewModel = _buildViewModel();
    await _pumpQuestion(tester, viewModel: viewModel);

    await tester.tap(find.text('Mars'));
    await tester.pumpAndSettle();

    _setSize(tester, _landscape);
    await tester.pumpAndSettle();

    expect(find.text('Which planet is the Red Planet?'), findsOneWidget);
    expect(find.text('Score 10'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.text('Next question'), findsOneWidget);

    _setSize(tester, _phone);
    await tester.pumpAndSettle();

    expect(viewModel.answered, isTrue);
    expect(find.text('Score 10'), findsOneWidget);
  });

  testWidgets('50/50 stays used after a rotation', (tester) async {
    _setSize(tester, _phone);
    final viewModel = _buildViewModel();
    await _pumpQuestion(tester, viewModel: viewModel);

    await tester.tap(find.text('50/50'));
    await tester.pumpAndSettle();
    _setSize(tester, _landscape);
    await tester.pumpAndSettle();

    final removed = <int>[
      for (var i = 0; i < 4; i++)
        if (viewModel.statusOf(i) == OptionStatus.removed) i,
    ];
    expect(removed, hasLength(2));
    expect(viewModel.canUseFiftyFifty, isFalse);
  });
}
