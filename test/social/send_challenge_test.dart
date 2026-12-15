import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/data/repositories/fake_challenge_repository.dart';
import 'package:quiz_arena/data/repositories/fake_local_data.dart';
import 'package:quiz_arena/data/repositories/fake_match_repository.dart';
import 'package:quiz_arena/data/repositories/fake_profile_repository.dart';
import 'package:quiz_arena/data/repositories/fake_question_cache_dao.dart';
import 'package:quiz_arena/domain/models/challenge.dart';
import 'package:quiz_arena/domain/models/game_mode.dart';
import 'package:quiz_arena/features/challenges/challenge_builder.dart';
import 'package:quiz_arena/features/challenges/send_challenge_view_model.dart';

void main() {
  late FakeProfileRepository profiles;
  late FakeChallengeRepository challenges;
  late FakeMatchRepository matches;

  setUp(() {
    profiles = FakeProfileRepository.withSampleData();
    challenges = FakeChallengeRepository();
    matches = FakeMatchRepository();
  });

  tearDown(() async {
    await profiles.dispose();
    await challenges.dispose();
  });

  SendChallengeViewModel buildVm({String matchId = 'fake-match-1'}) {
    final vm = SendChallengeViewModel(
      matchId: matchId,
      uid: fakeLocalPlayerId,
      profiles: profiles,
      challenges: challenges,
      matches: matches,
      categories: FakeQuestionCacheDao(categories: fakeCachedCategories),
      clock: () => DateTime(2026, 12, 15, 18),
      newId: () => 'new-challenge',
    );
    addTearDown(vm.dispose);
    return vm;
  }

  test('sends the exact questions of the game to the friend', () async {
    final vm = buildVm()..nickname.text = ' nileninja ';

    final sent = await vm.send();

    expect(vm.status, SendChallengeStatus.sent);
    expect(sent, isNotNull);
    final stored = (await challenges.getChallenge('new-challenge'))!;
    final detail = (await matches.getMatchDetail('fake-match-1'))!;
    final answers = detail.answersOf(detail.match.playerId);

    expect(stored.fromUid, fakeLocalPlayerId);
    expect(stored.fromNickname, 'QuizMaster');
    expect(stored.toUid, 'sample-1');
    expect(stored.toNickname, 'NileNinja');
    expect(stored.status, ChallengeStatus.pending);
    expect(stored.questions, hasLength(answers.length));
    for (var i = 0; i < answers.length; i++) {
      expect(stored.questions[i].text, answers[i].questionText);
      expect(stored.questions[i].options, answers[i].options);
      expect(stored.questions[i].correctIndex, answers[i].correctIndex);
    }
    expect(stored.categoryName, isNotNull);
    expect(stored.fromResult.points, detail.match.points);
    expect(stored.fromResult.correct, answers.where((a) => a.isCorrect).length);
    expect(
      stored.fromResult.timeTakenMs,
      answers.fold<int>(0, (sum, a) => sum + a.timeTakenMs),
    );
  });

  test('an unknown nickname says so and sends nothing', () async {
    final vm = buildVm()..nickname.text = 'NobodyHere';

    expect(await vm.send(), isNull);

    expect(vm.status, SendChallengeStatus.error);
    expect(vm.errorMessage, 'No player is called "NobodyHere".');
    expect(await challenges.watchSent(fakeLocalPlayerId).first, isEmpty);
  });

  test('a player cannot challenge themselves', () async {
    final vm = buildVm()..nickname.text = 'quizmaster';

    expect(await vm.send(), isNull);

    expect(vm.errorMessage, "You can't challenge yourself.");
  });

  test('an invalid nickname is caught before any lookup', () async {
    final vm = buildVm()..nickname.text = 'a';

    expect(await vm.send(), isNull);

    expect(vm.errorMessage, 'Use 3 to 15 characters.');
  });

  test('a pass-and-play game is not sent', () async {
    final vm = buildVm(matchId: 'fake-match-3')..nickname.text = 'NileNinja';

    expect(await vm.send(), isNull);

    expect(vm.errorMessage, 'This game cannot be sent as a challenge.');
  });

  test('a custom pack game hides its category and difficulty', () async {
    final detail = (await matches.getMatchDetail('fake-match-4'))!;

    final challenge = ChallengeBuilder.fromMatch(
      detail: detail,
      challengeId: 'c',
      fromNickname: 'QuizMaster',
      toUid: 'sample-1',
      toNickname: 'NileNinja',
      now: DateTime(2026, 12, 15),
      categoryName: 'Ignored',
    );

    expect(challenge.categoryName, 'Custom pack');
    expect(challenge.questions.every((q) => q.categoryId == null), isTrue);
    expect(challenge.questions.every((q) => q.difficulty == null), isTrue);
  });

  test('only games one player finished alone can be challenged', () {
    final byId = {
      for (final saved in buildFakeHistory()) saved.match.id: saved,
    };

    expect(byId['fake-match-1']!.match.mode, GameMode.solo);
    expect(ChallengeBuilder.canChallenge(byId['fake-match-1']!.match), isTrue);
    expect(byId['fake-match-4']!.match.mode, GameMode.pack);
    expect(ChallengeBuilder.canChallenge(byId['fake-match-4']!.match), isTrue);
    expect(byId['fake-match-3']!.match.mode, GameMode.passAndPlay);
    expect(ChallengeBuilder.canChallenge(byId['fake-match-3']!.match), isFalse);
  });
}
