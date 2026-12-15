import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../data/repositories/auth_repository_impl.dart';
import '../../data/repositories/challenge_repository_impl.dart';
import '../../data/repositories/fake_auth_repository.dart';
import '../../data/repositories/fake_challenge_repository.dart';
import '../../data/repositories/fake_leaderboard_repository.dart';
import '../../data/repositories/fake_shared_pack_remote.dart';
import '../../data/repositories/leaderboard_repository_impl.dart';
import '../../data/repositories/profile_repository_impl.dart';
import '../../data/repositories/shared_pack_remote_impl.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/repositories/challenge_repository.dart';
import '../../domain/repositories/leaderboard_repository.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../domain/repositories/shared_pack_remote.dart';
import '../../services/notifications/challenge_notifier.dart';
import '../../services/notifications/fake_notification_gateway.dart';
import '../../services/notifications/flutter_notification_gateway.dart';
import '../../services/notifications/notification_service.dart';
import '../../services/notifications/reminder_scheduler.dart';
import '../../services/notifications/seen_challenges_store.dart';
import '../../services/notifications/streak_store.dart';
import '../session/player_session.dart';
import 'provider_bindings.dart';

/// Owner: Member D. In-memory fakes for the social area.
List<SingleChildWidget> _socialFakes() => <SingleChildWidget>[
  Provider<AuthRepository>(
    create: (_) => FakeAuthRepository.withSampleAccount(),
    dispose: (_, auth) => (auth as FakeAuthRepository).dispose(),
  ),
  ChangeNotifierProvider<PlayerSession>(
    create: (context) => PlayerSession(context.read<AuthRepository>()),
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
  ChangeNotifierProvider<NotificationService>(
    create: (_) => NotificationService(FakeNotificationGateway()),
  ),
  Provider<ChallengeNotifier>(
    create: (context) => ChallengeNotifier(
      challenges: context.read<ChallengeRepository>(),
      notifications: context.read<NotificationService>(),
      store: InMemorySeenChallengesStore(),
    ),
    dispose: (_, notifier) => unawaited(notifier.stop()),
  ),
  Provider<ReminderScheduler>(
    create: (context) => ReminderScheduler(
      notifications: context.read<NotificationService>(),
      store: InMemoryStreakStore(),
      profiles: context.read<ProfileRepository>(),
    ),
  ),
];

/// The Firebase versions, added one by one in D-07 to D-14 and switched on
/// in A-13.
List<SingleChildWidget> _socialReal() => <SingleChildWidget>[
  Provider<AuthRepository>(
    create: (_) => AuthRepositoryImpl(FirebaseAuth.instance),
  ),
  Provider<ProfileRepository>(
    create: (_) => ProfileRepositoryImpl(FirebaseFirestore.instance),
  ),
  Provider<LeaderboardRepository>(
    create: (_) => LeaderboardRepositoryImpl(FirebaseFirestore.instance),
  ),
  Provider<ChallengeRepository>(
    create: (_) => ChallengeRepositoryImpl(FirebaseFirestore.instance),
  ),
  Provider<SharedPackRemote>(
    create: (_) => SharedPackRemoteImpl(FirebaseFirestore.instance),
  ),
  ChangeNotifierProvider<PlayerSession>(
    create: (context) => PlayerSession(context.read<AuthRepository>()),
  ),
  ChangeNotifierProvider<NotificationService>(
    create: (_) => NotificationService(FlutterNotificationGateway()),
  ),
  Provider<ChallengeNotifier>(
    create: (context) => ChallengeNotifier(
      challenges: context.read<ChallengeRepository>(),
      notifications: context.read<NotificationService>(),
      store: SharedPreferencesSeenChallengesStore(),
    ),
    dispose: (_, notifier) => unawaited(notifier.stop()),
  ),
  Provider<ReminderScheduler>(
    create: (context) => ReminderScheduler(
      notifications: context.read<NotificationService>(),
      store: SharedPreferencesStreakStore(),
      profiles: context.read<ProfileRepository>(),
    ),
  ),
];

List<SingleChildWidget> socialProviders({
  required bool useFakes,
  required ProviderBindings bindings,
}) => <SingleChildWidget>[
  ...useFakes ? _socialFakes() : _socialReal(),
  ...bindings.select(useFakes: useFakes),
];
