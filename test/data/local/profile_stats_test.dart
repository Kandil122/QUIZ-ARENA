import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/data/local/app_database.dart';
import 'package:quiz_arena/data/local/daos/category_dao.dart';
import 'package:quiz_arena/data/local/daos/match_answer_dao.dart';
import 'package:quiz_arena/data/local/daos/match_dao.dart';
import 'package:quiz_arena/data/repositories/match_repository_impl.dart';
import 'package:quiz_arena/domain/models/category.dart';
import 'package:quiz_arena/domain/models/game_mode.dart';
import 'package:quiz_arena/domain/models/match.dart';
import 'package:quiz_arena/domain/models/match_answer.dart';
import 'package:quiz_arena/domain/models/player.dart';
import 'package:quiz_arena/domain/models/profile_stats.dart';
import 'package:quiz_arena/domain/models/question.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// C-14 (#46): Profile statistics queries.
//
// Every date below is local time, so the weekly numbers are the same in
// any time zone the tests run in.

/// Wednesday 16 December 2026, 15:00. Its week starts Monday 14 December.
final _now = DateTime(2026, 12, 16, 15);

final _owner = Player(
  id: 'owner',
  nickname: 'Moaz',
  isGuest: false,
  createdAt: DateTime(2026, 11, 1),
);
final _guest = Player(
  id: 'guest',
  nickname: 'Sara',
  isGuest: true,
  createdAt: DateTime(2026, 11, 1),
);
final _other = Player(
  id: 'other',
  nickname: 'Omar',
  isGuest: false,
  createdAt: DateTime(2026, 11, 1),
);

Match _match(
  String id, {
  required DateTime finishedAt,
  String playerId = 'owner',
  GameMode mode = GameMode.solo,
  int? categoryId = 9,
  int total = 4,
}) => Match(
  id: id,
  playerId: playerId,
  mode: mode,
  categoryId: categoryId,
  difficulty: categoryId == null ? null : 'easy',
  totalQuestions: total,
  points: 0,
  correctCount: 0,
  startedAt: finishedAt.subtract(const Duration(minutes: 3)),
  finishedAt: finishedAt,
);

/// [chosen] 1 is correct, any other index is wrong, null with [skipped]
/// false is a timeout.
MatchAnswer _answer(
  String matchId,
  int index, {
  required int ms,
  String playerId = 'owner',
  int? chosen = 1,
  bool skipped = false,
}) => MatchAnswer(
  matchId: matchId,
  playerId: playerId,
  questionIndex: index,
  questionId: '$matchId-q$index',
  questionSource: QuestionSource.api,
  questionText: 'Question $index?',
  options: const <String>['A', 'B', 'C', 'D'],
  correctIndex: 1,
  chosenIndex: chosen,
  isCorrect: chosen == 1,
  timeTakenMs: ms,
  skipped: skipped,
  points: chosen == 1 ? 10 : 0,
);

void main() {
  sqfliteFfiInit();

  late AppDatabase appDatabase;
  late Database db;
  late MatchRepositoryImpl repository;

  setUp(() async {
    appDatabase = AppDatabase(factory: databaseFactoryFfi);
    db = await appDatabase.database;
    repository = MatchRepositoryImpl(appDatabase);
    await CategoryDao(db).upsertAll(const <Category>[
      Category(id: 9, name: 'General Knowledge'),
      Category(id: 22, name: 'Geography'),
    ]);
  });

  tearDown(() => appDatabase.close());

  /// The sample history used by most tests.
  ///
  /// Owner's answers (not skipped):
  ///   General Knowledge (9): g1 3 answered, 2 correct; g2 2 answered,
  ///     1 correct (+1 skipped)                  → 5 answered, 3 correct
  ///   Geography (22): geo 2 answered, 2 correct; sci 1 wrong
  ///                                              → 3 answered, 2 correct
  ///   Packs (null): pack 1 correct, 1 timeout     → 2 answered, 1 correct
  /// Guest (pass-and-play): 2 answered, 1 correct in General Knowledge.
  /// Another account on the same phone: 1 answered in Geography.
  Future<void> seedHistory() async {
    await repository.saveMatch(
      _match('g1', finishedAt: DateTime(2026, 12, 14)), // Monday 00:00
      <MatchAnswer>[
        _answer('g1', 0, ms: 2000),
        _answer('g1', 1, ms: 4000),
        _answer('g1', 2, ms: 6000, chosen: 0),
      ],
      players: <Player>[_owner],
    );
    await repository.saveMatch(
      _match('g2', finishedAt: DateTime(2026, 12, 16, 9)),
      <MatchAnswer>[
        _answer('g2', 0, ms: 3000),
        _answer('g2', 1, ms: 5000, chosen: 2),
        _answer('g2', 2, ms: 9999, chosen: null, skipped: true),
      ],
      players: <Player>[_owner],
    );
    await repository.saveMatch(
      _match(
        'geo',
        categoryId: 22,
        finishedAt: DateTime(2026, 12, 13, 23, 59, 59, 999), // Sunday
      ),
      <MatchAnswer>[_answer('geo', 0, ms: 1000), _answer('geo', 1, ms: 3000)],
      players: <Player>[_owner],
    );
    await repository.saveMatch(
      _match('sci', categoryId: 22, finishedAt: DateTime(2026, 12, 8, 12)),
      <MatchAnswer>[_answer('sci', 0, ms: 7000, chosen: 3)],
      players: <Player>[_owner],
    );
    await repository.saveMatch(
      _match(
        'pack',
        mode: GameMode.pack,
        categoryId: null,
        finishedAt: DateTime(2026, 11, 25, 18), // three weeks ago
      ),
      <MatchAnswer>[
        _answer('pack', 0, ms: 2000),
        _answer('pack', 1, ms: 15000, chosen: null), // timeout
      ],
      players: <Player>[_owner],
    );
    await repository.saveMatch(
      _match(
        'pnp',
        mode: GameMode.passAndPlay,
        finishedAt: DateTime(2026, 12, 15, 20),
      ),
      <MatchAnswer>[
        _answer('pnp', 0, ms: 8000, playerId: 'guest'),
        _answer('pnp', 0, ms: 1000),
        _answer('pnp', 1, ms: 4000, playerId: 'guest', chosen: 0),
        _answer('pnp', 1, ms: 2000),
      ],
      players: <Player>[_owner, _guest],
    );
    await repository.saveMatch(
      _match(
        'omar',
        playerId: 'other',
        categoryId: 22,
        finishedAt: DateTime(2026, 12, 15, 10),
      ),
      <MatchAnswer>[_answer('omar', 0, ms: 500, playerId: 'other')],
      players: <Player>[_other],
    );
    await repository.saveMatch(
      _match('old', finishedAt: DateTime(2026, 9, 1)), // outside 8 weeks
      <MatchAnswer>[_answer('old', 0, ms: 6000)],
      players: <Player>[_owner],
    );
  }

  group('accuracy per category', () {
    test('returns correct numbers and names for the sample data', () async {
      await seedHistory();

      expect(
        await repository.getAccuracyStats('owner'),
        const <CategoryAccuracy>[
          // g1 3/2, g2 2/1, pnp 2/2 (owner's half), old 1/1
          CategoryAccuracy(
            categoryId: 9,
            categoryName: 'General Knowledge',
            answered: 8,
            correct: 6,
          ),
          // geo 2/2, sci 1/0
          CategoryAccuracy(
            categoryId: 22,
            categoryName: 'Geography',
            answered: 3,
            correct: 2,
          ),
          CategoryAccuracy(categoryId: null, answered: 2, correct: 1),
        ],
      );
    });

    test('a pass-and-play guest gets only their own answers', () async {
      await seedHistory();

      final stats = await repository.getAccuracyStats('guest');
      expect(stats, const <CategoryAccuracy>[
        CategoryAccuracy(
          categoryId: 9,
          categoryName: 'General Knowledge',
          answered: 2,
          correct: 1,
        ),
      ]);
      expect(stats.single.accuracy, 0.5);
    });

    test('is empty before the first game', () async {
      expect(await repository.getAccuracyStats('owner'), isEmpty);
    });
  });

  group('games per week', () {
    test('counts the owner\'s matches in each local week', () async {
      await seedHistory();

      final weeks = await repository.getGamesPerWeek(
        'owner',
        weeks: 4,
        now: _now,
      );

      expect(weeks, <WeeklyGames>[
        WeeklyGames(weekStart: DateTime(2026, 11, 23), games: 1), // pack
        WeeklyGames(weekStart: DateTime(2026, 11, 30), games: 0),
        WeeklyGames(weekStart: DateTime(2026, 12, 7), games: 2), // sci, geo
        WeeklyGames(weekStart: DateTime(2026, 12, 14), games: 3), // g1 g2 pnp
      ]);
    });

    test('defaults to 8 weeks and leaves out older games', () async {
      await seedHistory();

      final weeks = await repository.getGamesPerWeek('owner', now: _now);

      expect(weeks, hasLength(8));
      expect(weeks.first.weekStart, DateTime(2026, 10, 26));
      expect(weeks.last.weekStart, DateTime(2026, 12, 14));
      expect(
        weeks.fold<int>(0, (sum, w) => sum + w.games),
        6,
        reason: "'old' is before the window and 'omar' is another account",
      );
    });

    test('a guest owns no matches', () async {
      await seedHistory();

      final weeks = await repository.getGamesPerWeek(
        'guest',
        weeks: 2,
        now: _now,
      );
      expect(weeks.map((w) => w.games), <int>[0, 0]);
    });

    test('rejects a week count out of range', () {
      expect(
        () => repository.getGamesPerWeek('owner', weeks: 0, now: _now),
        throwsRangeError,
      );
      expect(
        () => repository.getGamesPerWeek(
          'owner',
          weeks: WeeklyGames.maxWeeks + 1,
          now: _now,
        ),
        throwsRangeError,
      );
    });
  });

  group('average answer time', () {
    test('averages every non-skipped answer, timeouts included', () async {
      await seedHistory();

      // g1 2000+4000+6000, g2 3000+5000, geo 1000+3000, sci 7000,
      // pack 2000+15000, pnp 1000+2000, old 6000 = 57000 ms over 13.
      final stats = await repository.getAnswerTimeStats('owner');
      expect(stats.answered, 13);
      expect(stats.averageMs, closeTo(57000 / 13, 1e-9));
      expect(stats.average, const Duration(milliseconds: 4385));

      expect(
        await repository.getAnswerTimeStats('guest'),
        const AnswerTimeStats(answered: 2, averageMs: 6000),
      );
    });

    test('is empty before the first game', () async {
      expect(
        await repository.getAnswerTimeStats('owner'),
        AnswerTimeStats.empty,
      );
      expect(AnswerTimeStats.empty.average, Duration.zero);
    });
  });

  group('WeeklyGames.boundaries', () {
    test('weeks start on Monday at local midnight, oldest first', () {
      final bounds = WeeklyGames.boundaries(_now, 3);

      expect(bounds, <DateTime>[
        DateTime(2026, 11, 30),
        DateTime(2026, 12, 7),
        DateTime(2026, 12, 14),
        DateTime(2026, 12, 21),
      ]);
    });

    test('a Monday at midnight starts its own week; Sunday ends it', () {
      expect(
        WeeklyGames.startOfWeek(DateTime(2026, 12, 14)),
        DateTime(2026, 12, 14),
      );
      expect(
        WeeklyGames.startOfWeek(DateTime(2026, 12, 20, 23, 59)),
        DateTime(2026, 12, 14),
      );
    });

    test('stays on local midnight across months and clock changes', () {
      // Spans the end of March and October, when many zones change clocks.
      for (final now in <DateTime>[
        DateTime(2027, 4, 7),
        DateTime(2027, 11, 3),
      ]) {
        for (final bound in WeeklyGames.boundaries(now, 6)) {
          expect(bound.weekday, DateTime.monday);
          expect(<int>[bound.hour, bound.minute, bound.second], <int>[0, 0, 0]);
        }
      }
    });
  });

  group('query plans use indexes', () {
    /// Detail lines of `EXPLAIN QUERY PLAN` for [sql].
    Future<List<String>> plan(String sql, List<Object> args) async {
      final rows = await db.rawQuery('EXPLAIN QUERY PLAN $sql', args);
      return rows.map((r) => r['detail']! as String).toList();
    }

    /// A full scan of a real table (the weeks CTE may be scanned: it is
    /// built from the query's own parameters).
    final tableScan = RegExp(
      r'^SCAN (a|m|c|match_answers|matches|categories)\b',
    );

    setUp(seedHistory);

    test('accuracy per category seeks the covering player index', () async {
      final details = await plan(MatchAnswerDao.accuracyByCategorySql, <Object>[
        'owner',
      ]);

      expect(details.where(tableScan.hasMatch), isEmpty, reason: '$details');
      expect(
        details,
        contains(
          startsWith(
            'SEARCH a USING COVERING INDEX idx_match_answers_player_stats',
          ),
        ),
      );
      expect(details, contains(startsWith('SEARCH m USING INDEX')));
    });

    test('average answer time reads only the covering index', () async {
      final details = await plan(MatchAnswerDao.answerTimeSql, <Object>[
        'owner',
      ]);

      expect(details, <Matcher>[
        startsWith(
          'SEARCH match_answers USING COVERING INDEX '
          'idx_match_answers_player_stats (player_id=? AND skipped=?)',
        ),
      ]);
    });

    test('games per week seeks idx_matches_player_finished', () async {
      final bounds = WeeklyGames.boundaries(_now, 8);
      final details = await plan(MatchDao.gamesPerWeekSql(8), <Object>[
        for (var i = 0; i < 8; i++) ...<int>[
          bounds[i].millisecondsSinceEpoch,
          bounds[i + 1].millisecondsSinceEpoch,
        ],
        'owner',
      ]);

      expect(details.where(tableScan.hasMatch), isEmpty, reason: '$details');
      expect(
        details,
        contains(
          startsWith(
            'SEARCH m USING COVERING INDEX idx_matches_player_finished '
            '(player_id=? AND finished_at>? AND finished_at<?)',
          ),
        ),
      );
    });
  });
}
