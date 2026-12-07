import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'core_routes.dart';
import 'route_names.dart';

List<GoRoute> socialRoutes({
  required ValueChanged<Brightness> onToggleTheme,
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
    builder: (context, state) => PlaceholderScreen(
      title: state.uri.queryParameters[RouteParamKeys.uid] == null
          ? 'Profile'
          : 'Profile ${state.uri.queryParameters[RouteParamKeys.uid]}',
      onToggleTheme: onToggleTheme,
    ),
  ),
];
