import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../features/leaderboard_profile/leaderboard_view.dart';
import '../../features/leaderboard_profile/profile_view.dart';
import '../../features/settings/settings_tab.dart';
import '../../features/settings/settings_view_model.dart';
import '../../features/splash_auth/auth_view.dart';
import '../../features/splash_auth/splash_view.dart';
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
      onAnimationCompleted: () => context.go(
        context.read<AuthRepository>().currentUser == null
            ? RouteNames.auth
            : RouteNames.home,
      ),
    ),
  ),
  GoRoute(
    path: RouteNames.auth,
    name: 'auth',
    builder: (context, state) =>
        AuthView(onSignedIn: () => context.go(RouteNames.home)),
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
      settings: ChangeNotifierProvider<SettingsViewModel>.value(
        value: settingsViewModel,
        child: const SettingsTab(),
      ),
      onSignOut: () => unawaited(_signOut(context)),
      onCreateAccount: () => context.push(RouteNames.auth),
    ),
  ),
];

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
