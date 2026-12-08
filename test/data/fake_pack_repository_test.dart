import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/repositories/fake_local_data.dart';
import 'package:quiz_arena/data/repositories/fake_pack_repository.dart';
import 'package:quiz_arena/domain/models/question_pack.dart';

void main() {
  final now = DateTime.utc(2026, 12, 7, 12);
  late FakePackRepository repository;

  setUp(() {
    repository = FakePackRepository(random: Random(7), clock: () => now);
  });

  QuestionPack newPack(String id) => QuestionPack(
    id: id,
    title: 'New pack',
    authorUid: fakeLocalPlayerId,
    createdAt: now,
    updatedAt: now,
    questions: [
      for (var i = 0; i < 3; i++)
        PackQuestion(
          id: '$id-$i',
          packId: 'wrong',
          position: 9 - i,
          text: 'Q$i',
          options: const ['A', 'B', 'C', 'D'],
          correctIndex: i,
        ),
    ],
  );

  test('starts with one own and one imported pack, newest first', () async {
    final packs = await repository.list();
    expect(packs.map((p) => p.title), ['World Capitals', 'Quick Maths']);
    expect(packs.map((p) => p.isImported), [true, false]);
    expect(packs.every((p) => p.isPlayable), isTrue);
  });

  test('create fixes question pack ids and positions', () async {
    final created = await repository.create(newPack('p-1'));

    expect(created.questions.map((q) => q.packId).toSet(), {'p-1'});
    expect(created.questions.map((q) => q.position), [0, 1, 2]);
    expect(await repository.get('p-1'), created);
    expect(() => repository.create(newPack('p-1')), throwsA(isA<Conflict>()));
  });

  test('update replaces the pack and bumps updatedAt', () async {
    await repository.create(
      newPack('p-2').copyWith(updatedAt: DateTime.utc(2026)),
    );
    final pack = (await repository.get('p-2'))!;

    final updated = await repository.update(
      pack.copyWith(
        title: 'Renamed',
        questions: pack.questions.take(1).toList(),
      ),
    );

    expect(updated.title, 'Renamed');
    expect(updated.questions, hasLength(1));
    expect(updated.updatedAt, now);
    expect((await repository.list()).first.id, 'p-2');
    expect(
      () => repository.update(newPack('missing')),
      throwsA(isA<NoResults>()),
    );
  });

  test('delete removes the pack', () async {
    await repository.delete('fake-pack-1');
    await repository.delete('unknown');

    expect((await repository.list()).map((p) => p.id), [
      'fake-imported-pack-1',
    ]);
  });

  test('share returns a valid code that another user can import', () async {
    final code = await repository.share('fake-pack-1');

    expect(code, hasLength(FakePackRepository.codeLength));
    expect(
      code.split('').every(FakePackRepository.codeAlphabet.contains),
      isTrue,
    );
    expect((await repository.get('fake-pack-1'))!.shareCode, code);

    final imported = await repository.importByCode(code.toLowerCase());
    expect(imported.isImported, isTrue);
    expect(imported.title, 'Quick Maths');
    expect(imported.id, isNot('fake-pack-1'));
    expect(imported.questions.first.packId, imported.id);
  });

  test('import by the sample code works once, unknown codes fail', () async {
    final first = await repository.importByCode(' $fakeSharedPackCode ');
    final again = await repository.importByCode(fakeSharedPackCode);

    expect(first.title, 'Nature Basics');
    expect(again.id, first.id, reason: 'no duplicate import');
    expect(await repository.list(), hasLength(3));
    expect(() => repository.importByCode('NOPE42'), throwsA(isA<NoResults>()));
  });

  test('sharing an unknown pack fails', () {
    expect(() => repository.share('missing'), throwsA(isA<NoResults>()));
  });
}
