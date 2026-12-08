import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../data/repositories/fake_auth_repository.dart';
import '../../data/repositories/fake_challenge_repository.dart';
import '../../data/repositories/fake_leaderboard_repository.dart';
import '../../data/repositories/fake_shared_pack_remote.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/repositories/challenge_repository.dart';
import '../../domain/repositories/leaderboard_repository.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../domain/repositories/shared_pack_remote.dart';
import 'provider_bindings.dart';

/// Owner: Member D. In-memory fakes for the social area; the Firebase
/// versions are added in D-07 to D-14 and switched on in A-13.
List<SingleChildWidget> _socialFakes() => <SingleChildWidget>[
  Provider<AuthRepository>(
    create: (_) => FakeAuthRepository.withSampleAccount(),
    dispose: (_, auth) => (auth as FakeAuthRepository).dispose(),
  ),
  Provider<LeaderboardRepository>(
    create: (_) => FakeLeaderboardRepository.withSampleData(),
    dispose: (_, board) => (board as FakeLeaderboardRepository).dispose(),
  ),
  // Profiles share their data with the leaderboard, so a score submitted
  // in the fake also shows up in the player's profile stats.
  ProxyProvider<LeaderboardRepository, ProfileRepository>(
    update: (_, board, previous) =>
        previous ?? (board as FakeLeaderboardRepository).profiles,
  ),
  Provider<ChallengeRepository>(
    create: (_) => FakeChallengeRepository.withSampleData(),
    dispose: (_, challenges) =>
        (challenges as FakeChallengeRepository).dispose(),
  ),
  Provider<SharedPackRemote>(create: (_) => FakeSharedPackRemote()),
];

List<SingleChildWidget> socialProviders({
  required bool useFakes,
  required ProviderBindings bindings,
}) => <SingleChildWidget>[
  if (useFakes) ..._socialFakes(),
  ...bindings.select(useFakes: useFakes),
];
