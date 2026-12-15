import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/local/app_database.dart';
import 'package:quiz_arena/data/local/daos/daily_challenge_dao.dart';
import 'package:quiz_arena/data/remote/firebase/firestore_paths.dart';
import 'package:quiz_arena/data/remote/firebase/question_copy_codec.dart';
import 'package:quiz_arena/data/repositories/daily_challenge_repository_impl.dart';
import 'package:quiz_arena/data/repositories/match_repository_impl.dart';
import 'package:quiz_arena/domain/models/category.dart';
import 'package:quiz_arena/domain/models/daily_challenge.dart';
import 'package:quiz_arena/domain/models/game_mode.dart';
import 'package:quiz_arena/domain/models/match.dart';
import 'package:quiz_arena/domain/models/player.dart';
import 'package:quiz_arena/domain/models/question.dart';
import 'package:quiz_arena/domain/repositories/trivia_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// C-16 (#123): the daily challenge on Firestore and SQLite.
void main() {
  sqfliteFfiInit();

  final today = DateTime(2026, 12, 15, 10);
  const todayId = '2026-12-15';

  late Directory dir;
  late _SerialFirestore firestore;
  final databases = <AppDatabase>[];

  /// Each phone has its own encrypted file in the app; here its own file.
  AppDatabase phoneDatabase(String name) {
    final database = AppDatabase(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, '$name.db'),
    );
    databases.add(database);
    return database;
  }

  DailyChallengeRepositoryImpl repository({
    required TriviaRepository trivia,
    AppDatabase? database,
    FakeFirebaseFirestore? remote,
    String? uid = 'uid-a',
    DateTime? now,
  }) => DailyChallengeRepositoryImpl(
    firestore: remote ?? firestore,
    trivia: trivia,
    database: database ?? phoneDatabase('phone-$uid'),
    currentUid: () => uid,
    now: () => now ?? today,
  );

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('quiz_arena_daily_');
    firestore = _SerialFirestore();
  });

  tearDown(() async {
    for (final database in databases) {
      await database.close();
    }
    databases.clear();
    await dir.delete(recursive: true);
  });

  group('getToday', () {
    test('the first player of the day creates daily/{date}', () async {
      final trivia = _Trivia(_questions('a'));
      final daily = await repository(trivia: trivia).getToday();

      expect(daily.date, todayId);
      expect(daily.createdBy, 'uid-a');
      expect(daily.questions, hasLength(DailyChallenge.questionCount));
      expect(trivia.requested, <int>[DailyChallenge.questionCount]);

      final doc = await firestore
          .doc(FirestorePaths.dailyChallenge(todayId))
          .get();
      expect(doc.exists, isTrue);
      expect(doc.data()!['date'], todayId);
      expect(doc.data()!['createdBy'], 'uid-a');
      expect(
        QuestionCopyCodec.listFrom(doc.data()!['questions']),
        daily.questions,
      );
      // Category names are copied for labels.
      expect(daily.questions.first.categoryName, 'General Knowledge');
    });

    test('a set that already exists is used as it is', () async {
      await repository(trivia: _Trivia(_questions('a'))).getToday();

      final second = _Trivia(_questions('b'));
      final daily = await repository(trivia: second, uid: 'uid-b').getToday();

      expect(second.requested, isEmpty);
      expect(daily.createdBy, 'uid-a');
      expect(daily.questions.first.id, 'a-0');
    });

    test(
      'creation race: two phones at once store only one set and both play it',
      () async {
        // Both phones read "missing" and fetch their own questions before
        // either one writes, which is the race the transaction must handle.
        final gate = Completer<void>();
        final triviaA = _Trivia(_questions('a'), gate: gate.future);
        final triviaB = _Trivia(_questions('b'), gate: gate.future);
        final phoneA = repository(trivia: triviaA, uid: 'uid-a');
        final phoneB = repository(trivia: triviaB, uid: 'uid-b');

        final a = phoneA.getToday();
        final b = phoneB.getToday();
        // Wait until both phones saw no document and asked for questions.
        while (triviaA.requested.isEmpty || triviaB.requested.isEmpty) {
          await Future<void>.delayed(const Duration(milliseconds: 1));
        }
        gate.complete();
        final results = await Future.wait(<Future<DailyChallenge>>[a, b]);

        expect(results[0], results[1]);
        final docs = await firestore.collection(FirestorePaths.daily).get();
        expect(docs.docs, hasLength(1));
        expect(
          QuestionCopyCodec.listFrom(docs.docs.single.data()['questions']),
          results[0].questions,
        );
      },
    );

    test('the set plays offline after it was loaded once', () async {
      final database = phoneDatabase('phone');
      final loaded = await repository(
        trivia: _Trivia(_questions('a')),
        database: database,
      ).getToday();

      // Offline: an empty Firestore and a trivia source that fails.
      final offline = await repository(
        trivia: _Trivia.failing(const Network()),
        database: database,
        remote: FakeFirebaseFirestore(),
      ).getToday();

      expect(offline, loaded);
    });

    test('offline before it was ever loaded throws Network', () async {
      expect(
        repository(trivia: _Trivia.failing(const Network())).getToday(),
        throwsA(isA<Network>()),
      );
    });

    test('nobody signed in and no set yet throws Auth', () async {
      expect(
        repository(trivia: _Trivia(_questions('a')), uid: null).getToday(),
        throwsA(isA<Auth>()),
      );
    });

    test('too few questions creates nothing', () async {
      await expectLater(
        repository(trivia: _Trivia(_questions('a', count: 3))).getToday(),
        throwsA(isA<NoResults>()),
      );
      final docs = await firestore.collection(FirestorePaths.daily).get();
      expect(docs.docs, isEmpty);
    });

    test('a broken document is reported, not played', () async {
      await firestore.doc(FirestorePaths.dailyChallenge(todayId)).set({
        'date': todayId,
        'questions': <Object>[],
        'createdBy': 'uid-x',
      });
      expect(
        repository(trivia: _Trivia(_questions('a'))).getToday(),
        throwsA(isA<Server>()),
      );
    });

    test('a new day gets a new set', () async {
      final database = phoneDatabase('phone');
      final first = await repository(
        trivia: _Trivia(_questions('a')),
        database: database,
      ).getToday();
      final next = await repository(
        trivia: _Trivia(_questions('b')),
        database: database,
        now: today.add(const Duration(days: 1)),
      ).getToday();

      expect(first.date, todayId);
      expect(next.date, '2026-12-16');
      expect(next.questions.first.id, 'b-0');
    });

    test('only the last week of sets is kept locally', () async {
      final database = phoneDatabase('phone');
      for (var day = 0; day < 10; day++) {
        await repository(
          trivia: _Trivia(_questions('d$day')),
          database: database,
          now: today.add(Duration(days: day)),
        ).getToday();
      }
      final rows = await (await database.database).query(
        DailyChallengeDao.table,
        orderBy: 'date',
      );
      expect(rows, hasLength(DailyChallengeDao.keepDays + 1));
      expect(rows.first['date'], '2026-12-17');
      expect(rows.last['date'], '2026-12-24');
    });
  });

  group('hasPlayedToday', () {
    late AppDatabase database;
    late MatchRepositoryImpl matches;
    late DailyChallengeRepositoryImpl daily;

    Future<void> save(String id, GameMode mode, DateTime startedAt) =>
        matches.saveMatch(
          Match(
            id: id,
            playerId: 'uid-a',
            mode: mode,
            totalQuestions: 10,
            points: 50,
            correctCount: 5,
            startedAt: startedAt,
            finishedAt: startedAt.add(const Duration(minutes: 3)),
          ),
          const [],
          players: <Player>[
            Player(
              id: 'uid-a',
              nickname: 'Moaz',
              isGuest: false,
              createdAt: startedAt,
            ),
          ],
        );

    setUp(() {
      database = phoneDatabase('phone');
      matches = MatchRepositoryImpl(database);
      daily = repository(trivia: _Trivia(_questions('a')), database: database);
    });

    test('is false before any daily game today', () async {
      expect(await daily.hasPlayedToday('uid-a'), isFalse);
    });

    test('is true after a daily game today', () async {
      await save('m-1', GameMode.daily, DateTime(2026, 12, 15, 8));
      expect(await daily.hasPlayedToday('uid-a'), isTrue);
      expect(await daily.hasPlayedToday('uid-b'), isFalse);
    });

    test('other modes and other days do not count', () async {
      await save('m-1', GameMode.solo, DateTime(2026, 12, 15, 8));
      await save('m-2', GameMode.daily, DateTime(2026, 12, 14, 23, 55));
      await save('m-3', GameMode.daily, DateTime(2026, 12, 16, 0, 5));
      expect(await daily.hasPlayedToday('uid-a'), isFalse);
    });
  });

  test('dailyChallengeDateId pads the month and day', () {
    expect(dailyChallengeDateId(DateTime(2027, 1, 5, 23, 59)), '2027-01-05');
  });
}

/// Questions `prefix-0` to `prefix-(count - 1)` in category 9.
List<Question> _questions(String prefix, {int count = 12}) => <Question>[
  for (var i = 0; i < count; i++)
    Question(
      id: '$prefix-$i',
      categoryId: 9,
      difficulty: 'easy',
      text: 'Question $prefix $i?',
      options: const <String>['A', 'B', 'C', 'D'],
      correctIndex: i % 4,
      source: QuestionSource.api,
    ),
];

class _Trivia implements TriviaRepository {
  _Trivia(this._questions, {this.gate}) : _error = null;

  _Trivia.failing(AppException error)
    : _questions = const <Question>[],
      _error = error,
      gate = null;

  final List<Question> _questions;
  final AppException? _error;
  final Future<void>? gate;
  final List<int> requested = <int>[];

  @override
  Future<List<Category>> getCategories({bool forceRefresh = false}) async =>
      const <Category>[Category(id: 9, name: 'General Knowledge')];

  @override
  Future<List<Question>> getQuestions({
    required int amount,
    int? categoryId,
    String? difficulty,
  }) async {
    requested.add(amount);
    final error = _error;
    if (error != null) throw error;
    await gate;
    return _questions.take(amount).toList();
  }

  @override
  Future<void> resetSession() async {}
}

/// fake_cloud_firestore runs transactions without isolation. Firestore
/// guarantees that transactions on the same document behave as if they ran
/// one after the other (the loser is retried), so this fake runs them in
/// order.
class _SerialFirestore extends FakeFirebaseFirestore {
  Future<void> _last = Future<void>.value();

  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> transactionHandler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) {
    final run = _last.then(
      (_) => super.runTransaction(
        transactionHandler,
        timeout: timeout,
        maxAttempts: maxAttempts,
      ),
    );
    _last = run.then<void>((_) {}, onError: (Object _) {});
    return run;
  }
}
