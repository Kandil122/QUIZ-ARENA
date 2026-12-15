import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/repositories/challenge_repository.dart';
import '../../features/challenges/challenge_detail_view.dart';
import '../../features/challenges/challenge_detail_view_model.dart';
import '../../features/game_shared/results_link.dart';
import '../../features/leaderboard_profile/leaderboard_view.dart';
import '../../features/leaderboard_profile/profile_view.dart';
import '../../features/leaderboard_profile/profile_view_model.dart';
import '../../features/settings/settings_tab.dart';
import '../../features/settings/settings_view_model.dart';
import '../../features/splash_auth/auth_view.dart';
import '../../features/splash_auth/splash_view.dart';
import '../../services/notifications/notification_service.dart';
import '../session/player_session.dart';
import 'route_names.dart';

/// Owner: Member D. Splash, authentication, leaderboard and profile.
List<GoRoute> socialRoutes({
  required ValueChanged<Brightness> onToggleTheme,
  required SettingsViewModel settingsViewModel,
}) => <GoRoute>[
  GoRoute(
    path: RouteNames.root,
    name: 'root',
    builder: (context, state) => SplashView(
      // Signed-in players go straight home; everyone else picks how to
      // sign in.
      onAnimationCompleted: () {
        final session = context.read<PlayerSession>();
        void leave() {
          if (!context.mounted) return;
          // The repository is read at navigation time. A test can place
          // another AuthRepository above the session's copy.
          final signedIn = context.read<AuthRepository>().currentUser != null;
          context.go(signedIn ? RouteNames.home : RouteNames.auth);
          if (signedIn) _openPendingNotification(context);
        }

        if (session.isReady) {
          leave();
          return;
        }
        late final void Function() listener;
        listener = () {
          if (!session.isReady) return;
          session.removeListener(listener);
          leave();
        };
        session.addListener(listener);
      },
    ),
  ),
  GoRoute(
    path: RouteNames.auth,
    name: 'auth',
    builder: (context, state) => AuthView(
      onSignedIn: () {
        context.go(RouteNames.home);
        _openPendingNotification(context);
      },
    ),
  ),
  GoRoute(
    path: RouteNames.leaderboard,
    name: 'leaderboard',
    builder: (context, state) => const LeaderboardView(),
  ),
  GoRoute(
    path: RouteNames.profile,
    name: 'profile',
    builder: (context, state) => ProfileView(
      uid: state.uri.queryParameters[RouteParamKeys.uid],
      initialTab:
          state.uri.queryParameters[RouteParamKeys.tab] ==
              ProfileTab.challenges.name
          ? ProfileTab.challenges
          : ProfileTab.stats,
      settings: ChangeNotifierProvider<SettingsViewModel>.value(
        value: settingsViewModel,
        child: const SettingsTab(),
      ),
      onOpenMatch: (match) => context.push(resultsLocation(match.id)),
      onOpenChallenge: (challenge) =>
          context.push(RouteNames.challengeDetailPath(challenge.challengeId)),
      onSignOut: () => unawaited(_signOut(context)),
      onCreateAccount: () => context.push(RouteNames.auth),
    ),
  ),
  GoRoute(
    path: RouteNames.challengeDetail,
    name: 'challengeDetail',
    builder: (context, state) => _ChallengeDetailRoute(
      challengeId: state.pathParameters[RouteParamKeys.challengeId] ?? '',
    ),
  ),
];

/// Owns the detail view model, so it is created once per challenge.
class _ChallengeDetailRoute extends StatefulWidget {
  const _ChallengeDetailRoute({required this.challengeId});

  final String challengeId;

  @override
  State<_ChallengeDetailRoute> createState() => _ChallengeDetailRouteState();
}

class _ChallengeDetailRouteState extends State<_ChallengeDetailRoute> {
  late final ChallengeDetailViewModel _viewModel = ChallengeDetailViewModel(
    challengeId: widget.challengeId,
    viewerUid: context.read<AuthRepository>().currentUser?.uid ?? '',
    challenges: context.read<ChallengeRepository>(),
  )..load();

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ChallengeDetailView(
    viewModel: _viewModel,
    onPlay: (challenge) async {
      await context.push(RouteNames.challengePath(challenge.challengeId));
      // The friend may have just finished it.
      if (mounted) await _viewModel.load();
    },
  );
}

/// D-15: a notification tapped before the player was past splash or
/// sign-in opens its screen on top of Home.
void _openPendingNotification(BuildContext context) {
  final route = context.read<NotificationService?>()?.takePendingRoute();
  if (route != null) unawaited(GoRouter.of(context).push<void>(route));
}

Future<void> _signOut(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await context.read<AuthRepository>().signOut();
  } on AppException catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(error.message)));
    return;
  }
  if (context.mounted) context.go(RouteNames.auth);
}
