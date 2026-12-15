import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/local/app_database.dart';
import 'package:quiz_arena/data/local/daos/category_dao.dart';
import 'package:quiz_arena/data/repositories/match_repository_impl.dart';
import 'package:quiz_arena/domain/models/category.dart';
import 'package:quiz_arena/domain/models/game_mode.dart';
import 'package:quiz_arena/domain/models/match.dart';
import 'package:quiz_arena/domain/models/match_answer.dart';
import 'package:quiz_arena/domain/models/pending_score.dart';
import 'package:quiz_arena/domain/models/player.dart';
import 'package:quiz_arena/domain/models/question.dart';
import 'package:quiz_arena/domain/repositories/match_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final _t0 = DateTime.utc(2026, 12, 13, 10);

final owner = Player(
  id: 'owner',
  nickname: 'Moaz',
  isGuest: false,
  createdAt: _t0,
);
final guest = Player(
  id: 'guest',
  nickname: 'Sara',
  isGuest: true,
  createdAt: _t0,
);

Match match(
  String id, {
  GameMode mode = GameMode.solo,
  int? categoryId = 9,
  int finishedMinutes = 5,
  int total = 2,
}) => Match(
  id: id,
  playerId: 'owner',
  mode: mode,
  categoryId: categoryId,
  difficulty: 'easy',
  totalQuestions: total,
  points: 20,
  correctCount: 2,
  startedAt: _t0,
  finishedAt: _t0.add(Duration(minutes: finishedMinutes)),
);

MatchAnswer answer(
  String matchId,
  int index, {
  String playerId = 'owner',
  int? chosen = 1,
  bool skipped = false,
  int points = 10,
}) => MatchAnswer(
  matchId: matchId,
  playerId: playerId,
  questionIndex: index,
  questionId: 'q$index',
  questionSource: QuestionSource.api,
  questionText: 'Question $index?',
  options: const <String>['A', 'B', 'C', 'D'],
  correctIndex: 1,
  chosenIndex: chosen,
  isCorrect: chosen == 1,
  timeTakenMs: 1500,
  skipped: skipped,
  points: chosen == 1 ? points : 0,
);

PendingScore scoreFor(Match m, {String scoreId = 'score-1'}) =>
    PendingScore.fromMatch(
      m,
      scoreId: scoreId,
      nickname: 'Moaz',
      weekId: '2026-W50',
    );

void main() {
  sqfliteFfiInit();

  late AppDatabase appDatabase;
  late Database db;
  late MatchRepositoryImpl repository;

  setUp(() async {
    // In-memory database: every test starts from an empty schema.
    appDatabase = AppDatabase(factory: databaseFactoryFfi);
    db = await appDatabase.database;
    repository = MatchRepositoryImpl(appDatabase);
    await CategoryDao(db).upsertAll(const <Category>[
      Category(id: 9, name: 'General Knowledge'),
      Category(id: 22, name: 'Geography'),
    ]);
  });

  tearDown(() => appDatabase.close());

  Future<int> count(String table) async =>
      (await db.rawQuery('SELECT COUNT(*) AS n FROM $table')).first['n']!
          as int;

  test('implements MatchRepository', () {
    expect(repository, isA<MatchRepository>());
  });

  group('saveMatch', () {
    test('saves players, match, answers and pending score together', () async {
      final m = match('m1');
      await repository.saveMatch(
        m,
        <MatchAnswer>[answer('m1', 0), answer('m1', 1)],
        players: <Player>[owner],
        pendingScore: scoreFor(m),
      );

      expect(await count('players'), 1);
      expect(await count('matches'), 1);
      expect(await count('match_answers'), 2);
      final pending = await db.query('pending_scores');
      expect(PendingScore.fromMap(pending.single), scoreFor(m));
    });

    test('a pass-and-play match saves every player without a score', () async {
      await repository.saveMatch(
        match('m1', mode: GameMode.passAndPlay),
        <MatchAnswer>[
          answer('m1', 0, playerId: 'guest'),
          answer('m1', 0),
          answer('m1', 1, playerId: 'guest', chosen: 3),
          answer('m1', 1),
        ],
        players: <Player>[owner, guest],
      );

      final detail = (await repository.getMatchDetail('m1'))!;
      expect(
        detail.answers.map((a) => (a.questionIndex, a.playerId)),
        <(int, String)>[(0, 'owner'), (0, 'guest'), (1, 'owner'), (1, 'guest')],
      );
      expect(detail.match.players, const <MatchPlayerScore>[
        MatchPlayerScore(
          playerId: 'owner',
          nickname: 'Moaz',
          points: 20,
          correct: 2,
        ),
        MatchPlayerScore(
          playerId: 'guest',
          nickname: 'Sara',
          points: 10,
          correct: 1,
        ),
      ]);
      expect(await count('pending_scores'), 0);
    });

    group('a failure mid-save leaves no partial rows', () {
      Future<void> expectNothingSaved() async {
        expect(await count('players'), 0);
        expect(await count('matches'), 0);
        expect(await count('match_answers'), 0);
        expect(await count('pending_scores'), 0);
      }

      test('when an answer fails after the match was inserted', () async {
        await expectLater(
          repository.saveMatch(
            match('m1'),
            // Same player, same question index: breaks the UNIQUE key.
            <MatchAnswer>[answer('m1', 0), answer('m1', 0)],
            players: <Player>[owner],
          ),
          throwsA(isA<Conflict>()),
        );
        await expectNothingSaved();
      });

      test('when the pending score fails as the last step', () async {
        final m = match('m1');
        // total = 0 breaks the CHECK (total > 0) on pending_scores.
        final broken = PendingScore(
          scoreId: 'score-1',
          matchId: 'm1',
          uid: 'owner',
          nickname: 'Moaz',
          mode: GameMode.solo,
          points: 20,
          correct: 2,
          total: 0,
          weekId: '2026-W50',
          createdAt: m.finishedAt,
        );

        await expectLater(
          repository.saveMatch(
            m,
            <MatchAnswer>[answer('m1', 0), answer('m1', 1)],
            players: <Player>[owner],
            pendingScore: broken,
          ),
          throwsA(isA<Storage>()),
        );
        await expectNothingSaved();
      });

      test('when the match row itself is invalid', () async {
        await expectLater(
          repository.saveMatch(
            match('m1', categoryId: 777),
            <MatchAnswer>[answer('m1', 0)],
            players: <Player>[owner],
          ),
          throwsA(isA<Storage>()),
        );
        await expectNothingSaved();
      });
    });

    test(
      'saving the same match twice throws Conflict and keeps the first',
      () async {
        await repository.saveMatch(
          match('m1'),
          <MatchAnswer>[answer('m1', 0)],
          players: <Player>[owner],
        );

        await expectLater(
          repository.saveMatch(
            match('m1'),
            <MatchAnswer>[answer('m1', 0), answer('m1', 1)],
            players: <Player>[owner],
          ),
          throwsA(isA<Conflict>()),
        );
        expect(await count('match_answers'), 1);
      },
    );

    test('onPendingScoreSaved runs after a save that queued a score', () async {
      final saved = <String>[];
      final hooked = MatchRepositoryImpl(
        appDatabase,
        onPendingScoreSaved: (score) => saved.add(score.scoreId),
      );
      final m = match('m-hook');
      await hooked.saveMatch(
        m,
        [answer('m-hook', 0), answer('m-hook', 1)],
        players: [owner],
        pendingScore: scoreFor(m),
      );
      await hooked.saveMatch(
        match('m-no-score'),
        [answer('m-no-score', 0), answer('m-no-score', 1)],
        players: [owner],
      );

      expect(saved, [scoreFor(m).scoreId]);
    });

    test('a score_id that is already queued is not queued twice', () async {
      final first = match('m1');
      final second = match('m2');
      await repository.saveMatch(
        first,
        <MatchAnswer>[answer('m1', 0)],
        players: <Player>[owner],
        pendingScore: scoreFor(first),
      );
      await repository.saveMatch(
        second,
        <MatchAnswer>[answer('m2', 0)],
        players: <Player>[owner],
        pendingScore: scoreFor(second),
      );

      final pending = await db.query('pending_scores');
      expect(pending.single['match_id'], 'm1');
      expect(await count('matches'), 2);
    });

    test('an existing player is updated, not duplicated', () async {
      await repository.saveMatch(
        match('m1'),
        <MatchAnswer>[answer('m1', 0)],
        players: <Player>[owner],
      );
      await repository.saveMatch(
        match('m2'),
        <MatchAnswer>[answer('m2', 0)],
        players: <Player>[
          Player(
            id: 'owner',
            nickname: 'Moaz D',
            isGuest: false,
            createdAt: _t0,
          ),
        ],
      );

      final rows = await db.query('players');
      expect(rows.single['nickname'], 'Moaz D');
    });

    group('rejects inconsistent data with Validation', () {
      Future<void> expectInvalid(Future<void> save) async {
        await expectLater(save, throwsA(isA<Validation>()));
        expect(await count('matches'), 0);
      }

      test(
        'owner missing from players',
        () => expectInvalid(
          repository.saveMatch(
            match('m1'),
            <MatchAnswer>[answer('m1', 0, playerId: 'guest')],
            players: <Player>[guest],
          ),
        ),
      );

      test(
        'answer from an unknown player',
        () => expectInvalid(
          repository.saveMatch(
            match('m1'),
            <MatchAnswer>[answer('m1', 0, playerId: 'guest')],
            players: <Player>[owner],
          ),
        ),
      );

      test(
        'answer for another match',
        () => expectInvalid(
          repository.saveMatch(
            match('m1'),
            <MatchAnswer>[answer('m2', 0)],
            players: <Player>[owner],
          ),
        ),
      );

      test(
        'answer past the last question',
        () => expectInvalid(
          repository.saveMatch(
            match('m1', total: 1),
            <MatchAnswer>[answer('m1', 1)],
            players: <Player>[owner],
          ),
        ),
      );

      test('pending score for a mode that is not uploaded', () {
        final m = match('m1', mode: GameMode.passAndPlay);
        return expectInvalid(
          repository.saveMatch(
            m,
            <MatchAnswer>[answer('m1', 0)],
            players: <Player>[owner],
            pendingScore: scoreFor(m),
          ),
        );
      });

      test('pending score for a guest owner', () {
        final m = match('m1');
        return expectInvalid(
          repository.saveMatch(
            m,
            <MatchAnswer>[answer('m1', 0)],
            players: <Player>[
              Player(
                id: 'owner',
                nickname: 'Anon',
                isGuest: true,
                createdAt: _t0,
              ),
            ],
            pendingScore: scoreFor(m),
          ),
        );
      });

      test(
        'pending score of another match',
        () => expectInvalid(
          repository.saveMatch(
            match('m1'),
            <MatchAnswer>[answer('m1', 0)],
            players: <Player>[owner],
            pendingScore: scoreFor(match('other')),
          ),
        ),
      );
    });
  });

  group('getHistory', () {
    setUp(() async {
      for (final (id, minutes) in <(String, int)>[
        ('m-a', 3),
        ('m-b', 40),
        ('m-c', 10),
        ('m-d', 25),
        ('m-e', 1),
      ]) {
        await repository.saveMatch(
          match(id, finishedMinutes: minutes),
          <MatchAnswer>[answer(id, 0), answer(id, 1, chosen: 0)],
          players: <Player>[owner],
        );
      }
    });

    test('is ordered by finish time, newest first', () async {
      final history = await repository.getHistory('owner');

      expect(history.map((m) => m.id), <String>[
        'm-b',
        'm-d',
        'm-c',
        'm-a',
        'm-e',
      ]);
    });

    test('is paged with limit and offset', () async {
      Future<List<String>> page(int offset) async =>
          (await repository.getHistory(
            'owner',
            limit: 2,
            offset: offset,
          )).map((m) => m.id).toList();

      expect(await page(0), <String>['m-b', 'm-d']);
      expect(await page(2), <String>['m-c', 'm-a']);
      expect(await page(4), <String>['m-e']);
      expect(await page(6), isEmpty);
    });

    test('fills each match with its player totals', () async {
      final history = await repository.getHistory('owner', limit: 2);

      for (final m in history) {
        expect(m.players, const <MatchPlayerScore>[
          MatchPlayerScore(
            playerId: 'owner',
            nickname: 'Moaz',
            points: 10,
            correct: 1,
          ),
        ]);
      }
    });

    test('only lists the given player and handles limit 0', () async {
      expect(await repository.getHistory('guest'), isEmpty);
      expect(await repository.getHistory('owner', limit: 0), isEmpty);
    });
  });

  group('getMatchDetail', () {
    test('returns the match with every answer', () async {
      final answers = <MatchAnswer>[
        answer('m1', 0),
        answer('m1', 1, chosen: null, skipped: true),
      ];
      await repository.saveMatch(
        match('m1'),
        answers,
        players: <Player>[owner],
      );

      final detail = (await repository.getMatchDetail('m1'))!;
      expect(detail.match.id, 'm1');
      expect(detail.answers, hasLength(2));
      expect(detail.answers[1].skipped, isTrue);
      expect(detail.answers[1].chosenIndex, isNull);
      expect(detail.answersOf('owner'), hasLength(2));
    });

    test('returns null for an unknown match', () async {
      expect(await repository.getMatchDetail('missing'), isNull);
    });
  });

  test('getAccuracyStats groups by category without skipped answers', () async {
    await repository.saveMatch(
      match('geo', categoryId: 22, total: 3),
      <MatchAnswer>[
        answer('geo', 0),
        answer('geo', 1, chosen: 0),
        answer('geo', 2, chosen: null, skipped: true),
      ],
      players: <Player>[owner],
    );
    await repository.saveMatch(
      match('pack', mode: GameMode.pack, categoryId: null),
      <MatchAnswer>[answer('pack', 0)],
      players: <Player>[owner],
    );

    expect(await repository.getAccuracyStats('owner'), const <CategoryAccuracy>[
      CategoryAccuracy(
        categoryId: 22,
        categoryName: 'Geography',
        answered: 2,
        correct: 1,
      ),
      CategoryAccuracy(categoryId: null, answered: 1, correct: 1),
    ]);
  });
}
