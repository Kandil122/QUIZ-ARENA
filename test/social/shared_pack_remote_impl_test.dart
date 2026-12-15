import 'dart:math';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/remote/firebase/firestore_paths.dart';
import 'package:quiz_arena/data/repositories/shared_pack_remote_impl.dart';
import 'package:quiz_arena/domain/models/question_copy.dart';
import 'package:quiz_arena/domain/models/shared_pack.dart';

/// Returns the given numbers in turn, so the generated codes are known.
class _ScriptedRandom implements Random {
  _ScriptedRandom(this._values);

  final List<int> _values;
  int _next = 0;

  @override
  int nextInt(int max) => _values[_next++ % _values.length] % max;

  @override
  bool nextBool() => false;

  @override
  double nextDouble() => 0;
}

void main() {
  const questions = <QuestionCopy>[
    QuestionCopy(
      id: 'p1',
      text: 'Who wrote the pack?',
      options: <String>['Adham', 'Sara', 'Omar', 'Mona'],
      correctIndex: 0,
    ),
    QuestionCopy(
      id: 'p2',
      text: 'Best season?',
      options: <String>['Winter', 'Spring', 'Summer', 'Autumn'],
      correctIndex: 3,
    ),
  ];

  late FakeFirebaseFirestore firestore;

  setUp(() => firestore = FakeFirebaseFirestore());

  Future<SharedPack> upload(SharedPackRemoteImpl remote) => remote.uploadPack(
    title: '  Family trivia ',
    description: 'Questions about us',
    authorUid: 'host',
    authorNickname: 'QuizMaster',
    questions: questions,
  );

  test('upload then download returns the same pack', () async {
    final remote = SharedPackRemoteImpl(firestore);

    final shared = await upload(remote);
    final downloaded = await remote.downloadPack(shared.shareCode);

    expect(shared.shareCode, hasLength(SharedPack.shareCodeLength));
    expect(SharedPackRemoteImpl.isValidCode(shared.shareCode), isTrue);
    expect(downloaded.shareCode, shared.shareCode);
    expect(downloaded.title, 'Family trivia');
    expect(downloaded.description, 'Questions about us');
    expect(downloaded.authorUid, 'host');
    expect(downloaded.authorNickname, 'QuizMaster');
    expect(downloaded.questions, questions);
  });

  test('the code is read case-insensitively and trimmed', () async {
    final remote = SharedPackRemoteImpl(firestore);
    final shared = await upload(remote);

    final downloaded = await remote.downloadPack(
      ' ${shared.shareCode.toLowerCase()} ',
    );

    expect(downloaded.questions, questions);
  });

  test('an unknown code gives a friendly error', () async {
    final remote = SharedPackRemoteImpl(firestore);

    await expectLater(
      remote.downloadPack('ABCDEF'),
      throwsA(
        isA<NoResults>().having(
          (e) => e.message,
          'message',
          'No pack with that code.',
        ),
      ),
    );
  });

  test('a code that cannot exist is not looked up', () async {
    final remote = SharedPackRemoteImpl(firestore);

    for (final code in <String>['', 'ABC', 'ABCDEFG', 'ABCDE0', 'AB/CDE']) {
      await expectLater(remote.downloadPack(code), throwsA(isA<NoResults>()));
    }
  });

  test('a taken code is skipped and a new one is used', () async {
    // The first code is all 'A' (index 0), the second all 'B' (index 1).
    final remote = SharedPackRemoteImpl(
      firestore,
      random: _ScriptedRandom(<int>[0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1]),
    );
    await firestore.doc(FirestorePaths.sharedPack('AAAAAA')).set(
      <String, Object?>{'shareCode': 'AAAAAA', 'title': 'Older pack'},
    );

    final shared = await upload(remote);

    expect(shared.shareCode, 'BBBBBB');
    final older = await firestore
        .doc(FirestorePaths.sharedPack('AAAAAA'))
        .get();
    expect(older.data()!['title'], 'Older pack');
  });

  test('the stored document matches docs/FIRESTORE.md', () async {
    final remote = SharedPackRemoteImpl(firestore);
    final shared = await upload(remote);

    final snap = await firestore
        .doc(FirestorePaths.sharedPack(shared.shareCode))
        .get();
    final data = snap.data()!;

    expect(data['shareCode'], shared.shareCode);
    expect(data['questionCount'], 2);
    expect(data['questions'], hasLength(2));
    expect(data['createdAt'], isNotNull);
  });

  test('a pack with no title or no questions is not shared', () async {
    final remote = SharedPackRemoteImpl(firestore);

    await expectLater(
      remote.uploadPack(
        title: ' ',
        description: '',
        authorUid: 'host',
        authorNickname: 'QuizMaster',
        questions: questions,
      ),
      throwsA(isA<Validation>()),
    );
    await expectLater(
      remote.uploadPack(
        title: 'Empty',
        description: '',
        authorUid: 'host',
        authorNickname: 'QuizMaster',
        questions: const <QuestionCopy>[],
      ),
      throwsA(isA<Validation>()),
    );
  });
}
