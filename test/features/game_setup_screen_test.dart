import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/router/route_names.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/data/repositories/fake_trivia_repository.dart';
import 'package:quiz_arena/domain/models/category.dart';
import 'package:quiz_arena/domain/models/game_config.dart';
import 'package:quiz_arena/domain/models/question.dart';
import 'package:quiz_arena/domain/repositories/trivia_repository.dart';
import 'package:quiz_arena/features/game_setup/game_setup_screen.dart';
import 'package:quiz_arena/features/game_setup/game_setup_view_model.dart';

const Size _phone = Size(400, 800);
const Size _landscape = Size(800, 400);

class _AlwaysFailing implements TriviaRepository {
  @override
  Future<List<Category>> getCategories({bool forceRefresh = false}) async {
    throw const Network();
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

GameSetupViewModel _buildViewModel() =>
    GameSetupViewModel(repository: FakeTriviaRepository(random: Random(1)));

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _pumpSetup(
  WidgetTester tester, {
  required GameSetupViewModel viewModel,
  ThemeData? theme,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light(),
      home: ChangeNotifierProvider<GameSetupViewModel>(
        create: (_) {
          viewModel.loadCategories();
          return viewModel;
        },
        child: const GameSetupScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows every control on a phone', (tester) async {
    _setSize(tester, _phone);

    await _pumpSetup(tester, viewModel: _buildViewModel());

    expect(find.text('Game setup'), findsOneWidget);
    expect(find.text('Category'), findsOneWidget);
    expect(find.text('Any category'), findsOneWidget);
    expect(find.text('Difficulty'), findsOneWidget);
    expect(find.text('Easy'), findsOneWidget);
    expect(find.text('Medium'), findsOneWidget);
    expect(find.text('Hard'), findsOneWidget);
    expect(find.text('Number of questions'), findsOneWidget);
    expect(find.byType(Slider), findsOneWidget);
    expect(find.text('Pass and play'), findsOneWidget);
    expect(find.text('Start game'), findsOneWidget);
    expect(find.text('Player 1 name'), findsNothing);
  });

  testWidgets('phone uses one column and wide uses two', (tester) async {
    _setSize(tester, _phone);
    await _pumpSetup(tester, viewModel: _buildViewModel());

    final phoneX = tester.getTopLeft(find.text('Pass and play')).dx;
    expect(phoneX, lessThan(100));

    _setSize(tester, _landscape);
    await tester.pumpAndSettle();

    final wideX = tester.getTopLeft(find.text('Pass and play')).dx;
    expect(wideX, greaterThan(400));
  });

  testWidgets('rotation keeps the names and the choices', (tester) async {
    _setSize(tester, _phone);
    final viewModel = _buildViewModel();
    await _pumpSetup(tester, viewModel: viewModel);

    await tester.tap(find.text('Pass and play'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Mona');
    await tester.tap(find.text('Hard'));
    await tester.pumpAndSettle();

    _setSize(tester, _landscape);
    await tester.pumpAndSettle();

    expect(find.text('Mona'), findsOneWidget);
    expect(viewModel.difficulty, 'hard');
    expect(viewModel.passAndPlay, isTrue);

    _setSize(tester, _phone);
    await tester.pumpAndSettle();

    expect(find.text('Mona'), findsOneWidget);
  });

  testWidgets('pass-and-play shows 2 to 4 name fields', (tester) async {
    _setSize(tester, _phone);
    final viewModel = _buildViewModel();
    await _pumpSetup(tester, viewModel: viewModel);

    await tester.tap(find.text('Pass and play'));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsNWidgets(2));

    viewModel.setPlayerCount(4);
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsNWidgets(4));
  });

  testWidgets('start is disabled until the names are filled in', (
    tester,
  ) async {
    _setSize(tester, _phone);
    final viewModel = _buildViewModel();
    await _pumpSetup(tester, viewModel: viewModel);
    await tester.tap(find.text('Pass and play'));
    await tester.pumpAndSettle();

    FilledButton button() => tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('Start game'),
        matching: find.bySubtype<FilledButton>(),
      ),
    );
    expect(button().onPressed, isNull);

    await tester.enterText(find.byType(TextField).at(0), 'Mona');
    await tester.enterText(find.byType(TextField).at(1), 'Sara');
    await tester.pumpAndSettle();

    expect(button().onPressed, isNotNull);
  });

  testWidgets('start opens the question route with the config', (tester) async {
    _setSize(tester, _phone);
    final viewModel = _buildViewModel();
    final router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (context, state) {
            return ChangeNotifierProvider<GameSetupViewModel>(
              create: (_) {
                viewModel.loadCategories();
                return viewModel;
              },
              child: const GameSetupScreen(),
            );
          },
        ),
        GoRoute(
          path: RouteNames.question,
          builder: (context, state) {
            final config = state.extra! as GameConfig;
            return Text('Config ${config.amount} ${config.mode.name}');
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    );
    await tester.pumpAndSettle();
    viewModel.setAmount(15);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start game'));
    await tester.pumpAndSettle();

    expect(find.text('Config 15 solo'), findsOneWidget);
  });

  testWidgets('shows an error with a retry button', (tester) async {
    _setSize(tester, _phone);
    final viewModel = GameSetupViewModel(repository: _AlwaysFailing());

    await _pumpSetup(tester, viewModel: viewModel);

    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Start game'), findsNothing);
  });

  for (final entry in <String, ThemeData>{
    'light': AppTheme.light(),
    'dark': AppTheme.dark(),
  }.entries) {
    for (final size in <Size>[_phone, _landscape]) {
      testWidgets('builds in the ${entry.key} theme at $size', (tester) async {
        _setSize(tester, size);

        await _pumpSetup(
          tester,
          viewModel: _buildViewModel(),
          theme: entry.value,
        );

        expect(find.text('Start game'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
