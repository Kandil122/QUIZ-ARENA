import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/di/provider_bindings.dart';
import 'package:quiz_arena/app/di/social_providers.dart';
import 'package:quiz_arena/app/session/player_session.dart';
import 'package:quiz_arena/domain/repositories/auth_repository.dart';
import 'package:quiz_arena/domain/repositories/challenge_repository.dart';
import 'package:quiz_arena/domain/repositories/leaderboard_repository.dart';
import 'package:quiz_arena/domain/repositories/profile_repository.dart';
import 'package:quiz_arena/domain/repositories/shared_pack_remote.dart';
import 'package:quiz_arena/services/notifications/challenge_notifier.dart';
import 'package:quiz_arena/services/notifications/notification_service.dart';
import 'package:quiz_arena/services/notifications/reminder_scheduler.dart';

void main() {
  testWidgets('fake social providers expose the 5 social contracts', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      MultiProvider(
        providers: socialProviders(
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

    expect(context.read<AuthRepository>().currentUser, isNull);
    expect(context.read<ChallengeRepository>(), isNotNull);
    expect(context.read<SharedPackRemote>(), isNotNull);

    // The sample players are on the leaderboard and have profiles.
    // Streams are read in runAsync: cancelling a stream subscription inside
    // a widget test's fake clock never completes.
    final board = context.read<LeaderboardRepository>();
    final top = (await tester.runAsync(() => board.watchGlobal().first))!;
    expect(top, isNotEmpty);
    final profile = await context.read<ProfileRepository>().getProfile(
      top.first.uid,
    );
    expect(profile!.totalPoints, top.first.points);

    await tester.pumpWidget(const SizedBox());
  });

  test('real mode provides the Firebase repositories, and no fakes', () {
    final providers = socialProviders(
      useFakes: false,
      bindings: const ProviderBindings.empty(),
    );
    expect(providers, hasLength(9));
    expect(providers[0], isA<Provider<AuthRepository>>());
    expect(providers[1], isA<Provider<ProfileRepository>>());
    expect(providers[2], isA<Provider<LeaderboardRepository>>());
    expect(providers[3], isA<Provider<ChallengeRepository>>());
    expect(providers[4], isA<Provider<SharedPackRemote>>());
    expect(providers[5], isA<ChangeNotifierProvider<PlayerSession>>());
    expect(providers[6], isA<ChangeNotifierProvider<NotificationService>>());
    expect(providers[7], isA<Provider<ChallengeNotifier>>());
    expect(providers[8], isA<Provider<ReminderScheduler>>());
  });
}
