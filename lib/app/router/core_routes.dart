import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'route_names.dart';

List<GoRoute> coreRoutes({required ValueChanged<Brightness> onToggleTheme}) =>
    <GoRoute>[
      GoRoute(
        path: RouteNames.splash,
        name: 'splash',
        builder: (context, state) =>
            PlaceholderScreen(title: 'Splash', onToggleTheme: onToggleTheme),
      ),
      GoRoute(
        path: RouteNames.auth,
        name: 'auth',
        builder: (context, state) => PlaceholderScreen(
          title: 'Authentication',
          onToggleTheme: onToggleTheme,
        ),
      ),
      GoRoute(
        path: RouteNames.home,
        name: 'home',
        builder: (context, state) =>
            PlaceholderScreen(title: 'Home', onToggleTheme: onToggleTheme),
      ),
      GoRoute(
        path: RouteNames.settings,
        name: 'settings',
        builder: (context, state) =>
            PlaceholderScreen(title: 'Settings', onToggleTheme: onToggleTheme),
      ),
    ];

class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({required this.title, this.onToggleTheme, super.key});

  final String title;
  final ValueChanged<Brightness>? onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: <Widget>[
          IconButton(
            tooltip: isDark ? 'Switch to light mode' : 'Switch to dark mode',
            icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
            onPressed: onToggleTheme == null
                ? null
                : () => onToggleTheme!(theme.brightness),
          ),
        ],
      ),
      body: Center(
        child: Text(
          '$title placeholder',
          style: theme.textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
