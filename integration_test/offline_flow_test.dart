import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/data/local/app_database.dart';
import 'package:quiz_arena/data/local/daos/question_cache_dao_impl.dart';
import 'package:quiz_arena/data/remote/firebase/firestore_paths.dart';
import 'package:quiz_arena/data/remote/trivia/trivia_api.dart';
import 'package:quiz_arena/data/repositories/challenge_repository_impl.dart';
import 'package:quiz_arena/data/repositories/fake_pack_repository.dart';
import 'package:quiz_arena/data/repositories/leaderboard_repository_impl.dart';
import 'package:quiz_arena/data/repositories/match_repository_impl.dart';
import 'package:quiz_arena/data/repositories/profile_repository_impl.dart';
import 'package:quiz_arena/data/repositories/trivia_repository_impl.dart';
import 'package:quiz_arena/data/sync/pending_score_queue_impl.dart';
import 'package:quiz_arena/data/sync/pending_uploader.dart';
import 'package:quiz_arena/data/sync/sync_service.dart';
import 'package:quiz_arena/domain/models/game_config.dart';
import 'package:quiz_arena/domain/models/game_mode.dart';
import 'package:quiz_arena/domain/models/pending_score.dart';
import 'package:quiz_arena/features/question/game_view_model.dart';
import 'package:quiz_arena/features/question/question_screen.dart';
import 'package:sqflite_sqlcipher/sqflite.dart' as cipher;

/// C-15 (#48): offline games upload exactly once when the connection
/// returns.
///
/// Flow: the trivia API is reachable and fills the question cache, then the
/// device goes offline. A solo game is played on the real Question screen
/// from the cache, saved to the encrypted SQLite database and queued as a
/// pending score. Back online, [SyncService] flushes the queue to D's
/// leaderboard repository. The score must reach the server once, and stay
/// once after more reconnects and manual syncs.
///
/// Nothing leaves the device: the trivia API is a fake Dio adapter that can
/// be switched off, Firestore is `fake_cloud_firestore`, and the database
/// is a separate file that is deleted afterwards. No Firebase emulator is
/// needed, so the test can run in the auto-test script as it is:
///
/// ```
/// flutter test integration_test/offline_flow_test.dart -d emulator-5554
/// ```

const String _uid = 'offline-flow-uid';
const String _nickname = 'Moaz';
const int _categoryId = 9;
const String _difficulty = 'easy';

const GameConfig _config = GameConfig(
  mode: GameMode.solo,
  amount: 3,
  playerNames: <String>[_nickname],
  categoryId: _categoryId,
  difficulty: _difficulty,
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late String dbPath;
  late AppDatabase appDatabase;
  late FakeFirebaseFirestore firestore;
  late _TriviaServer server;
  late TriviaRepositoryImpl trivia;
  late StreamController<bool> network;
  late PendingScoreQueueImpl queue;
  late SyncService sync;
  late MatchRepositoryImpl matches;
  late List<String> uploads;

  setUp(() async {
    final stamp = DateTime.now().microsecondsSinceEpoch;
    dbPath = p.join(
      await cipher.getDatabasesPath(),
      'offline_flow_test_$stamp.db',
    );
    appDatabase = AppDatabase(path: dbPath, password: 'offline-flow-$stamp');

    firestore = FakeFirebaseFirestore();
    await firestore.doc(FirestorePaths.profile(_uid)).set(<String, Object?>{
      'uid': _uid,
      'nickname': _nickname,
      'totalPoints': 0,
      'gamesPlayed': 0,
      'totalCorrect': 0,
      'totalAnswered': 0,
      'dailyStreak': 0,
      'bestDailyStreak': 0,
    });

    server = _TriviaServer();
    final dio = Dio(BaseOptions(baseUrl: 'https://opentdb.com/api.php'))
      ..httpClientAdapter = server;
    trivia = TriviaRepositoryImpl(
      api: TriviaApi(dio),
      cache: QuestionCacheDaoImpl(appDatabase),
    );

    // The real uploader, wrapped only to record every call.
    final remote = RemotePendingUploader(
      leaderboards: LeaderboardRepositoryImpl(firestore),
      challenges: ChallengeRepositoryImpl(firestore),
    );
    uploads = <String>[];
    queue = PendingScoreQueueImpl(
      appDatabase,
      uploader: (item) {
        uploads.add(item.scoreId);
        return remote(item);
      },
    );

    // Wired as in data_providers.dart (_dataReal).
    network = StreamController<bool>.broadcast();
    sync = SyncService(queue: queue, connectivity: network.stream)..start();
    matches = MatchRepositoryImpl(
      appDatabase,
      onPendingScoreSaved: (_) {
        unawaited(queue.refreshCount());
        unawaited(sync.onMatchSaved());
      },
    );
  });

  tearDown(() async {
    await sync.dispose();
    await network.close();
    await queue.dispose();
    await appDatabase.close();
    for (final suffix in <String>['', '-journal', '-wal', '-shm']) {
      final file = File('$dbPath$suffix');
      if (file.existsSync()) file.deleteSync();
    }
  });

  testWidgets('an offline game is uploaded exactly once after reconnecting', (
    tester,
  ) async {
    // 1. Online: the app starts and fills the cache from the API.
    network.add(true);
    final warmed = await trivia.getQuestions(
      amount: _fixture.length,
      categoryId: _categoryId,
      difficulty: _difficulty,
    );
    expect(warmed, hasLength(_fixture.length));
    await _settleSync(sync);

    // 2. The connection drops.
    server.online = false;
    network.add(false);
    await Future<void>.delayed(Duration.zero);

    // 3. A solo game on the real Question screen, played from the cache.
    final viewModel = GameViewModel(
      trivia: trivia,
      matches: matches,
      packs: FakePackRepository(),
      profiles: ProfileRepositoryImpl(firestore),
      config: _config,
      ownerId: _uid,
      canCompete: true,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: ChangeNotifierProvider<GameViewModel>(
          create: (_) => viewModel..load(),
          child: const QuestionScreen(),
        ),
      ),
    );

    await _waitFor(tester, find.text('Question 1 of ${_config.amount}'));
    expect(
      server.refused,
      greaterThan(0),
      reason: 'The game must have tried the API and fallen back to the cache.',
    );

    final cachedTexts = _fixture.map((q) => q.text).toSet();
    for (var number = 1; number <= _config.amount; number++) {
      await _waitFor(
        tester,
        find.text('Question $number of ${_config.amount}'),
      );
      final question = viewModel.current;
      expect(cachedTexts, contains(question.text));
      expect(find.text(question.text), findsOneWidget);

      await _tap(tester, find.text(question.options[question.correctIndex]));
      if (number < _config.amount) {
        await _tap(tester, find.text('Next question'));
      }
    }

    // The last button turns into "See results" once the match is saved.
    await _waitFor(tester, find.text('See results'));
    expect(viewModel.saveState, SaveState.saved);
    final matchId = viewModel.resultsMatchId!;

    // 4. Offline: the match is in the history, its score waits in the queue
    // and nothing reached the server.
    final history = await matches.getHistory(_uid);
    expect(history.map((m) => m.id), <String>[matchId]);
    final match = history.single;
    expect(match.correctCount, _config.amount);
    expect(match.points, greaterThan(0));

    await _settleSync(sync);
    final waiting = await queue.pending();
    expect(waiting, hasLength(1));
    final pending = waiting.single;
    expect(pending.matchId, matchId);
    expect(pending.uid, _uid);
    expect(pending.points, match.points);
    expect(pending.status, PendingScoreStatus.pending);
    expect(await queue.watchPendingCount().first, 1);

    // A manual sync while offline does nothing.
    expect(await sync.syncNow(), 0);
    expect(uploads, isEmpty);
    expect(await _scoreDocs(firestore), isEmpty);

    // 5. Back online: the reconnect alone flushes the queue.
    server.online = true;
    network.add(true);
    await _waitUntil(() async => (await queue.pending()).isEmpty);
    await _settleSync(sync);

    // 6. Uploaded once.
    expect(uploads, <String>[pending.scoreId]);
    await _expectUploadedOnce(firestore, pending, match.points);
    expect(await queue.watchPendingCount().first, 0);

    // 7. More reconnects and syncs do not upload it again.
    for (var i = 0; i < 3; i++) {
      network
        ..add(false)
        ..add(true);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    await sync.syncNow();
    await sync.onMatchSaved();
    await queue.flush();
    await _settleSync(sync);

    expect(uploads, <String>[pending.scoreId]);
    await _expectUploadedOnce(firestore, pending, match.points);
    expect(await queue.pending(), isEmpty);
  });
}

// ----- Checks -----

Future<List<Map<String, Object?>>> _scoreDocs(
  FakeFirebaseFirestore firestore,
) async {
  final snap = await firestore.collection(FirestorePaths.scores).get();
  return snap.docs.map((doc) => doc.data()).toList();
}

Future<void> _expectUploadedOnce(
  FakeFirebaseFirestore firestore,
  PendingScore pending,
  int points,
) async {
  final scores = await _scoreDocs(firestore);
  expect(scores, hasLength(1));
  expect(scores.single['scoreId'], pending.scoreId);
  expect(scores.single['matchId'], pending.matchId);
  expect(scores.single['points'], points);

  final profile = (await firestore.doc(FirestorePaths.profile(_uid)).get())
      .data()!;
  expect(profile['gamesPlayed'], 1);
  expect(profile['totalPoints'], points);
}

// ----- Waiting -----

/// Lets a flush that a trigger started finish.
Future<void> _settleSync(SyncService sync) async {
  await Future<void>.delayed(const Duration(milliseconds: 50));
  await _waitUntil(() async => !sync.isSyncing);
}

Future<void> _waitUntil(Future<bool> Function() done) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (!await done()) {
    if (DateTime.now().isAfter(deadline)) fail('Timed out waiting.');
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (finder.evaluate().isEmpty) {
    if (DateTime.now().isAfter(deadline)) fail('Not found: $finder');
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _waitFor(tester, finder);
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pump();
}

// ----- The fake trivia API -----

class _FixtureQuestion {
  const _FixtureQuestion(this.text, this.correct, this.incorrect);

  final String text;
  final String correct;
  final List<String> incorrect;

  Map<String, Object?> toApiJson() => <String, Object?>{
    'type': 'multiple',
    'difficulty': _difficulty,
    'category': Uri.encodeComponent('General Knowledge'),
    'question': Uri.encodeComponent(text),
    'correct_answer': Uri.encodeComponent(correct),
    'incorrect_answers': incorrect.map(Uri.encodeComponent).toList(),
  };
}

const List<_FixtureQuestion> _fixture = <_FixtureQuestion>[
  _FixtureQuestion('Which planet is known as the Red Planet?', 'Mars', <String>[
    'Venus',
    'Jupiter',
    'Mercury',
  ]),
  _FixtureQuestion('What is the capital of Egypt?', 'Cairo', <String>[
    'Alexandria',
    'Luxor',
    'Aswan',
  ]),
  _FixtureQuestion('How many days are in a leap year?', '366', <String>[
    '365',
    '364',
    '360',
  ]),
  _FixtureQuestion('Which gas do plants take in?', 'Carbon dioxide', <String>[
    'Oxygen',
    'Nitrogen',
    'Helium',
  ]),
  _FixtureQuestion('What is the largest ocean on Earth?', 'Pacific', <String>[
    'Atlantic',
    'Indian',
    'Arctic',
  ]),
  _FixtureQuestion('How many sides does a hexagon have?', 'Six', <String>[
    'Five',
    'Seven',
    'Eight',
  ]),
];

/// Answers like opentdb.com while [online]; throws a connection error, as
/// Dio does with no network, while offline.
class _TriviaServer implements HttpClientAdapter {
  bool online = true;

  /// Requests refused while offline.
  int refused = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (!online) {
      refused++;
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'The device is offline.',
      );
    }
    final uri = options.uri;
    final Object body;
    if (uri.path.endsWith('/api_category.php')) {
      body = <String, Object?>{
        'trivia_categories': <Object?>[
          <String, Object?>{'id': _categoryId, 'name': 'General Knowledge'},
        ],
      };
    } else if (uri.path.endsWith('/api.php')) {
      final amount = int.parse(uri.queryParameters['amount'] ?? '10');
      body = <String, Object?>{
        'response_code': 0,
        'results': _fixture.take(amount).map((q) => q.toApiJson()).toList(),
      };
    } else {
      return ResponseBody.fromString('{}', 404);
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
