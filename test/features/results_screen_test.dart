import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/core/theme/theme_extensions.dart';
import 'package:quiz_arena/data/repositories/fake_local_data.dart';
import 'package:quiz_arena/data/repositories/fake_match_repository.dart';
import 'package:quiz_arena/domain/models/match.dart';
import 'package:quiz_arena/features/results/results_screen.dart';
import 'package:quiz_arena/features/results/results_view_model.dart';

const Size _phone = Size(400, 800);
const Size _landscape = Size(900, 500);

ResultsViewModel _buildViewModel(String matchId) =>
    ResultsViewModel(repository: FakeMatchRepository(), matchId: matchId);

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _pumpResults(
  WidgetTester tester, {
  required ResultsViewModel viewModel,
  ThemeData? theme,
  ValueChanged<Match>? onChallenge,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light(),
      home: ChangeNotifierProvider<ResultsViewModel>(
        create: (_) {
          viewModel.load();
          return viewModel;
        },
        child: ResultsScreen(onChallenge: onChallenge ?? (_) {}),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the score, the breakdown and the buttons', (tester) async {
    _setSize(tester, _phone);
    final viewModel = _buildViewModel('fake-match-4');

    await _pumpResults(tester, viewModel: viewModel);

    expect(find.text('Results'), findsOneWidget);
    expect(find.text('45'), findsOneWidget);
    expect(find.text('3 of 5 correct'), findsOneWidget);
    expect(find.text('Correct'), findsOneWidget);
    expect(find.text('Wrong'), findsOneWidget);
    expect(find.text('Skipped'), findsWidgets);
    expect(find.text('Avg time'), findsOneWidget);
    expect(find.text('8.0 s'), findsOneWidget);
    expect(find.text('Play again'), findsOneWidget);
    expect(find.text('Challenge a friend'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Players'), findsNothing);
  });

  testWidgets('the review shows the right answer of a wrong one', (
    tester,
  ) async {
    _setSize(tester, _phone);
    final viewModel = _buildViewModel('fake-match-4');
    await _pumpResults(tester, viewModel: viewModel);

    await tester.scrollUntilVisible(
      find.text('5. What is 2 to the power of 10?'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('Your answer: 1000'), findsOneWidget);
    expect(find.text('Correct answer: 1024'), findsOneWidget);
    expect(find.byIcon(Icons.cancel), findsOneWidget);
  });

  testWidgets('a skipped question is marked as skipped', (tester) async {
    _setSize(tester, _phone);
    final viewModel = _buildViewModel('fake-match-4');
    await _pumpResults(tester, viewModel: viewModel);

    await tester.scrollUntilVisible(
      find.text('3. What is 15% of 200?'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.byIcon(Icons.remove_circle_outline), findsOneWidget);
    expect(find.text('Correct answer: 30'), findsOneWidget);
  });

  testWidgets('pass-and-play lists the players and switches the review', (
    tester,
  ) async {
    _setSize(tester, _phone);
    final viewModel = _buildViewModel('fake-match-3');
    await _pumpResults(tester, viewModel: viewModel);

    expect(find.text('Players'), findsOneWidget);
    expect(find.textContaining(fakeLocalPlayer.nickname), findsWidgets);
    expect(find.textContaining(fakeFriendPlayer.nickname), findsWidgets);

    await tester.tap(
      find.byKey(ValueKey<String>('player-chip-${fakeFriendPlayer.id}')),
    );
    await tester.pumpAndSettle();

    expect(viewModel.selected.playerId, fakeFriendPlayer.id);
    expect(find.text('${viewModel.selected.points}'), findsOneWidget);
  });

  testWidgets('phone uses one column and wide uses two', (tester) async {
    _setSize(tester, _phone);
    await _pumpResults(tester, viewModel: _buildViewModel('fake-match-4'));

    final phoneReview = tester.getTopLeft(find.text('Review'));
    expect(phoneReview.dx, lessThan(100));

    _setSize(tester, _landscape);
    await tester.pumpAndSettle();

    final wideReview = tester.getTopLeft(find.text('Review'));
    expect(wideReview.dx, greaterThan(450));
    expect(tester.takeException(), isNull);
  });

  testWidgets('rotation keeps the chosen player', (tester) async {
    _setSize(tester, _phone);
    final viewModel = _buildViewModel('fake-match-3');
    await _pumpResults(tester, viewModel: viewModel);

    await tester.tap(
      find.byKey(ValueKey<String>('player-chip-${fakeFriendPlayer.id}')),
    );
    await tester.pumpAndSettle();

    _setSize(tester, _landscape);
    await tester.pumpAndSettle();

    expect(viewModel.selected.playerId, fakeFriendPlayer.id);
    expect(find.text(fakeFriendPlayer.nickname), findsWidgets);

    _setSize(tester, _phone);
    await tester.pumpAndSettle();

    expect(viewModel.selected.playerId, fakeFriendPlayer.id);
  });

  testWidgets('an unknown game shows an error with a retry button', (
    tester,
  ) async {
    _setSize(tester, _phone);

    await _pumpResults(tester, viewModel: _buildViewModel('nope'));

    expect(find.text('This game could not be found.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('challenge button passes the shown game on', (tester) async {
    _setSize(tester, _phone);
    Match? challenged;
    await _pumpResults(
      tester,
      viewModel: _buildViewModel('fake-match-1'),
      onChallenge: (match) => challenged = match,
    );

    await tester.tap(find.text('Challenge a friend'));
    await tester.pump();

    expect(challenged?.id, 'fake-match-1');
  });

  testWidgets('a pass-and-play game cannot be sent as a challenge', (
    tester,
  ) async {
    _setSize(tester, _phone);
    await _pumpResults(tester, viewModel: _buildViewModel('fake-match-3'));

    expect(find.text('Challenge a friend'), findsNothing);
  });

  for (final entry in <String, ThemeData>{
    'light': AppTheme.light(),
    'dark': AppTheme.dark(),
  }.entries) {
    testWidgets('review uses the right colours in the ${entry.key} theme', (
      tester,
    ) async {
      _setSize(tester, _phone);
      final quiz = entry.value.extension<QuizColors>()!;
      await _pumpResults(
        tester,
        viewModel: _buildViewModel('fake-match-4'),
        theme: entry.value,
      );

      await tester.scrollUntilVisible(
        find.text('5. What is 2 to the power of 10?'),
        200,
        scrollable: find.byType(Scrollable).first,
      );

      final wrongIcon = tester.widget<Icon>(find.byIcon(Icons.cancel));
      final rightIcon = tester.widget<Icon>(
        find.byIcon(Icons.check_circle).first,
      );
      expect(wrongIcon.color, quiz.wrong);
      expect(rightIcon.color, quiz.correct);
    });
  }
}
