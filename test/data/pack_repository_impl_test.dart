import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/local/app_database.dart';
import 'package:quiz_arena/data/local/daos/pack_question_dao.dart';
import 'package:quiz_arena/data/repositories/pack_repository_impl.dart';
import 'package:quiz_arena/domain/models/question_pack.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final _t0 = DateTime.utc(2026, 12, 15, 10);
final _t1 = DateTime.utc(2026, 12, 15, 11);

PackQuestion packQuestion(
  int n, {
  String packId = '',
  int position = 0,
  String? text,
  List<String>? options,
  int correctIndex = 1,
}) => PackQuestion(
  id: 'q$n',
  packId: packId,
  position: position,
  text: text ?? 'Question $n?',
  options: options ?? <String>['A$n', 'B$n', 'C$n', 'D$n'],
  correctIndex: correctIndex,
);

QuestionPack pack(
  String id, {
  String title = 'Capitals',
  int questions = 5,
  List<PackQuestion>? questionList,
  DateTime? updatedAt,
}) => QuestionPack(
  id: id,
  title: title,
  description: 'Cities of the world',
  authorUid: 'owner',
  createdAt: _t0,
  updatedAt: updatedAt ?? _t0,
  questions:
      questionList ??
      <PackQuestion>[
        for (var i = 0; i < questions; i++)
          packQuestion(i).copyWith(packId: id),
      ].map((q) => _withId(q, '$id-${q.id}')).toList(),
);

/// Question ids are unique across all packs.
PackQuestion _withId(PackQuestion q, String id) => PackQuestion(
  id: id,
  packId: q.packId,
  position: q.position,
  text: q.text,
  options: q.options,
  correctIndex: q.correctIndex,
);

void main() {
  sqfliteFfiInit();

  late AppDatabase appDatabase;
  late PackRepositoryImpl repository;

  setUp(() {
    appDatabase = AppDatabase(factory: databaseFactoryFfi);
    repository = PackRepositoryImpl(appDatabase, clock: () => _t1);
  });

  tearDown(() => appDatabase.close());

  group('create', () {
    test('stores the pack with its questions and returns it', () async {
      final saved = await repository.create(pack('p1'));

      expect(saved.id, 'p1');
      expect(saved.questions, hasLength(5));
      expect(saved.isPlayable, isTrue);
      expect(await repository.get('p1'), saved);
    });

    test('sets packId and positions and trims every text', () async {
      final saved = await repository.create(
        pack(
          'p1',
          title: '  Capitals  ',
          questionList: <PackQuestion>[
            packQuestion(
              7,
              position: 9,
              text: '  Capital of Egypt? ',
              options: const <String>[' Giza', 'Cairo ', ' Luxor ', 'Aswan'],
            ),
            packQuestion(3, position: 4),
          ],
        ),
      );

      expect(saved.title, 'Capitals');
      expect(saved.questions.map((q) => (q.id, q.packId, q.position)), [
        ('q7', 'p1', 0),
        ('q3', 'p1', 1),
      ]);
      expect(saved.questions.first.text, 'Capital of Egypt?');
      expect(saved.questions.first.options, <String>[
        'Giza',
        'Cairo',
        'Luxor',
        'Aswan',
      ]);
    });

    test(
      'a pack with fewer than 5 questions is saved but not playable',
      () async {
        final saved = await repository.create(pack('p1', questions: 2));

        expect(saved.questions, hasLength(2));
        expect(saved.isPlayable, isFalse);
      },
    );

    test('an invalid question throws Validation and stores nothing', () async {
      final invalid = pack(
        'p1',
        questionList: <PackQuestion>[
          packQuestion(0),
          packQuestion(
            1,
            options: const <String>['Yes', 'No', ' YES', 'Maybe'],
          ),
        ],
      );

      await expectLater(
        repository.create(invalid),
        throwsA(
          isA<Validation>().having(
            (e) => e.message,
            'message',
            'Question 2: Same as option A.',
          ),
        ),
      );
      expect(await repository.list(), isEmpty);
    });

    test('a missing title or no questions throws Validation', () async {
      await expectLater(
        repository.create(pack('p1', title: '   ')),
        throwsA(isA<Validation>()),
      );
      await expectLater(
        repository.create(pack('p2', questions: 0)),
        throwsA(isA<Validation>()),
      );
      expect(await repository.list(), isEmpty);
    });

    test('the same id twice throws Conflict', () async {
      await repository.create(pack('p1'));

      await expectLater(
        repository.create(pack('p1', title: 'Again')),
        throwsA(isA<Conflict>()),
      );
      expect((await repository.get('p1'))!.title, 'Capitals');
    });
  });

  group('update', () {
    test('replaces the title and every question, bumps updated_at', () async {
      await repository.create(pack('p1'));

      final edited = (await repository.get('p1'))!.copyWith(
        title: 'World capitals',
        questions: <PackQuestion>[
          packQuestion(9, text: 'New first?'),
          packQuestion(2),
        ],
      );
      final saved = await repository.update(edited);

      expect(saved.title, 'World capitals');
      expect(saved.createdAt, _t0);
      expect(saved.updatedAt, _t1);
      expect(saved.questions.map((q) => q.id), <String>['q9', 'q2']);
      expect(await repository.get('p1'), saved);
      expect(
        await PackQuestionDao(await appDatabase.database).countForPack('p1'),
        2,
      );
    });

    test('an invalid edit throws Validation and keeps the old pack', () async {
      final original = await repository.create(pack('p1'));

      await expectLater(
        repository.update(
          original.copyWith(
            questions: <PackQuestion>[packQuestion(0, text: ' ')],
          ),
        ),
        throwsA(isA<Validation>()),
      );
      expect(await repository.get('p1'), original);
    });

    test('an unknown pack throws NoResults', () async {
      await expectLater(
        repository.update(pack('ghost')),
        throwsA(isA<NoResults>()),
      );
      expect(await repository.get('ghost'), isNull);
    });
  });

  group('list, get and delete', () {
    test('list returns packs most recently updated first', () async {
      await repository.create(pack('old', updatedAt: _t0));
      await repository.create(
        pack('new', updatedAt: _t0.add(const Duration(minutes: 5))),
      );

      expect((await repository.list()).map((p) => p.id), <String>[
        'new',
        'old',
      ]);
    });

    test('get returns null for an unknown id', () async {
      expect(await repository.get('missing'), isNull);
    });

    test('delete removes the pack and its questions', () async {
      await repository.create(pack('p1'));
      await repository.create(pack('p2'));

      await repository.delete('p1');

      expect(await repository.get('p1'), isNull);
      expect((await repository.list()).map((p) => p.id), <String>['p2']);
      expect(
        await PackQuestionDao(await appDatabase.database).countForPack('p1'),
        0,
      );
    });

    test('deleting an unknown id is ignored', () async {
      await repository.delete('missing');
      expect(await repository.list(), isEmpty);
    });
  });

  test('share and import wait for C-13', () async {
    await repository.create(pack('p1'));

    await expectLater(repository.share('p1'), throwsA(isA<AppException>()));
    await expectLater(
      repository.importByCode('ABC234'),
      throwsA(isA<AppException>()),
    );
  });
}
