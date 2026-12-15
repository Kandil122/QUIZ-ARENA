import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/data/repositories/fake_challenge_repository.dart';
import 'package:quiz_arena/domain/models/challenge.dart';
import 'package:quiz_arena/domain/models/game_result.dart';
import 'package:quiz_arena/domain/models/question_copy.dart';
import 'package:quiz_arena/services/notifications/challenge_notifier.dart';
import 'package:quiz_arena/services/notifications/fake_notification_gateway.dart';
import 'package:quiz_arena/services/notifications/notification_gateway.dart';
import 'package:quiz_arena/services/notifications/notification_payload.dart';
import 'package:quiz_arena/services/notifications/notification_service.dart';
import 'package:quiz_arena/services/notifications/seen_challenges_store.dart';

GameResult _result(String uid, int points) => GameResult(
  uid: uid,
  nickname: uid,
  points: points,
  correct: 3,
  total: 5,
  timeTakenMs: 20000,
  completedAt: DateTime(2026, 12, 15),
);

Challenge _challenge(String id, {required String from, required String to}) =>
    Challenge(
      challengeId: id,
      fromUid: from,
      fromNickname: '${from}Nick',
      toUid: to,
      toNickname: '${to}Nick',
      questions: const <QuestionCopy>[],
      categoryName: 'History',
      fromResult: _result(from, 90),
      createdAt: DateTime(2026, 12, 15, 10, id.length),
    );

void main() {
  late FakeChallengeRepository challenges;
  late FakeNotificationGateway gateway;
  late NotificationService service;
  late InMemorySeenChallengesStore store;

  setUp(() async {
    challenges = FakeChallengeRepository();
    gateway = FakeNotificationGateway();
    service = NotificationService(gateway);
    store = InMemorySeenChallengesStore();
    await service.initialize();
  });

  tearDown(() async {
    await challenges.dispose();
    service.dispose();
  });

  ChallengeNotifier notifier() {
    final created = ChallengeNotifier(
      challenges: challenges,
      notifications: service,
      store: store,
    );
    addTearDown(created.stop);
    return created;
  }

  /// Lets the stream listeners and the store run.
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('a new challenge for the player is announced once', () async {
    await notifier().start('me');
    await settle();

    await challenges.createChallenge(_challenge('c1', from: 'sara', to: 'me'));
    await settle();
    await challenges.createChallenge(_challenge('c22', from: 'omar', to: 'me'));
    await settle();

    expect(gateway.shown.map((n) => n.payload), <String>[
      'challenge_received:c1',
      'challenge_received:c22',
    ]);
    final first = gateway.shown.first;
    expect(first.title, 'saraNick challenged you');
    expect(first.body, 'Beat 90 points in History. Tap to play.');
    expect(first.channel, NotificationChannel.challenges);
    expect(
      first.id,
      NotificationIds.forChallenge(NotificationType.challengeReceived, 'c1'),
    );
  });

  test('the result of a sent challenge is announced when it is done', () async {
    await challenges.createChallenge(_challenge('c1', from: 'me', to: 'sara'));
    await notifier().start('me');
    await settle();
    expect(gateway.shown, isEmpty);

    await challenges.submitAttempt(
      challengeId: 'c1',
      attemptId: 'a1',
      result: _result('sara', 120),
    );
    await settle();

    expect(gateway.shown, hasLength(1));
    expect(gateway.shown.single.payload, 'result_ready:c1');
    expect(gateway.shown.single.title, 'saraNick played your challenge');
    expect(gateway.shown.single.body, 'You lost 90 to 120.');
  });

  test('what is already there on the first run is not announced', () async {
    await challenges.createChallenge(_challenge('old', from: 'sara', to: 'me'));
    await challenges.createChallenge(
      _challenge('mine', from: 'me', to: 'sara'),
    );
    await challenges.submitAttempt(
      challengeId: 'mine',
      attemptId: 'a1',
      result: _result('sara', 10),
    );

    await notifier().start('me');
    await settle();

    expect(gateway.shown, isEmpty);
  });

  test('a challenge that came while the app was closed is announced on the '
      'next start', () async {
    final first = notifier();
    await first.start('me');
    await settle();
    await first.stop();

    await challenges.createChallenge(
      _challenge('away', from: 'sara', to: 'me'),
    );
    await notifier().start('me');
    await settle();

    expect(gateway.shown.map((n) => n.payload), <String>[
      'challenge_received:away',
    ]);
  });

  test(
    "another player's challenges and a stopped notifier stay quiet",
    () async {
      final watcher = notifier();
      await watcher.start('me');
      await settle();

      await challenges.createChallenge(
        _challenge('c1', from: 'sara', to: 'omar'),
      );
      await settle();
      await watcher.stop();
      await challenges.createChallenge(
        _challenge('c2', from: 'sara', to: 'me'),
      );
      await settle();

      expect(gateway.shown, isEmpty);
    },
  );

  test('a denied permission posts nothing', () async {
    final quiet = NotificationService(
      FakeNotificationGateway(permissionGranted: false, grantsWhenAsked: false),
    );
    addTearDown(quiet.dispose);
    await quiet.requestPermission();
    final watcher = ChallengeNotifier(
      challenges: challenges,
      notifications: quiet,
      store: store,
    );
    addTearDown(watcher.stop);
    await watcher.start('me');
    await settle();

    await challenges.createChallenge(_challenge('c1', from: 'sara', to: 'me'));
    await settle();

    expect(gateway.shown, isEmpty);
  });

  test('result text covers a win, a loss and a draw', () {
    final base = _challenge('c', from: 'me', to: 'sara');
    expect(
      ChallengeNotifier.resultBody(
        base.complete(_result('sara', 50), DateTime(2026)),
        'me',
      ),
      'You won 90 to 50.',
    );
    expect(
      ChallengeNotifier.resultBody(
        base.complete(_result('sara', 90), DateTime(2026)),
        'me',
      ),
      "It's a draw at 90 points.",
    );
  });
}
