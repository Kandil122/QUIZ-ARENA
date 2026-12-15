import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/settings/settings_view_model.dart';
import 'core_routes.dart';
import 'data_routes.dart';
import 'game_routes.dart';
import 'route_names.dart';
import 'social_routes.dart';

GoRouter createAppRouter({
  required ValueChanged<Brightness> onToggleTheme,
  required SettingsViewModel settingsViewModel,
}) {
  return GoRouter(
    initialLocation: RouteNames.root,
    routes: <RouteBase>[
      ...coreRoutes(
        onToggleTheme: onToggleTheme,
        settingsViewModel: settingsViewModel,
      ),
      ...gameRoutes(
        onToggleTheme: onToggleTheme,
        settingsViewModel: settingsViewModel,
      ),
      ...dataRoutes(onToggleTheme: onToggleTheme),
      ...socialRoutes(
        onToggleTheme: onToggleTheme,
        settingsViewModel: settingsViewModel,
      ),
    ],
  );
}
