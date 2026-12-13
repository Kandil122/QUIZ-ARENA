import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/data/local/app_database.dart';
import 'package:quiz_arena/data/local/daos/category_dao.dart';
import 'package:quiz_arena/domain/models/category.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late AppDatabase appDatabase;
  late Database db;
  late CategoryDao dao;
  var now = DateTime.utc(2026, 12, 13, 10);

  setUp(() async {
    appDatabase = AppDatabase(factory: databaseFactoryFfi);
    db = await appDatabase.database;
    now = DateTime.utc(2026, 12, 13, 10);
    dao = CategoryDao(db, clock: () => now);
  });

  tearDown(() => appDatabase.close());

  test('getAll is empty before anything is cached', () async {
    expect(await dao.getAll(), isEmpty);
    expect(await dao.lastUpdatedAt(), isNull);
  });

  test('upsertAll inserts categories and getAll sorts them by name', () async {
    await dao.upsertAll(const <Category>[
      Category(id: 22, name: 'Geography'),
      Category(id: 9, name: 'General Knowledge', questionCount: 300),
      Category(id: 18, name: 'Science: Computers'),
    ]);

    expect(await dao.getAll(), const <Category>[
      Category(id: 9, name: 'General Knowledge', questionCount: 300),
      Category(id: 22, name: 'Geography'),
      Category(id: 18, name: 'Science: Computers'),
    ]);
    expect(
      await dao.findById(18),
      const Category(id: 18, name: 'Science: Computers'),
    );
    expect(await dao.findById(99), isNull);
  });

  test('upserting the same id updates it without a duplicate', () async {
    await dao.upsertAll(const <Category>[Category(id: 9, name: 'General')]);
    now = DateTime.utc(2026, 12, 14);
    await dao.upsertAll(const <Category>[
      Category(id: 9, name: 'General Knowledge', questionCount: 120),
    ]);

    expect(await dao.getAll(), const <Category>[
      Category(id: 9, name: 'General Knowledge', questionCount: 120),
    ]);
    expect(await dao.lastUpdatedAt(), DateTime.utc(2026, 12, 14));
  });

  test('refreshing a category keeps its cached questions', () async {
    await dao.upsertAll(const <Category>[Category(id: 9, name: 'General')]);
    await db.insert('cached_questions', <String, Object?>{
      'id': 'q1',
      'category_id': 9,
      'difficulty': 'easy',
      'question_text': 'Q?',
      'option_0': 'a',
      'option_1': 'b',
      'option_2': 'c',
      'option_3': 'd',
      'correct_index': 0,
      'fetched_at': 1,
    });

    await dao.upsertAll(const <Category>[Category(id: 9, name: 'General')]);

    expect(await db.query('cached_questions'), hasLength(1));
  });
}
