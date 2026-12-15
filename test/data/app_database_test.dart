import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:quiz_arena/data/local/app_database.dart';
import 'package:quiz_arena/data/local/migrations/migration_v1.dart';
import 'package:quiz_arena/data/local/migrations/migration_v2.dart';
import 'package:quiz_arena/data/local/migrations/migration_v3.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late AppDatabase appDatabase;
  late Database db;

  setUp(() async {
    appDatabase = AppDatabase(factory: databaseFactoryFfi);
    db = await appDatabase.database;
  });

  tearDown(() => appDatabase.close());

  Future<Set<String>> namesOf(String type) async {
    final rows = await db.query(
      'sqlite_master',
      columns: <String>['name'],
      where: "type = ? AND name NOT LIKE 'sqlite_%'",
      whereArgs: <Object>[type],
    );
    return rows.map((r) => r['name']! as String).toSet();
  }

  Future<List<Map<String, Object?>>> foreignKeysOf(String table) =>
      db.rawQuery('PRAGMA foreign_key_list($table)');

  group('migration v1 on a fresh install', () {
    test('creates all 9 tables (v4 adds daily_challenges)', () async {
      expect(await namesOf('table'), AppDatabase.tableNames.toSet());
    });

    test(
      'creates the 10 explicit indexes (v3 swaps the player index)',
      () async {
        expect(await namesOf('index'), <String>{
          'idx_cached_questions_category_used',
          'idx_match_answers_match_id',
          'idx_match_answers_player_stats',
          'idx_matches_player_finished',
          'idx_matches_category_id',
          'idx_matches_pack_id',
          'idx_pending_scores_status',
          'ux_pending_scores_score_id',
          'idx_pending_scores_match_id',
          'idx_pending_scores_uid',
        });
      },
    );

    test('sets user_version to the latest version', () async {
      final rows = await db.rawQuery('PRAGMA user_version');
      expect(rows.single.values.single, AppDatabase.version);
    });

    test('turns foreign keys on', () async {
      final rows = await db.rawQuery('PRAGMA foreign_keys');
      expect(rows.single.values.single, 1);
    });

    test('declares the foreign keys from schema.md', () async {
      Future<Map<String, String>> fks(String table) async => {
        for (final row in await foreignKeysOf(table))
          '${row['from']}': '${row['table']}.${row['to']} ${row['on_delete']}',
      };

      expect(await fks('players'), isEmpty);
      expect(await fks('categories'), isEmpty);
      expect(await fks('question_packs'), isEmpty);
      expect(await fks('cached_questions'), {
        'category_id': 'categories.id CASCADE',
      });
      expect(await fks('pack_questions'), {
        'pack_id': 'question_packs.id CASCADE',
      });
      expect(await fks('matches'), {
        'player_id': 'players.id CASCADE',
        'category_id': 'categories.id SET NULL',
        'pack_id': 'question_packs.id SET NULL',
      });
      expect(await fks('match_answers'), {
        'match_id': 'matches.id CASCADE',
        'player_id': 'players.id NO ACTION',
      });
      expect(await fks('pending_scores'), {
        'match_id': 'matches.id SET NULL',
        'uid': 'players.id NO ACTION',
      });
    });

    test('passes the SQLite foreign key check', () async {
      expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
    });
  });

  group('constraints', () {
    const now = 1765000000000;

    Future<void> seedMatch() async {
      await db.insert('players', {
        'id': 'uid-1',
        'nickname': 'Moaz',
        'created_at': now,
      });
      await db.insert('categories', {
        'id': 9,
        'name': 'General Knowledge',
        'updated_at': now,
      });
      await db.insert('matches', {
        'id': 'm-1',
        'player_id': 'uid-1',
        'mode': 'solo',
        'category_id': 9,
        'total_questions': 1,
        'started_at': now,
        'finished_at': now,
      });
      await db.insert('match_answers', {
        'match_id': 'm-1',
        'player_id': 'uid-1',
        'question_index': 0,
        'question_id': 'q-1',
        'question_source': 'api',
        'question_text': '2 + 2?',
        'option_0': '3',
        'option_1': '4',
        'option_2': '5',
        'option_3': '6',
        'correct_index': 1,
        'chosen_index': 1,
        'is_correct': 1,
        'time_taken_ms': 1200,
      });
    }

    Map<String, Object?> pendingScore(String scoreId) => {
      'score_id': scoreId,
      'match_id': 'm-1',
      'uid': 'uid-1',
      'nickname': 'Moaz',
      'mode': 'solo',
      'points': 100,
      'correct': 1,
      'total': 1,
      'week_id': '2026-W50',
      'created_at': now,
    };

    test('rejects a row whose parent does not exist', () async {
      expect(
        () => db.insert('matches', {
          'id': 'm-x',
          'player_id': 'missing',
          'mode': 'solo',
          'total_questions': 1,
          'started_at': now,
          'finished_at': now,
        }),
        throwsA(isA<DatabaseException>()),
      );
    });

    test(
      'deleting a match cascades to its answers and keeps the score',
      () async {
        await seedMatch();
        await db.insert('pending_scores', pendingScore('s-1'));

        await db.delete('matches', where: 'id = ?', whereArgs: <Object>['m-1']);

        expect(await db.query('match_answers'), isEmpty);
        final scores = await db.query('pending_scores');
        expect(scores.single['match_id'], isNull);
      },
    );

    test('deleting a category sets matches.category_id to null', () async {
      await seedMatch();
      await db.delete('categories', where: 'id = ?', whereArgs: <Object>[9]);

      final match = await db.query('matches');
      expect(match.single['category_id'], isNull);
    });

    test('rejects a duplicate score_id', () async {
      await seedMatch();
      await db.insert('pending_scores', pendingScore('s-1'));
      expect(
        () => db.insert('pending_scores', pendingScore('s-1')),
        throwsA(isA<DatabaseException>()),
      );
    });

    test('rejects an unknown game mode', () async {
      await seedMatch();
      expect(
        () => db.insert('matches', {
          'id': 'm-2',
          'player_id': 'uid-1',
          'mode': 'arcade',
          'total_questions': 1,
          'started_at': now,
          'finished_at': now,
        }),
        throwsA(isA<DatabaseException>()),
      );
    });
  });

  test(
    'reopening an existing file keeps data and does not re-run v1',
    () async {
      final dir = await Directory.systemTemp.createTemp('quiz_arena_db_');
      addTearDown(() => dir.delete(recursive: true));
      final path = p.join(dir.path, AppDatabase.fileName);

      final first = AppDatabase(factory: databaseFactoryFfi, path: path);
      await (await first.database).insert('players', {
        'id': 'uid-1',
        'nickname': 'Moaz',
        'created_at': 0,
      });
      await first.close();

      final second = AppDatabase(factory: databaseFactoryFfi, path: path);
      addTearDown(second.close);
      final reopened = await second.database;

      expect(await reopened.query('players'), hasLength(1));
      final fk = await reopened.rawQuery('PRAGMA foreign_keys');
      expect(fk.single.values.single, 1);
    },
  );

  group('migration v2 (C-11)', () {
    test('a fresh install has kind and payload on pending_scores', () async {
      final columns = await db.rawQuery('PRAGMA table_info(pending_scores)');
      final byName = {for (final c in columns) c['name']! as String: c};
      expect(byName['kind']!['dflt_value'], "'score'");
      expect(byName['kind']!['notnull'], 1);
      expect(byName['payload']!['notnull'], 0);
    });

    test(
      'an upgrade from version 1 keeps queued scores as kind score',
      () async {
        final dir = await Directory.systemTemp.createTemp('quiz_arena_v1_');
        addTearDown(() => dir.delete(recursive: true));
        final path = p.join(dir.path, AppDatabase.fileName);

        final v1 = await databaseFactoryFfi.openDatabase(
          path,
          options: OpenDatabaseOptions(
            version: 1,
            onCreate: (db, _) async {
              for (final statement in migrationV1) {
                await db.execute(statement);
              }
            },
          ),
        );
        await v1.insert('players', {
          'id': 'uid-1',
          'nickname': 'Moaz',
          'created_at': 0,
        });
        await v1.insert('pending_scores', {
          'score_id': 's-1',
          'uid': 'uid-1',
          'nickname': 'Moaz',
          'mode': 'solo',
          'points': 10,
          'correct': 1,
          'total': 1,
          'week_id': '2026-W50',
          'created_at': 0,
        });
        await v1.close();

        final upgraded = AppDatabase(factory: databaseFactoryFfi, path: path);
        addTearDown(upgraded.close);
        final db2 = await upgraded.database;

        expect(await db2.getVersion(), AppDatabase.version);
        final row = (await db2.query('pending_scores')).single;
        expect(row['kind'], 'score');
        expect(row['payload'], isNull);
        expect(
          () => db2.update('pending_scores', {'kind': 'gift'}),
          throwsA(isA<DatabaseException>()),
        );
      },
    );
  });

  group('migration v3 (C-14)', () {
    test(
      'an upgrade from version 2 swaps the player index and keeps answers',
      () async {
        final dir = await Directory.systemTemp.createTemp('quiz_arena_v2_');
        addTearDown(() => dir.delete(recursive: true));
        final path = p.join(dir.path, AppDatabase.fileName);

        final v2 = await databaseFactoryFfi.openDatabase(
          path,
          options: OpenDatabaseOptions(
            version: 2,
            onCreate: (db, _) async {
              for (final statement in <String>[
                ...migrationV1,
                ...migrationV2,
              ]) {
                await db.execute(statement);
              }
            },
          ),
        );
        await v2.insert('players', {
          'id': 'uid-1',
          'nickname': 'Moaz',
          'created_at': 0,
        });
        await v2.insert('matches', {
          'id': 'm-1',
          'player_id': 'uid-1',
          'mode': 'solo',
          'total_questions': 1,
          'started_at': 0,
          'finished_at': 1,
        });
        await v2.insert('match_answers', {
          'match_id': 'm-1',
          'player_id': 'uid-1',
          'question_index': 0,
          'question_id': 'q-1',
          'question_source': 'api',
          'question_text': 'Q?',
          'option_0': 'A',
          'option_1': 'B',
          'option_2': 'C',
          'option_3': 'D',
          'correct_index': 1,
          'chosen_index': 1,
          'is_correct': 1,
          'time_taken_ms': 1200,
        });
        await v2.close();

        final upgraded = AppDatabase(factory: databaseFactoryFfi, path: path);
        addTearDown(upgraded.close);
        final db3 = await upgraded.database;

        expect(await db3.getVersion(), AppDatabase.version);
        final indexes = (await db3.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'index' "
          "AND tbl_name = 'match_answers' AND name NOT LIKE 'sqlite_%'",
        )).map((r) => r['name']).toSet();
        expect(indexes, <String>{
          'idx_match_answers_match_id',
          'idx_match_answers_player_stats',
        });
        expect(await db3.query('match_answers'), hasLength(1));
      },
    );
  });

  group('migration v4 (C-16)', () {
    test('an upgrade from version 3 adds daily_challenges', () async {
      final dir = await Directory.systemTemp.createTemp('quiz_arena_v3_');
      addTearDown(() => dir.delete(recursive: true));
      final path = p.join(dir.path, AppDatabase.fileName);

      final v3 = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 3,
          onCreate: (db, _) async {
            for (final statement in <String>[
              ...migrationV1,
              ...migrationV2,
              ...migrationV3,
            ]) {
              await db.execute(statement);
            }
          },
        ),
      );
      await v3.insert('players', {
        'id': 'uid-1',
        'nickname': 'Moaz',
        'created_at': 0,
      });
      await v3.close();

      final upgraded = AppDatabase(factory: databaseFactoryFfi, path: path);
      addTearDown(upgraded.close);
      final db4 = await upgraded.database;

      expect(await db4.getVersion(), 4);
      expect(await db4.query('players'), hasLength(1));
      await db4.insert('daily_challenges', {
        'date': '2026-12-15',
        'questions': '[]',
        'created_by': 'uid-1',
        'saved_at': 0,
      });
      expect(await db4.query('daily_challenges'), hasLength(1));
    });

    test('rejects a date that is not yyyy-MM-dd', () async {
      expect(
        () => db.insert('daily_challenges', {
          'date': '15/12/2026',
          'questions': '[]',
          'created_by': 'uid-1',
          'saved_at': 0,
        }),
        throwsA(isA<DatabaseException>()),
      );
    });
  });
}
