import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/local/app_database.dart';
import 'package:quiz_arena/data/local/daos/player_dao.dart';
import 'package:quiz_arena/domain/models/player.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late AppDatabase appDatabase;
  late Database db;
  late PlayerDao dao;

  final owner = Player(
    id: 'uid-1',
    nickname: 'Moaz',
    isGuest: false,
    createdAt: DateTime.utc(2026, 12, 1),
  );
  final guest = Player(
    id: 'guest-1',
    nickname: 'Guest',
    isGuest: true,
    createdAt: DateTime.utc(2026, 12, 2),
  );

  setUp(() async {
    // In-memory database: every test starts from an empty schema v1.
    appDatabase = AppDatabase(factory: databaseFactoryFfi);
    db = await appDatabase.database;
    dao = PlayerDao(db);
  });

  tearDown(() => appDatabase.close());

  Future<int> rowCount() async =>
      (await db.rawQuery('SELECT COUNT(*) AS n FROM players')).first['n']!
          as int;

  test('upsert inserts a new player that findById returns', () async {
    await dao.upsert(owner);

    expect(await dao.findById('uid-1'), owner);
    expect(await dao.findById('missing'), isNull);
  });

  test(
    'upsert twice does not create a duplicate and keeps created_at',
    () async {
      await dao.upsert(owner);
      await dao.upsert(
        Player(
          id: 'uid-1',
          nickname: 'Moaz D',
          isGuest: false,
          createdAt: DateTime.utc(2030),
        ),
      );

      expect(await rowCount(), 1);
      final stored = await dao.findById('uid-1');
      expect(stored!.nickname, 'Moaz D');
      expect(stored.createdAt, owner.createdAt);
    },
  );

  test('upsert of an existing player keeps its match history', () async {
    await dao.upsert(owner);
    await db.insert('matches', <String, Object?>{
      'id': 'm1',
      'player_id': 'uid-1',
      'mode': 'solo',
      'total_questions': 5,
      'started_at': 1,
      'finished_at': 2,
    });

    await dao.upsert(owner);

    final matches = await db.query('matches');
    expect(matches, hasLength(1));
  });

  test('getAll lists players oldest first and filters guests', () async {
    await dao.upsertAll(<Player>[guest, owner]);

    expect(await dao.getAll(), <Player>[owner, guest]);
    expect(await dao.getAll(isGuest: true), <Player>[guest]);
    expect(await dao.getAll(isGuest: false), <Player>[owner]);
  });

  test('delete removes the player and reports whether it existed', () async {
    await dao.upsert(guest);

    expect(await dao.delete('guest-1'), isTrue);
    expect(await dao.delete('guest-1'), isFalse);
    expect(await dao.getAll(), isEmpty);
  });

  test('SQLite errors are thrown as Storage', () async {
    await appDatabase.close();

    expect(() => dao.upsert(owner), throwsA(isA<Storage>()));
  });
}
