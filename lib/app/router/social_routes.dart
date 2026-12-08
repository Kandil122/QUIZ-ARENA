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
import '../../features/splash_auth/auth_view_model.dart';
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
    builder: (context, state) => AuthView(
      onSubmit: (form) => unawaited(_submitAuth(context, form)),
      onContinueAsGuest: () =>
          unawaited(_runAuth(context, (auth) => auth.signInAsGuest())),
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
      settings: ChangeNotifierProvider<SettingsViewModel>.value(
        value: settingsViewModel,
        child: const SettingsTab(),
      ),
      onSignOut: () => unawaited(_signOut(context)),
      onCreateAccount: () => context.push(RouteNames.auth),
    ),
  ),
];

/// Sends the auth form to the [AuthRepository]. D-07 (#55) moves this into
/// the auth view model with busy and inline error states.
Future<void> _submitAuth(BuildContext context, AuthFormData form) {
  switch (form.mode) {
    case AuthMode.login:
      return _runAuth(
        context,
        (auth) =>
            auth.signInWithEmail(email: form.email, password: form.password),
      );
    case AuthMode.register:
      return _runAuth(
        context,
        (auth) => auth.register(email: form.email, password: form.password),
      );
    case AuthMode.recover:
      return _runAuth(
        context,
        (auth) => auth.sendPasswordReset(form.email),
        thenGoHome: false,
        successMessage:
            'If that email has an account, a reset link is on '
            'its way.',
      );
  }
}

Future<void> _runAuth(
  BuildContext context,
  Future<Object?> Function(AuthRepository auth) action, {
  bool thenGoHome = true,
  String? successMessage,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action(context.read<AuthRepository>());
  } on AppException catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(error.message)));
    return;
  }
  if (successMessage != null) {
    messenger.showSnackBar(SnackBar(content: Text(successMessage)));
  }
  if (thenGoHome && context.mounted) context.go(RouteNames.home);
}

Future<void> _signOut(BuildContext context) async {
  await context.read<AuthRepository>().signOut();
  if (context.mounted) context.go(RouteNames.auth);
}
