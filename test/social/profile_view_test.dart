import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/data/repositories/fake_auth_repository.dart';
import 'package:quiz_arena/data/repositories/fake_challenge_repository.dart';
import 'package:quiz_arena/data/repositories/fake_local_data.dart';
import 'package:quiz_arena/data/repositories/fake_match_repository.dart';
import 'package:quiz_arena/data/repositories/fake_profile_repository.dart';
import 'package:quiz_arena/data/repositories/fake_question_cache_dao.dart';
import 'package:quiz_arena/domain/models/auth_user.dart';
import 'package:quiz_arena/domain/models/match.dart';
import 'package:quiz_arena/domain/repositories/auth_repository.dart';
import 'package:quiz_arena/domain/repositories/challenge_repository.dart';
import 'package:quiz_arena/domain/repositories/match_repository.dart';
import 'package:quiz_arena/domain/repositories/profile_repository.dart';
import 'package:quiz_arena/domain/repositories/question_cache_dao.dart';
import 'package:quiz_arena/features/leaderboard_profile/profile_view.dart';
import 'package:quiz_arena/features/leaderboard_profile/profile_view_model.dart';
import 'package:quiz_arena/features/leaderboard_profile/widgets/accuracy_chart.dart';

void main() {
  const phone = Size(390, 844);
  const phoneLandscape = Size(844, 390);
  const tablet = Size(1024, 768);

  late FakeProfileRepository profiles;
  late FakeMatchRepository matches;
  late FakeChallengeRepository challenges;
  late FakeQuestionCacheDao categories;

  setUp(() {
    profiles = FakeProfileRepository.withSampleData();
    matches = FakeMatchRepository();
    challenges = FakeChallengeRepository.withSampleData();
    categories = FakeQuestionCacheDao(
      categories: fakeCachedCategories,
      questions: fakeCachedQuestions,
    );
  });

  tearDown(() async {
    await profiles.dispose();
    await challenges.dispose();
  });

  ProfileViewModel buildVm({
    String? uid = fakeLocalPlayerId,
    bool isGuest = false,
  }) => ProfileViewModel(
    uid: uid,
    isGuest: isGuest,
    profiles: profiles,
    matches: matches,
    challenges: challenges,
    categories: categories,
  );

  void setSize(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<ProfileViewModel> pumpProfile(
    WidgetTester tester, {
    Size size = phone,
    ThemeMode themeMode = ThemeMode.light,
    String? uid = fakeLocalPlayerId,
    bool isGuest = false,
    ValueChanged<Match>? onOpenMatch,
    VoidCallback? onSignOut,
  }) async {
    setSize(tester, size);
    final vm = buildVm(uid: uid, isGuest: isGuest);
    addTearDown(vm.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: themeMode,
        home: ProfileView(
          viewModel: vm,
          onOpenMatch: onOpenMatch,
          onSignOut: onSignOut,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return vm;
  }

  Future<void> openTab(WidgetTester tester, ProfileTab tab) async {
    final phoneTab = find.byKey(Key('profile-tab-${tab.name}'));
    await tester.tap(
      phoneTab.evaluate().isNotEmpty
          ? phoneTab
          : find.byKey(Key('profile-nav-${tab.name}')),
    );
    await tester.pumpAndSettle();
  }

  group('view model', () {
    test('loads profile, history and both challenge lists', () async {
      final vm = buildVm();
      addTearDown(vm.dispose);
      await pumpEventQueue();

      expect(vm.hasAccount, isTrue);
      expect(vm.profile.value!.nickname, 'QuizMaster');
      expect(vm.history.value, hasLength(4));
      expect(vm.history.value!.first.id, 'fake-match-4');
      expect(vm.incoming.value, hasLength(2));
      expect(vm.sent.value, hasLength(2));
      expect(vm.categoryName(22), 'Geography');
      expect(vm.categoryName(null), isNull);
    });

    test('guests get local history only', () async {
      final vm = buildVm(isGuest: true);
      addTearDown(vm.dispose);
      await pumpEventQueue();

      expect(vm.hasAccount, isFalse);
      expect(vm.history.value, hasLength(4));
      expect(vm.profile.loading, isTrue);
      expect(vm.incoming.loading, isTrue);
    });

    test('a failed history load shows an error message', () async {
      final vm = ProfileViewModel(
        uid: fakeLocalPlayerId,
        isGuest: true,
        profiles: profiles,
        matches: _FailingMatches(),
        challenges: challenges,
      );
      addTearDown(vm.dispose);
      await pumpEventQueue();

      expect(vm.history.errorMessage, isNotNull);
    });
  });

  testWidgets('header and stats tab show the profile', (tester) async {
    await pumpProfile(tester);

    expect(find.byKey(const Key('profile-phone')), findsOneWidget);
    expect(find.byKey(const Key('profile-name')), findsOneWidget);
    expect(find.text('QuizMaster'), findsOneWidget);
    expect(find.text('8,420 pts'), findsOneWidget);
    expect(find.text('5 days streak'), findsOneWidget);
    expect(find.bySemanticsLabel('Games played: 33'), findsOneWidget);
    expect(find.bySemanticsLabel('Accuracy: 69%'), findsOneWidget);
    expect(find.bySemanticsLabel('Best streak: 8'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('profile-accuracy-chart')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-accuracy-chart')), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
  });

  testWidgets('the accuracy chart matches the local stats query', (
    tester,
  ) async {
    final vm = await pumpProfile(tester);
    final stats = await tester.runAsync(
      () => matches.getAccuracyStats(fakeLocalPlayerId),
    );
    await tester.ensureVisible(find.byKey(const Key('profile-accuracy-chart')));
    await tester.pumpAndSettle();

    expect(stats, isNotEmpty);
    expect(vm.accuracy.value, stats);
    final chart = tester.widget<BarChart>(find.byType(BarChart));
    final bars = chart.data.barGroups.map((g) => g.barRods.single.toY);
    expect(bars, stats!.map((s) => s.accuracy * 100));
    for (final stat in stats) {
      final name = stat.categoryId == null
          ? AccuracyChart.otherLabel
          : vm.categoryName(stat.categoryId)!;
      expect(
        find.bySemanticsLabel(
          '$name: ${AccuracyChart.percent(stat)} percent, '
          '${stat.correct} of ${stat.answered} correct',
        ),
        findsOneWidget,
      );
    }
  });

  testWidgets('no games yet shows a hint instead of an empty chart', (
    tester,
  ) async {
    matches = FakeMatchRepository(seedHistory: false);
    await pumpProfile(tester);
    await tester.ensureVisible(find.byKey(const Key('profile-accuracy-empty')));

    expect(find.byType(BarChart), findsNothing);
    expect(
      find.text('Play a game to see your accuracy per category.'),
      findsOneWidget,
    );
  });

  test('long category names are shortened under the bars', () {
    expect(
      AccuracyChart.shortName('Entertainment: Video Games'),
      'Video Games',
    );
    expect(AccuracyChart.shortName('Geography'), 'Geography');
  });

  testWidgets('history tab lists games with category names', (tester) async {
    Match? opened;
    await pumpProfile(tester, onOpenMatch: (m) => opened = m);
    await openTab(tester, ProfileTab.history);

    expect(find.byKey(const Key('profile-match-fake-match-4')), findsOneWidget);
    expect(find.text('Custom pack'), findsOneWidget);
    expect(find.text('Geography'), findsOneWidget);
    expect(find.textContaining('Pass and play · 2 players'), findsOneWidget);

    await tester.tap(find.byKey(const Key('profile-match-fake-match-2')));
    expect(opened?.id, 'fake-match-2');
  });

  testWidgets('challenges tab shows received and sent challenges', (
    tester,
  ) async {
    await pumpProfile(tester);
    await openTab(tester, ProfileTab.challenges);

    expect(find.text('Received (1)'), findsOneWidget);
    expect(find.text('From NileNinja'), findsOneWidget);
    expect(find.text('Your turn'), findsOneWidget);
    expect(find.text('Beat 64 pts'), findsOneWidget);
    expect(find.text('From Mariam_Q'), findsOneWidget);
    expect(find.text('Won'), findsOneWidget);
    expect(find.text('71 – 58'), findsOneWidget);

    await tester.tap(find.text('Sent'));
    await tester.pumpAndSettle();

    expect(find.text('To TriviaTarek'), findsOneWidget);
    expect(find.text('Waiting'), findsOneWidget);
    expect(find.text('To QuizPharaoh'), findsOneWidget);
    expect(find.text('Lost'), findsOneWidget);
  });

  testWidgets('settings tab shows the placeholder and sign out', (
    tester,
  ) async {
    var signedOut = 0;
    await pumpProfile(tester, onSignOut: () => signedOut++);
    await openTab(tester, ProfileTab.settings);

    expect(
      find.byKey(const Key('profile-settings-placeholder')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('profile-sign-out')));
    expect(signedOut, 1);
  });

  testWidgets('guests see why stats and challenges need an account', (
    tester,
  ) async {
    await pumpProfile(tester, isGuest: true);

    expect(find.text('Guest player'), findsOneWidget);
    expect(find.byKey(const Key('profile-stats-guest')), findsOneWidget);
    await openTab(tester, ProfileTab.history);
    expect(find.byKey(const Key('profile-match-fake-match-1')), findsOneWidget);
    await openTab(tester, ProfileTab.challenges);
    expect(find.byKey(const Key('profile-challenges-guest')), findsOneWidget);
    await openTab(tester, ProfileTab.settings);
    expect(find.byKey(const Key('profile-create-account')), findsOneWidget);
  });

  testWidgets('wide layout switches sections from the side list', (
    tester,
  ) async {
    await pumpProfile(tester, size: tablet);

    expect(find.byKey(const Key('profile-wide')), findsOneWidget);
    expect(find.byType(TabBar), findsNothing);
    expect(find.bySemanticsLabel('Total points: 8,420'), findsOneWidget);

    for (final tab in ProfileTab.values) {
      await openTab(tester, tab);
      final selected = tester.widget<ListTile>(
        find.byKey(Key('profile-nav-${tab.name}')),
      );
      expect(selected.selected, isTrue, reason: tab.name);
    }
    expect(
      find.byKey(const Key('profile-settings-placeholder')),
      findsOneWidget,
    );
  });

  testWidgets('rotation keeps the open tab and challenge box', (tester) async {
    await pumpProfile(tester);
    await openTab(tester, ProfileTab.challenges);
    await tester.tap(find.text('Sent'));
    await tester.pumpAndSettle();

    setSize(tester, phoneLandscape);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-wide')), findsOneWidget);
    expect(
      tester
          .widget<ListTile>(find.byKey(const Key('profile-nav-challenges')))
          .selected,
      isTrue,
    );
    expect(find.text('To TriviaTarek'), findsOneWidget);

    setSize(tester, phone);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-phone')), findsOneWidget);
    expect(find.text('To TriviaTarek'), findsOneWidget);
  });

  testWidgets('builds its own view model from the providers', (tester) async {
    setSize(tester, phone);
    final auth = FakeAuthRepository(
      signedInAs: const AuthUser(uid: fakeLocalPlayerId, isGuest: false),
    );
    addTearDown(auth.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AuthRepository>.value(value: auth),
          Provider<ProfileRepository>.value(value: profiles),
          Provider<MatchRepository>.value(value: matches),
          Provider<ChallengeRepository>.value(value: challenges),
          Provider<QuestionCacheDao>.value(value: categories),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const ProfileView()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('QuizMaster'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
    for (final size in <Size>[phone, phoneLandscape, tablet]) {
      testWidgets('every tab renders in ${mode.name} theme at $size', (
        tester,
      ) async {
        await pumpProfile(tester, size: size, themeMode: mode);

        final wide = size.width >= 600;
        expect(
          find.byKey(Key(wide ? 'profile-wide' : 'profile-phone')),
          findsOneWidget,
        );
        expect(
          Theme.of(tester.element(find.byType(ProfileView))).brightness,
          mode == ThemeMode.dark ? Brightness.dark : Brightness.light,
        );
        for (final tab in ProfileTab.values) {
          await openTab(tester, tab);
          expect(tester.takeException(), isNull, reason: tab.name);
        }
      });
    }
  }
}

class _FailingMatches extends FakeMatchRepository {
  _FailingMatches() : super(seedHistory: false);

  @override
  Future<List<Match>> getHistory(
    String playerId, {
    int limit = 20,
    int offset = 0,
  }) async => throw StateError('disk on fire');
}
