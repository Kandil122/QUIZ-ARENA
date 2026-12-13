import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/local/app_database.dart';
import 'package:quiz_arena/data/local/daos/pack_question_dao.dart';
import 'package:quiz_arena/data/local/daos/question_pack_dao.dart';
import 'package:quiz_arena/domain/models/question_pack.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final _t0 = DateTime.utc(2026, 12, 13, 10);

PackQuestion packQuestion(String packId, int position, {String? text}) =>
    PackQuestion(
      id: '$packId-q$position',
      packId: packId,
      position: position,
      text: text ?? 'Question $position?',
      options: const <String>['A', 'B', 'C', 'D'],
      correctIndex: position % 4,
    );

QuestionPack pack(
  String id, {
  int questions = 5,
  int updatedMinutes = 0,
  String? shareCode,
  bool isImported = false,
}) => QuestionPack(
  id: id,
  title: 'Pack $id',
  description: 'About $id',
  authorUid: 'owner',
  shareCode: shareCode,
  isImported: isImported,
  createdAt: _t0,
  updatedAt: _t0.add(Duration(minutes: updatedMinutes)),
  questions: <PackQuestion>[
    for (var i = 0; i < questions; i++) packQuestion(id, i),
  ],
);

void main() {
  sqfliteFfiInit();

  late AppDatabase appDatabase;
  late Database db;
  late QuestionPackDao packs;
  late PackQuestionDao questions;

  setUp(() async {
    appDatabase = AppDatabase(factory: databaseFactoryFfi);
    db = await appDatabase.database;
    packs = QuestionPackDao(db);
    questions = PackQuestionDao(db);
  });

  tearDown(() => appDatabase.close());

  group('QuestionPackDao', () {
    test(
      'insert then findById returns the pack with ordered questions',
      () async {
        final p = pack('p1', shareCode: 'ABC123', isImported: true);
        await packs.insert(p);

        final stored = await packs.findById('p1');
        expect(stored, p);
        expect(stored!.isPlayable, isTrue);
        expect(await packs.findById('missing'), isNull);
      },
    );

    test(
      'inserting the same id twice throws Conflict and keeps the first',
      () async {
        await packs.insert(pack('p1', questions: 2));

        expect(
          () => packs.insert(pack('p1', questions: 7)),
          throwsA(isA<Conflict>()),
        );
        expect(await questions.countForPack('p1'), 2);
      },
    );

    test('two packs cannot share a share code', () async {
      await packs.insert(pack('p1', shareCode: 'ABC123'));

      expect(
        () => packs.insert(pack('p2', shareCode: 'ABC123')),
        throwsA(isA<Conflict>()),
      );
      expect(await packs.findById('p2'), isNull);
    });

    test(
      'update replaces the row and all questions, keeps created_at',
      () async {
        await packs.insert(pack('p1', questions: 5));
        final edited = pack('p1', questions: 0, updatedMinutes: 9).copyWith(
          title: 'Renamed',
          questions: <PackQuestion>[
            packQuestion('p1', 3, text: 'Now first?'),
            packQuestion('p1', 0, text: 'Now second?'),
          ],
        );

        expect(await packs.update(edited), isTrue);

        final stored = (await packs.findById('p1'))!;
        expect(stored.title, 'Renamed');
        expect(stored.createdAt, _t0);
        expect(stored.updatedAt, _t0.add(const Duration(minutes: 9)));
        expect(
          stored.questions.map((q) => (q.position, q.text)),
          <(int, String)>[(0, 'Now first?'), (1, 'Now second?')],
        );
      },
    );

    test('update of an unknown pack returns false and saves nothing', () async {
      expect(await packs.update(pack('ghost')), isFalse);
      expect(await questions.countForPack('ghost'), 0);
    });

    test(
      'getAll lists packs newest update first with their questions',
      () async {
        await packs.insert(pack('old', questions: 1, updatedMinutes: 1));
        await packs.insert(pack('new', questions: 3, updatedMinutes: 20));
        await packs.insert(pack('empty', questions: 0, updatedMinutes: 5));

        final all = await packs.getAll();

        expect(all.map((p) => p.id), <String>['new', 'empty', 'old']);
        expect(all.map((p) => p.questions.length), <int>[3, 0, 1]);
        expect(all.first.questions.map((q) => q.position), <int>[0, 1, 2]);
      },
    );

    test('findByShareCode and setShareCode', () async {
      await packs.insert(pack('p1'));
      await packs.insert(pack('p2', shareCode: 'TAKEN1'));

      expect(await packs.findByShareCode('XYZ789'), isNull);
      expect(await packs.setShareCode('p1', 'XYZ789', updatedAt: _t0), isTrue);
      expect((await packs.findByShareCode('XYZ789'))!.id, 'p1');
      expect(
        await packs.setShareCode('ghost', 'NEW123', updatedAt: _t0),
        isFalse,
      );
      expect(
        () => packs.setShareCode('p1', 'TAKEN1', updatedAt: _t0),
        throwsA(isA<Conflict>()),
      );
    });

    test('deleting a pack deletes its questions (cascade)', () async {
      await packs.insert(pack('p1', questions: 5));
      await packs.insert(pack('p2', questions: 2));

      expect(await packs.delete('p1'), isTrue);

      expect(await questions.countForPack('p1'), 0);
      expect(await questions.countForPack('p2'), 2);
      expect(await packs.delete('p1'), isFalse);
    });

    test('deleting a pack keeps match history (pack_id set to null)', () async {
      await packs.insert(pack('p1'));
      await db.insert('players', <String, Object?>{
        'id': 'owner',
        'nickname': 'Moaz',
        'created_at': 1,
      });
      await db.insert('matches', <String, Object?>{
        'id': 'm1',
        'player_id': 'owner',
        'mode': 'pack',
        'pack_id': 'p1',
        'total_questions': 5,
        'started_at': 1,
        'finished_at': 2,
      });

      await packs.delete('p1');

      final rows = await db.query('matches');
      expect(rows.single['pack_id'], isNull);
    });
  });

  group('PackQuestionDao', () {
    test(
      'replaceForPack rewrites positions and pack ids in list order',
      () async {
        await packs.insert(pack('p1', questions: 0));

        await questions.replaceForPack('p1', <PackQuestion>[
          packQuestion('elsewhere', 7),
          packQuestion('elsewhere', 2),
        ]);

        final stored = await questions.getForPack('p1');
        expect(
          stored.map((q) => (q.packId, q.position, q.id)),
          <(String, int, String)>[
            ('p1', 0, 'elsewhere-q7'),
            ('p1', 1, 'elsewhere-q2'),
          ],
        );
      },
    );

    test('a failed replace leaves the old questions in place', () async {
      await packs.insert(pack('p1', questions: 3));

      // Two questions with the same id break the PRIMARY KEY.
      await expectLater(
        questions.replaceForPack('p1', <PackQuestion>[
          packQuestion('p1', 0),
          packQuestion('p1', 0),
        ]),
        throwsA(isA<Conflict>()),
      );

      expect(await questions.countForPack('p1'), 3);
    });

    test('questions for a pack that does not exist throw Storage', () async {
      expect(
        () => questions.replaceForPack('ghost', <PackQuestion>[
          packQuestion('ghost', 0),
        ]),
        throwsA(isA<Storage>()),
      );
    });

    test('getForPacks groups questions and includes empty packs', () async {
      await packs.insert(pack('a', questions: 2));
      await packs.insert(pack('b', questions: 0));

      final grouped = await questions.getForPacks(<String>['a', 'b']);

      expect(grouped['a']!.map((q) => q.position), <int>[0, 1]);
      expect(grouped['b'], isEmpty);
      expect(await questions.getForPacks(<String>[]), isEmpty);
    });
  });
}
