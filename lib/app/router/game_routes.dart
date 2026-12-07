import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'core_routes.dart';
import 'route_names.dart';

List<GoRoute> gameRoutes({
  required ValueChanged<Brightness> onToggleTheme,
}) => <GoRoute>[
  GoRoute(
    path: RouteNames.gameSetup,
    name: 'gameSetup',
    builder: (context, state) =>
        PlaceholderScreen(title: 'Game setup', onToggleTheme: onToggleTheme),
  ),
  GoRoute(
    path: RouteNames.question,
    name: 'question',
    builder: (context, state) =>
        PlaceholderScreen(title: 'Question', onToggleTheme: onToggleTheme),
  ),
  GoRoute(
    path: RouteNames.results,
    name: 'results',
    builder: (context, state) =>
        PlaceholderScreen(title: 'Results', onToggleTheme: onToggleTheme),
  ),
  GoRoute(
    path: RouteNames.dailyChallenge,
    name: 'dailyChallenge',
    builder: (context, state) => PlaceholderScreen(
      title: 'Daily challenge',
      onToggleTheme: onToggleTheme,
    ),
  ),
  GoRoute(
    path: RouteNames.challenge,
    name: 'challenge',
    builder: (context, state) => PlaceholderScreen(
      title:
          'Challenge ${state.pathParameters[RouteParamKeys.challengeId] ?? ''}',
      onToggleTheme: onToggleTheme,
    ),
  ),
];
