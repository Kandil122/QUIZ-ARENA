import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'core_routes.dart';
import 'data_routes.dart';
import 'game_routes.dart';
import 'route_names.dart';
import 'social_routes.dart';

GoRouter createAppRouter({required ValueChanged<Brightness> onToggleTheme}) {
  return GoRouter(
    initialLocation: RouteNames.splash,
    routes: <RouteBase>[
      ...coreRoutes(onToggleTheme: onToggleTheme),
      ...gameRoutes(onToggleTheme: onToggleTheme),
      ...dataRoutes(onToggleTheme: onToggleTheme),
      ...socialRoutes(onToggleTheme: onToggleTheme),
    ],
  );
}
