import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/profile/profile_screen.dart';
import '../../features/settings/settings_view_model.dart';
import 'core_routes.dart';
import 'route_names.dart';

List<GoRoute> socialRoutes({
  required ValueChanged<Brightness> onToggleTheme,
  required SettingsViewModel settingsViewModel,
}) => <GoRoute>[
  GoRoute(
    path: RouteNames.leaderboard,
    name: 'leaderboard',
    builder: (context, state) =>
        PlaceholderScreen(title: 'Leaderboard', onToggleTheme: onToggleTheme),
  ),
  GoRoute(
    path: RouteNames.profile,
    name: 'profile',
    builder: (context, state) => ProfileScreen(
      userId: state.uri.queryParameters[RouteParamKeys.uid],
      settingsViewModel: settingsViewModel,
    ),
  ),
];
