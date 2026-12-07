import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/di/data_providers.dart';
import 'package:quiz_arena/app/di/provider_bindings.dart';
import 'package:quiz_arena/data/repositories/fake_local_data.dart';
import 'package:quiz_arena/domain/repositories/match_repository.dart';
import 'package:quiz_arena/domain/repositories/pack_repository.dart';
import 'package:quiz_arena/domain/repositories/pending_score_queue.dart';
import 'package:quiz_arena/domain/repositories/question_cache_dao.dart';

void main() {
  testWidgets('fake data providers expose the 4 local data contracts', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      MultiProvider(
        providers: dataProviders(
          useFakes: true,
          bindings: const ProviderBindings.empty(),
        ),
        child: Builder(
          builder: (ctx) {
            context = ctx;
            return const SizedBox();
          },
        ),
      ),
    );

    final matches = context.read<MatchRepository>();
    final queue = context.read<PendingScoreQueue>();
    expect(context.read<QuestionCacheDao>(), isNotNull);
    expect(context.read<PackRepository>(), isNotNull);

    expect(await matches.getHistory(fakeLocalPlayerId), hasLength(4));
    expect(await queue.pending(), hasLength(1));

    await tester.pumpWidget(const SizedBox());
  });

  test('real mode adds no fakes', () {
    expect(
      dataProviders(useFakes: false, bindings: const ProviderBindings.empty()),
      isEmpty,
    );
  });
}
