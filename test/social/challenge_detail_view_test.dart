import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/data/repositories/fake_auth_repository.dart';
import 'package:quiz_arena/data/repositories/fake_challenge_repository.dart';
import 'package:quiz_arena/data/repositories/fake_match_repository.dart';
import 'package:quiz_arena/data/repositories/fake_profile_repository.dart';
import 'package:quiz_arena/domain/models/challenge.dart';
import 'package:quiz_arena/domain/models/game_result.dart';
import 'package:quiz_arena/domain/models/question_copy.dart';
import 'package:quiz_arena/domain/repositories/auth_repository.dart';
import 'package:quiz_arena/domain/repositories/challenge_repository.dart';
import 'package:quiz_arena/domain/repositories/match_repository.dart';
import 'package:quiz_arena/domain/repositories/profile_repository.dart';
import 'package:quiz_arena/features/challenges/challenge_detail_view.dart';
import 'package:quiz_arena/features/challenges/challenge_detail_view_model.dart';
import 'package:quiz_arena/features/challenges/widgets/send_challenge_sheet.dart';

GameResult _result(String uid, {int points = 100, int correct = 5}) =>
    GameResult(
      uid: uid,
      nickname: uid,
      points: points,
      correct: correct,
      total: 5,
      timeTakenMs: 31000,
      completedAt: DateTime(2026, 12, 14),
    );

Challenge _challenge({GameResult? toResult}) => Challenge(
  challengeId: 'c1',
  fromUid: 'host',
  fromNickname: 'Host',
  toUid: 'friend',
  toNickname: 'Friend',
  questions: List<QuestionCopy>.generate(
    5,
    (i) => QuestionCopy(
      id: 'q$i',
      text: 'Question $i',
      options: const <String>['A', 'B', 'C', 'D'],
      correctIndex: 0,
    ),
  ),
  categoryName: 'Geography',
  difficulty: 'easy',
  fromResult: _result('host', points: 90),
  toResult: toResult,
  status: toResult == null
      ? ChallengeStatus.pending
      : ChallengeStatus.completed,
  createdAt: DateTime(2026, 12, 14, 10),
);

void main() {
  late FakeChallengeRepository challenges;

  setUp(() => challenges = FakeChallengeRepository());
  tearDown(() => challenges.dispose());

  Future<ChallengeDetailViewModel> pump(
    WidgetTester tester, {
    required String viewer,
    ValueChanged<Challenge>? onPlay,
    Size size = const Size(390, 844),
    ThemeData? theme,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final vm = ChallengeDetailViewModel(
      challengeId: 'c1',
      viewerUid: viewer,
      challenges: challenges,
    );
    addTearDown(vm.dispose);
    await vm.load();
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? AppTheme.light(),
        home: ChallengeDetailView(viewModel: vm, onPlay: onPlay),
      ),
    );
    await tester.pumpAndSettle();
    return vm;
  }

  testWidgets('the friend sees the challenge waiting and can play it', (
    tester,
  ) async {
    await challenges.createChallenge(_challenge());
    Challenge? played;

    await pump(tester, viewer: 'friend', onPlay: (c) => played = c);

    expect(find.text('Your turn'), findsOneWidget);
    expect(find.text('Not played yet'), findsOneWidget);
    expect(find.text('90'), findsOneWidget);
    await tester.tap(find.byKey(const Key('challenge-play')));
    expect(played?.challengeId, 'c1');
  });

  testWidgets('the challenger waits and cannot play their own challenge', (
    tester,
  ) async {
    await challenges.createChallenge(_challenge());

    await pump(tester, viewer: 'host', onPlay: (_) {});

    expect(find.text('Waiting for Friend'), findsOneWidget);
    expect(find.byKey(const Key('challenge-play')), findsNothing);
  });

  testWidgets('a finished challenge shows both results and the winner', (
    tester,
  ) async {
    await challenges.createChallenge(
      _challenge(toResult: _result('friend', points: 120, correct: 4)),
    );

    await pump(tester, viewer: 'friend', onPlay: (_) {});

    expect(find.text('You won!'), findsOneWidget);
    expect(find.text('You scored more points.'), findsOneWidget);
    expect(find.text('120'), findsOneWidget);
    expect(find.text('90'), findsOneWidget);
    expect(find.text('4 of 5 correct'), findsOneWidget);
    expect(find.text('5 of 5 correct'), findsOneWidget);
    expect(find.text('31.0 s'), findsNWidgets(2));
    expect(find.byKey(const Key('challenge-play')), findsNothing);
  });

  testWidgets('the challenger sees the loss decided by correct answers', (
    tester,
  ) async {
    await challenges.createChallenge(
      _challenge(toResult: _result('friend', points: 90, correct: 6)),
    );

    await pump(tester, viewer: 'host', theme: AppTheme.dark());

    expect(find.text('Friend won'), findsOneWidget);
    expect(
      find.text('Same points, decided by more correct answers.'),
      findsOneWidget,
    );
  });

  testWidgets('equal results are a draw', (tester) async {
    await challenges.createChallenge(
      _challenge(toResult: _result('friend', points: 90)),
    );

    await pump(tester, viewer: 'host', size: const Size(1024, 768));

    expect(find.text("It's a draw"), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('another player cannot open the challenge', (tester) async {
    await challenges.createChallenge(_challenge());

    await pump(tester, viewer: 'stranger');

    expect(
      find.text('This challenge belongs to other players.'),
      findsOneWidget,
    );
  });

  testWidgets('a missing challenge shows an empty state', (tester) async {
    await pump(tester, viewer: 'host');

    expect(find.text('This challenge no longer exists.'), findsOneWidget);
  });

  testWidgets('the send sheet sends to a friend and closes', (tester) async {
    final auth = FakeAuthRepository.withSampleAccount();
    final profiles = FakeProfileRepository.withSampleData();
    addTearDown(auth.dispose);
    addTearDown(profiles.dispose);
    await auth.signInWithEmail(
      email: FakeAuthRepository.sampleEmail,
      password: FakeAuthRepository.samplePassword,
    );
    Challenge? sent;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AuthRepository>.value(value: auth),
          Provider<ProfileRepository>.value(value: profiles),
          Provider<ChallengeRepository>.value(value: challenges),
          Provider<MatchRepository>.value(value: FakeMatchRepository()),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => sent = await showSendChallengeSheet(
                context,
                matchId: 'fake-match-1',
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('send-challenge-nickname')),
      'Nobody',
    );
    await tester.tap(find.byKey(const Key('send-challenge-button')));
    await tester.pumpAndSettle();
    expect(find.text('No player is called "Nobody".'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('send-challenge-nickname')),
      'NileNinja',
    );
    await tester.tap(find.byKey(const Key('send-challenge-button')));
    await tester.pumpAndSettle();

    expect(sent?.toNickname, 'NileNinja');
    expect(find.text('Challenge a friend'), findsNothing);
  });
}
