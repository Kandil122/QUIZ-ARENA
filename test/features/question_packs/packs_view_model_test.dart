import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/errors/app_exception.dart';
import 'package:quiz_arena/data/repositories/fake_pack_repository.dart';
import 'package:quiz_arena/domain/models/question_pack.dart';
import 'package:quiz_arena/features/question_packs/packs_view_model.dart';

class _BrokenPackRepository extends FakePackRepository {
  @override
  Future<List<QuestionPack>> list() async => throw StateError('disk error');

  @override
  Future<void> delete(String id) async => throw StateError('disk error');
}

void main() {
  late PacksViewModel viewModel;

  setUp(() {
    viewModel = PacksViewModel(
      repository: FakePackRepository(random: Random(3)),
    );
  });

  tearDown(() => viewModel.dispose());

  test('starts loading, then shows every pack', () async {
    expect(viewModel.status, PacksStatus.loading);

    await viewModel.load();

    expect(viewModel.status, PacksStatus.ready);
    expect(viewModel.visiblePacks.map((p) => p.title), [
      'World Capitals',
      'Quick Maths',
    ]);
  });

  test('filters mine and imported packs', () async {
    await viewModel.load();

    viewModel.setFilter(PacksFilter.mine);
    expect(viewModel.visiblePacks.single.title, 'Quick Maths');

    viewModel.setFilter(PacksFilter.imported);
    expect(viewModel.visiblePacks.single.title, 'World Capitals');
    expect(viewModel.allPacks, hasLength(2));
  });

  test('selectedPack defaults to the first visible pack', () async {
    await viewModel.load();
    expect(viewModel.selectedPack?.title, 'World Capitals');

    viewModel.select('fake-pack-1');
    expect(viewModel.selectedPack?.title, 'Quick Maths');

    viewModel.setFilter(PacksFilter.imported);
    expect(
      viewModel.selectedPack?.title,
      'World Capitals',
      reason: 'the selected pack is hidden by the filter',
    );
  });

  test('load can select a pack by id', () async {
    await viewModel.load(selectId: 'fake-pack-1');

    expect(viewModel.selectedPackId, 'fake-pack-1');
    expect(viewModel.packById('fake-pack-1')?.title, 'Quick Maths');
    expect(viewModel.packById('missing'), isNull);
  });

  test('delete removes the pack and clears the selection', () async {
    await viewModel.load(selectId: 'fake-pack-1');

    await viewModel.delete('fake-pack-1');

    expect(viewModel.allPacks.map((p) => p.id), ['fake-imported-pack-1']);
    expect(viewModel.selectedPackId, isNull);
  });

  test('share returns the code and shows it on the pack', () async {
    await viewModel.load();

    final code = await viewModel.share('fake-pack-1');

    expect(code, hasLength(6));
    expect(viewModel.packById('fake-pack-1')?.shareCode, code);
  });

  test('a failing repository shows a friendly error', () async {
    final broken = PacksViewModel(repository: _BrokenPackRepository());
    addTearDown(broken.dispose);

    await broken.load();

    expect(broken.status, PacksStatus.error);
    expect(broken.errorMessage, const Storage().message);
    await expectLater(broken.delete('fake-pack-1'), throwsA(isA<Storage>()));
  });
}
