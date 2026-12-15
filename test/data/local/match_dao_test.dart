import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/local/app_database.dart';
import 'package:quiz_arena/data/local/daos/category_dao.dart';
import 'package:quiz_arena/data/local/daos/match_answer_dao.dart';
import 'package:quiz_arena/data/local/daos/match_dao.dart';
import 'package:quiz_arena/data/local/daos/player_dao.dart';
import 'package:quiz_arena/domain/models/category.dart';
import 'package:quiz_arena/domain/models/game_mode.dart';
import 'package:quiz_arena/domain/models/match.dart';
import 'package:quiz_arena/domain/models/match_answer.dart';
import 'package:quiz_arena/domain/models/player.dart';
import 'package:quiz_arena/domain/models/question.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final _t0 = DateTime.utc(2026, 12, 13, 10);

Match match(
  String id, {
  String playerId = 'owner',
  GameMode mode = GameMode.solo,
  int? categoryId = 9,
  int finishedMinutes = 5,
  int points = 0,
  int correct = 0,
}) => Match(
  id: id,
  playerId: playerId,
  mode: mode,
  categoryId: categoryId,
  difficulty: 'easy',
  totalQuestions: 3,
  points: points,
  correctCount: correct,
  startedAt: _t0,
  finishedAt: _t0.add(Duration(minutes: finishedMinutes)),
);

MatchAnswer answer(
  String matchId,
  int index, {
  String playerId = 'owner',
  int? chosen = 1,
  bool skipped = false,
  int points = 0,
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
  timeTakenMs: 1200,
  skipped: skipped,
  points: points,
);

void main() {
  sqfliteFfiInit();

  late AppDatabase appDatabase;
  late Database db;
  late MatchDao matches;
  late MatchAnswerDao answers;

  setUp(() async {
    // In-memory database: every test starts from an empty schema v1.
    appDatabase = AppDatabase(factory: databaseFactoryFfi);
    db = await appDatabase.database;
    matches = MatchDao(db);
    answers = MatchAnswerDao(db);
    await PlayerDao(db).upsertAll(<Player>[
      Player(id: 'owner', nickname: 'Moaz', isGuest: false, createdAt: _t0),
      Player(id: 'guest', nickname: 'Sara', isGuest: true, createdAt: _t0),
    ]);
    await CategoryDao(db).upsertAll(const <Category>[
      Category(id: 9, name: 'General Knowledge'),
      Category(id: 22, name: 'Geography'),
    ]);
  });

  tearDown(() => appDatabase.close());

  group('MatchDao', () {
    test('insert then findById returns the same match', () async {
      final m = match('m1', points: 30, correct: 2);
      await matches.insert(m);

      expect(await matches.findById('m1'), m);
      expect(await matches.findById('missing'), isNull);
    });

    test('inserting the same id twice throws Conflict', () async {
      await matches.insert(match('m1'));

      expect(() => matches.insert(match('m1')), throwsA(isA<Conflict>()));
    });

    test('a match for an unknown player throws Storage', () async {
      expect(
        () => matches.insert(match('m1', playerId: 'nobody')),
        throwsA(isA<Storage>()),
      );
    });

    test('getHistory is newest first, per player, and pages', () async {
      await matches.insert(match('old', finishedMinutes: 1));
      await matches.insert(match('new', finishedMinutes: 30));
      await matches.insert(match('mid', finishedMinutes: 10));
      await matches.insert(match('other', playerId: 'guest'));

      Future<List<String>> ids({int limit = 20, int offset = 0}) async =>
          (await matches.getHistory(
            'owner',
            limit: limit,
            offset: offset,
          )).map((m) => m.id).toList();

      expect(await ids(), <String>['new', 'mid', 'old']);
      expect(await ids(limit: 2), <String>['new', 'mid']);
      expect(await ids(limit: 2, offset: 2), <String>['old']);
      expect(await matches.countForPlayer('owner'), 3);
    });

    test('playerScores sums each player from match_answers', () async {
      await matches.insert(match('m1', mode: GameMode.passAndPlay));
      await answers.insertAll(<MatchAnswer>[
        answer('m1', 0, points: 10),
        answer('m1', 0, playerId: 'guest', chosen: 2),
        answer('m1', 1, points: 15),
        answer('m1', 1, playerId: 'guest', points: 12),
      ]);

      expect(await matches.playerScores('m1'), const <MatchPlayerScore>[
        MatchPlayerScore(
          playerId: 'owner',
          nickname: 'Moaz',
          points: 25,
          correct: 2,
        ),
        MatchPlayerScore(
          playerId: 'guest',
          nickname: 'Sara',
          points: 12,
          correct: 1,
        ),
      ]);
    });

    test('deleting a match deletes its answers (cascade)', () async {
      await matches.insert(match('m1'));
      await matches.insert(match('m2'));
      await answers.insertAll(<MatchAnswer>[
        answer('m1', 0),
        answer('m1', 1),
        answer('m2', 0),
      ]);

      expect(await matches.delete('m1'), isTrue);

      expect(await answers.countForMatch('m1'), 0);
      expect(await answers.countForMatch('m2'), 1);
      expect(await matches.delete('m1'), isFalse);
    });

    test(
      'deleting a match keeps its pending score (match_id set to null)',
      () async {
        await matches.insert(match('m1'));
        await db.insert('pending_scores', <String, Object?>{
          'score_id': 's1',
          'match_id': 'm1',
          'uid': 'owner',
          'nickname': 'Moaz',
          'mode': 'solo',
          'points': 10,
          'correct': 1,
          'total': 3,
          'week_id': '2026-W50',
          'created_at': 1,
        });

        await matches.delete('m1');

        final pending = await db.query('pending_scores');
        expect(pending.single['match_id'], isNull);
      },
    );

    test('works inside a transaction', () async {
      await expectLater(
        db.transaction((txn) async {
          await MatchDao(txn).insert(match('m1'));
          await MatchAnswerDao(txn).insertAll(<MatchAnswer>[answer('m1', 0)]);
          throw StateError('roll back');
        }),
        throwsStateError,
      );

      expect(await matches.findById('m1'), isNull);
      expect(await answers.countForMatch('m1'), 0);
    });
  });

  group('MatchAnswerDao', () {
    test('getForMatch returns answers by question index with ids', () async {
      await matches.insert(match('m1', mode: GameMode.passAndPlay));
      await answers.insertAll(<MatchAnswer>[
        answer('m1', 1),
        answer('m1', 0),
        answer('m1', 0, playerId: 'guest', chosen: null, skipped: true),
      ]);

      final stored = await answers.getForMatch('m1');

      expect(stored.map((a) => (a.questionIndex, a.playerId)), <(int, String)>[
        (0, 'owner'),
        (0, 'guest'),
        (1, 'owner'),
      ]);
      expect(stored.every((a) => a.id != null), isTrue);
      expect(stored[1].chosenIndex, isNull);
      expect(stored[1].skipped, isTrue);
      expect(stored[0].options, <String>['A', 'B', 'C', 'D']);
    });

    test(
      'the same player answering the same index twice is a Conflict',
      () async {
        await matches.insert(match('m1'));

        expect(
          () => answers.insertAll(<MatchAnswer>[
            answer('m1', 0),
            answer('m1', 0),
          ]),
          throwsA(isA<Conflict>()),
        );
      },
    );

    test('an answer for a match that does not exist throws Storage', () async {
      expect(
        () => answers.insertAll(<MatchAnswer>[answer('missing', 0)]),
        throwsA(isA<Storage>()),
      );
    });

    test(
      'accuracyByCategory groups by category, skips skipped, nulls last',
      () async {
        await matches.insert(match('geo', categoryId: 22));
        await matches.insert(match('gen', categoryId: 9));
        await matches.insert(
          match('pack', mode: GameMode.pack, categoryId: null),
        );
        await answers.insertAll(<MatchAnswer>[
          answer('geo', 0),
          answer('geo', 1, chosen: 0),
          answer('geo', 2, chosen: null, skipped: true),
          answer('gen', 0),
          answer('pack', 0, chosen: 3),
        ]);

        expect(
          await answers.accuracyByCategory('owner'),
          const <CategoryAccuracy>[
            CategoryAccuracy(
              categoryId: 9,
              categoryName: 'General Knowledge',
              answered: 1,
              correct: 1,
            ),
            CategoryAccuracy(
              categoryId: 22,
              categoryName: 'Geography',
              answered: 2,
              correct: 1,
            ),
            CategoryAccuracy(categoryId: null, answered: 1, correct: 0),
          ],
        );
        expect(await answers.accuracyByCategory('guest'), isEmpty);
      },
    );
  });
}
