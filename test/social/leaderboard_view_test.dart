import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/data/repositories/fake_auth_repository.dart';
import 'package:quiz_arena/data/repositories/fake_leaderboard_repository.dart';
import 'package:quiz_arena/domain/models/auth_user.dart';
import 'package:quiz_arena/domain/models/leaderboard_entry.dart';
import 'package:quiz_arena/domain/models/score_submission.dart';
import 'package:quiz_arena/domain/repositories/auth_repository.dart';
import 'package:quiz_arena/domain/repositories/leaderboard_repository.dart';
import 'package:quiz_arena/features/leaderboard_profile/leaderboard_view.dart';
import 'package:quiz_arena/features/leaderboard_profile/leaderboard_view_model.dart';
import 'package:quiz_arena/features/leaderboard_profile/widgets/leaderboard_row.dart';

/// A leaderboard whose streams fail until [fail] is set to false.
class _FlakyLeaderboard implements LeaderboardRepository {
  bool fail = true;
  final List<LeaderboardEntry> rows = const [
    LeaderboardEntry(rank: 1, uid: 'a', nickname: 'Alpha', points: 100),
  ];

  Stream<List<LeaderboardEntry>> _stream() => fail
      ? Stream<List<LeaderboardEntry>>.error(const Network())
      : Stream<List<LeaderboardEntry>>.value(rows);

  @override
  Stream<List<LeaderboardEntry>> watchGlobal({int limit = 50}) => _stream();

  @override
  Stream<List<LeaderboardEntry>> watchWeekly(String weekId, {int limit = 50}) =>
      _stream();

  @override
  Future<void> submitScore(ScoreSubmission score) async {}
}

void main() {
  const phone = Size(390, 844);
  const phoneLandscape = Size(844, 390);
  const tablet = Size(1024, 768);
  final now = DateTime(2026, 12, 8);

  late FakeLeaderboardRepository repository;

  setUp(() => repository = FakeLeaderboardRepository.withSampleData());
  tearDown(() => repository.dispose());

  void setSize(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<LeaderboardViewModel> pumpBoard(
    WidgetTester tester, {
    Size size = phone,
    ThemeMode themeMode = ThemeMode.light,
    String? currentUid = 'sample-4',
    LeaderboardRepository? repo,
  }) async {
    setSize(tester, size);
    final vm = LeaderboardViewModel(
      repository: repo ?? repository,
      currentUid: currentUid,
      now: now,
    );
    addTearDown(vm.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: themeMode,
        home: LeaderboardView(viewModel: vm),
      ),
    );
    await tester.pumpAndSettle();
    return vm;
  }

  Finder rowOf(String tab, String uid) =>
      find.byKey(ValueKey<String>('leaderboard-$tab-$uid'));

  group('view model', () {
    test('loads both boards and finds the current player', () async {
      final vm = LeaderboardViewModel(
        repository: repository,
        currentUid: 'sample-4',
        now: now,
      );
      addTearDown(vm.dispose);
      expect(vm.stateOf(LeaderboardTab.global).loading, isTrue);
      expect(vm.weekId, '2026-W50');

      await pumpEventQueue();

      final global = vm.stateOf(LeaderboardTab.global).entries;
      final weekly = vm.stateOf(LeaderboardTab.weekly).entries;
      expect(global.first.nickname, 'NileNinja');
      expect(weekly.first.nickname, 'QuizPharaoh');
      expect(vm.currentPlayerEntry(LeaderboardTab.global)?.rank, 3);
      expect(vm.currentPlayerEntry(LeaderboardTab.weekly)?.rank, 2);
    });

    test('guests have no highlighted row', () async {
      final vm = LeaderboardViewModel(repository: repository, now: now);
      addTearDown(vm.dispose);
      await pumpEventQueue();

      final entries = vm.stateOf(LeaderboardTab.global).entries;
      expect(entries.where(vm.isCurrentPlayer), isEmpty);
    });

    test('a failed stream shows a message and retry reloads it', () async {
      final flaky = _FlakyLeaderboard();
      final vm = LeaderboardViewModel(repository: flaky, now: now);
      addTearDown(vm.dispose);
      await pumpEventQueue();

      expect(
        vm.stateOf(LeaderboardTab.global).errorMessage,
        const Network().message,
      );

      flaky.fail = false;
      vm.retry(LeaderboardTab.global);
      await pumpEventQueue();

      expect(vm.stateOf(LeaderboardTab.global).entries, flaky.rows);
      expect(vm.stateOf(LeaderboardTab.weekly).errorMessage, isNotNull);
    });
  });

  testWidgets('phone shows the global tab first with fake data', (
    tester,
  ) async {
    await pumpBoard(tester);

    expect(find.byKey(const Key('leaderboard-phone')), findsOneWidget);
    expect(find.text('All time'), findsOneWidget);
    expect(find.text('This week · W50'), findsOneWidget);
    expect(rowOf('global', 'sample-1'), findsOneWidget);
    expect(find.text('NileNinja'), findsOneWidget);
    expect(find.text('18,450'), findsOneWidget);
  });

  testWidgets('weekly tab shows the weekly fake data', (tester) async {
    await pumpBoard(tester);

    await tester.tap(find.byKey(const Key('leaderboard-tab-weekly')));
    await tester.pumpAndSettle();

    expect(rowOf('weekly', 'sample-2'), findsOneWidget);
    expect(find.text('1,480'), findsOneWidget);
    // Yara42 has no weekly score, so only the global board lists her.
    expect(rowOf('weekly', 'sample-8'), findsNothing);
  });

  testWidgets('the current player row is highlighted and labelled You', (
    tester,
  ) async {
    await pumpBoard(tester);

    final you = rowOf('global', 'sample-4');
    expect(tester.widget<LeaderboardRow>(you).isCurrentPlayer, isTrue);
    expect(
      find.descendant(of: you, matching: find.text('You')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<LeaderboardRow>(rowOf('global', 'sample-1'))
          .isCurrentPlayer,
      isFalse,
    );
    expect(find.bySemanticsLabel(RegExp(r'Mariam_Q, you')), findsOneWidget);
  });

  testWidgets('tied players share a rank', (tester) async {
    await pumpBoard(tester);

    final tarek = tester.widget<LeaderboardRow>(rowOf('global', 'sample-3'));
    final mariam = tester.widget<LeaderboardRow>(rowOf('global', 'sample-4'));
    expect(tarek.entry.rank, 3);
    expect(mariam.entry.rank, 3);
  });

  testWidgets('a player missing from the weekly board gets a note', (
    tester,
  ) async {
    await pumpBoard(tester, currentUid: 'sample-8');

    expect(
      find.byKey(const Key('leaderboard-not-ranked-global')),
      findsNothing,
    );
    await tester.tap(find.byKey(const Key('leaderboard-tab-weekly')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('leaderboard-not-ranked-weekly')),
      findsOneWidget,
    );
  });

  testWidgets('errors show a retry button that reloads the board', (
    tester,
  ) async {
    final flaky = _FlakyLeaderboard();
    await pumpBoard(tester, repo: flaky);

    expect(find.text(const Network().message), findsOneWidget);
    flaky.fail = false;
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('leaderboard-error-global')),
        matching: find.text('Retry'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Alpha'), findsOneWidget);
  });

  testWidgets('wide layout shows both boards side by side', (tester) async {
    await pumpBoard(tester, size: tablet);

    expect(find.byKey(const Key('leaderboard-wide')), findsOneWidget);
    expect(find.byType(TabBar), findsNothing);
    expect(rowOf('global', 'sample-1'), findsOneWidget);
    expect(rowOf('weekly', 'sample-2'), findsOneWidget);
    expect(find.text('You'), findsNWidgets(2));
  });

  testWidgets('builds its own view model from the providers', (tester) async {
    setSize(tester, phone);
    final auth = FakeAuthRepository(
      signedInAs: const AuthUser(uid: 'sample-2', isGuest: false),
    );
    addTearDown(auth.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AuthRepository>.value(value: auth),
          Provider<LeaderboardRepository>.value(value: repository),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const LeaderboardView(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<LeaderboardRow>(rowOf('global', 'sample-2'))
          .isCurrentPlayer,
      isTrue,
    );
  });

  for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
    for (final size in <Size>[phone, phoneLandscape, tablet]) {
      testWidgets('renders in ${mode.name} theme at $size', (tester) async {
        await pumpBoard(tester, size: size, themeMode: mode);

        final wide = size.width >= 600;
        expect(
          find.byKey(Key(wide ? 'leaderboard-wide' : 'leaderboard-phone')),
          findsOneWidget,
        );
        expect(
          Theme.of(tester.element(find.byType(LeaderboardView))).brightness,
          mode == ThemeMode.dark ? Brightness.dark : Brightness.light,
        );
        expect(rowOf('global', 'sample-1'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
