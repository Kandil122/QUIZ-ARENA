import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'core_routes.dart';
import 'route_names.dart';

List<GoRoute> dataRoutes({
  required ValueChanged<Brightness> onToggleTheme,
}) => <GoRoute>[
  GoRoute(
    path: RouteNames.packs,
    name: 'packs',
    builder: (context, state) => PlaceholderScreen(
      title: 'Question packs',
      onToggleTheme: onToggleTheme,
    ),
  ),
  GoRoute(
    path: RouteNames.packDetail,
    name: 'packDetail',
    builder: (context, state) => PlaceholderScreen(
      title:
          'Question pack ${state.pathParameters[RouteParamKeys.packId] ?? ''}',
      onToggleTheme: onToggleTheme,
    ),
  ),
];
