import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/local/app_database.dart';
import 'package:quiz_arena/data/local/daos/pack_question_dao.dart';
import 'package:quiz_arena/data/repositories/fake_shared_pack_remote.dart';
import 'package:quiz_arena/data/repositories/pack_repository_impl.dart';
import 'package:quiz_arena/domain/models/question_copy.dart';
import 'package:quiz_arena/domain/models/question_pack.dart';
import 'package:quiz_arena/domain/models/shared_pack.dart';
import 'package:quiz_arena/domain/repositories/shared_pack_remote.dart';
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

  group('share and import (C-13)', () {
    const author = PackAuthor(uid: 'owner', nickname: 'Quizzer');
    late FakeSharedPackRemote remote;
    late PackRepositoryImpl sharer;

    setUp(() {
      remote = FakeSharedPackRemote(clock: () => _t1);
      sharer = PackRepositoryImpl(
        appDatabase,
        sharedPacks: remote,
        currentAuthor: () async => author,
        clock: () => _t1,
      );
    });

    test('without a remote both throw Server', () async {
      await repository.create(pack('p1'));

      await expectLater(repository.share('p1'), throwsA(isA<Server>()));
      await expectLater(
        repository.importByCode('ABC234'),
        throwsA(isA<Server>()),
      );
    });

    test('share uploads the pack and saves the code locally', () async {
      await sharer.create(pack('p1'));

      final code = await sharer.share('p1');

      expect(PackRepositoryImpl.isShareCode(code), isTrue);
      final local = (await sharer.get('p1'))!;
      expect(local.shareCode, code);
      expect(local.updatedAt, _t1);

      final shared = await remote.downloadPack(code);
      expect(shared.title, 'Capitals');
      expect(shared.description, 'Cities of the world');
      expect(shared.authorUid, 'owner');
      expect(shared.authorNickname, 'Quizzer');
      expect(shared.questions.map((q) => q.text), <String>[
        for (var i = 0; i < 5; i++) 'Question $i?',
      ]);
      expect(shared.questions.first.options, <String>['A0', 'B0', 'C0', 'D0']);
      expect(shared.questions.first.correctIndex, 1);
      expect(shared.questions.first.categoryId, isNull);
      expect(shared.questions.first.difficulty, isNull);
    });

    test('sharing again uploads a new snapshot with a new code', () async {
      await sharer.create(pack('p1'));

      final first = await sharer.share('p1');
      final second = await sharer.share('p1');

      expect(second, isNot(first));
      expect((await sharer.get('p1'))!.shareCode, second);
      expect((await remote.downloadPack(first)).title, 'Capitals');
    });

    test('a pack that cannot be played is not shared', () async {
      await sharer.create(pack('p1', questions: 3));

      await expectLater(sharer.share('p1'), throwsA(isA<Validation>()));
      expect((await sharer.get('p1'))!.shareCode, isNull);
    });

    test('an unknown pack throws NoResults', () async {
      await expectLater(sharer.share('missing'), throwsA(isA<NoResults>()));
    });

    test('a guest gets the Auth error and nothing is uploaded', () async {
      final guestRepo = PackRepositoryImpl(
        appDatabase,
        sharedPacks: remote,
        currentAuthor: () async => throw const Auth('Sign in to share.'),
      );
      await guestRepo.create(pack('p1'));

      await expectLater(guestRepo.share('p1'), throwsA(isA<Auth>()));
      expect((await guestRepo.get('p1'))!.shareCode, isNull);
    });

    test('a shared code imports the same pack on another device', () async {
      await sharer.create(pack('p1'));
      final code = await sharer.share('p1');

      final otherDatabase = _otherDevice();
      final friend = PackRepositoryImpl(
        otherDatabase,
        sharedPacks: remote,
        currentAuthor: () async => author,
        clock: () => _t1,
      );

      final imported = await friend.importByCode(' ${code.toLowerCase()} ');
      final original = (await sharer.get('p1'))!;

      expect(imported.id, isNot('p1'));
      expect(imported.isImported, isTrue);
      expect(imported.shareCode, code);
      expect(imported.authorUid, 'owner');
      expect(imported.title, original.title);
      expect(imported.description, original.description);
      expect(
        imported.questions.map((q) => q.text),
        original.questions.map((q) => q.text),
      );
      expect(
        imported.questions.map((q) => q.options),
        original.questions.map((q) => q.options),
      );
      expect(
        imported.questions.map((q) => q.correctIndex),
        original.questions.map((q) => q.correctIndex),
      );
      expect(imported.questions.map((q) => q.position), <int>[0, 1, 2, 3, 4]);
      expect(imported.questions.every((q) => q.packId == imported.id), isTrue);
      expect(await friend.get(imported.id), imported);
    });

    test('an imported pack plays offline', () async {
      await sharer.create(pack('p1'));
      final code = await sharer.share('p1');

      final otherDatabase = _otherDevice();
      final online = PackRepositoryImpl(otherDatabase, sharedPacks: remote);
      final imported = await online.importByCode(code);

      // Same device, now with no network: everything comes from SQLite.
      final offline = PackRepositoryImpl(
        otherDatabase,
        sharedPacks: _OfflineRemote(),
      );
      final stored = (await offline.get(imported.id))!;
      expect(stored.isPlayable, isTrue);
      expect(stored.toQuestions(), hasLength(5));
      expect((await offline.list()).single.id, imported.id);
      // Importing the same code again needs no download either.
      expect((await offline.importByCode(code)).id, imported.id);
    });

    test(
      'sharing an imported pack returns its code without uploading',
      () async {
        final uploader = PackRepositoryImpl(appDatabase, sharedPacks: remote);
        await sharer.create(pack('p1'));
        final code = await sharer.share('p1');
        await sharer.delete('p1');
        final imported = await uploader.importByCode(code);

        final failing = PackRepositoryImpl(
          appDatabase,
          sharedPacks: _OfflineRemote(),
          currentAuthor: () async => author,
        );
        expect(await failing.share(imported.id), code);
      },
    );

    test('importing a code from this device returns the local pack', () async {
      await sharer.create(pack('p1'));
      final code = await sharer.share('p1');

      final again = await sharer.importByCode(code);

      expect(again.id, 'p1');
      expect(await sharer.list(), hasLength(1));
    });

    test('unknown and malformed codes throw NoResults', () async {
      await expectLater(
        sharer.importByCode('ABC234'),
        throwsA(isA<NoResults>()),
      );
      // 0, O, 1 and I are never used, so these are not looked up at all.
      await expectLater(
        PackRepositoryImpl(
          appDatabase,
          sharedPacks: _OfflineRemote(),
        ).importByCode('AB0O1I'),
        throwsA(isA<NoResults>()),
      );
      await expectLater(sharer.importByCode('ABC'), throwsA(isA<NoResults>()));
    });

    test('a damaged shared pack is not saved', () async {
      final code = (await remote.uploadPack(
        title: '   ',
        description: '',
        authorUid: 'x',
        authorNickname: 'X',
        questions: const <QuestionCopy>[
          QuestionCopy(
            id: 'q',
            text: 'Q?',
            options: <String>['a', 'b', 'c', 'd'],
            correctIndex: 0,
          ),
        ],
      )).shareCode;

      await expectLater(sharer.importByCode(code), throwsA(isA<Validation>()));
      expect(await sharer.list(), isEmpty);
    });
  });
}

/// A second phone: its own database file, so it shares nothing with the
/// default in-memory database.
AppDatabase _otherDevice() {
  final dir = Directory.systemTemp.createTempSync('quiz_arena_friend_');
  final database = AppDatabase(
    factory: databaseFactoryFfi,
    path: '${dir.path}/friend.db',
  );
  addTearDown(() async {
    await database.close();
    dir.deleteSync(recursive: true);
  });
  return database;
}

/// A remote that is never reachable, like a phone in airplane mode.
class _OfflineRemote implements SharedPackRemote {
  @override
  Future<SharedPack> downloadPack(String shareCode) =>
      Future<SharedPack>.error(const Network());

  @override
  Future<SharedPack> uploadPack({
    required String title,
    required String description,
    required String authorUid,
    required String authorNickname,
    required List<QuestionCopy> questions,
  }) => Future<SharedPack>.error(const Network());
}
