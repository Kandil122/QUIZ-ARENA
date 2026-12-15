import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/connectivity/connectivity_service.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/theme_extensions.dart';
import '../../domain/repositories/daily_challenge_repository.dart';
import '../../domain/repositories/pending_score_queue.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../features/home/home_screen.dart';
import '../../features/settings/settings_tab.dart';
import '../../features/settings/settings_view_model.dart';
import '../session/player_session.dart';
import 'route_names.dart';

const String _localPlayerId = 'local-player';

List<GoRoute> coreRoutes({
  required ValueChanged<Brightness> onToggleTheme,
  required SettingsViewModel settingsViewModel,
}) => <GoRoute>[
  GoRoute(
    path: RouteNames.home,
    name: 'home',
    builder: (context, state) {
      final session = context.watch<PlayerSession>();
      return HomeScreen(
        showChallenges: !session.isGuest,
        connectivityService: context.read<ConnectivityService>(),
        dailyChallenges: context.read<DailyChallengeRepository>(),
        profiles: context.read<ProfileRepository>(),
        playerId: session.user?.uid ?? _localPlayerId,
        canCompete: session.canCompete,
        pendingScoreCount: context
            .read<PendingScoreQueue>()
            .watchPendingCount(),
        onToggleTheme: onToggleTheme,
        onOpenSettings: () => context.push(RouteNames.settings),
        onSelectMode: (mode) =>
            context.push(RouteNames.gameSetupPath(mode: mode.name)),
        onOpenDailyChallenge: () async {
          await context.push(RouteNames.dailyChallenge);
        },
        onOpenChallenges: () =>
            context.push(RouteNames.profilePath(tab: 'challenges')),
        onOpenSetup: () => context.push(RouteNames.gameSetupPath()),
        onOpenPacks: () => context.push(RouteNames.packs),
        onOpenLeaderboard: () => context.push(RouteNames.leaderboard),
        onOpenProfile: () => context.push(RouteNames.profilePath()),
      );
    },
  ),
  GoRoute(
    path: RouteNames.settings,
    name: 'settings',
    builder: (context, state) =>
        ChangeNotifierProvider<SettingsViewModel>.value(
          value: settingsViewModel,
          child: Scaffold(
            appBar: AppBar(title: const Text('Settings')),
            body: const SettingsTab(),
          ),
        ),
  ),
];

class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({required this.title, this.onToggleTheme, super.key});

  final String title;
  final ValueChanged<Brightness>? onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>() ?? const AppSpacing.light();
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
      body: ResponsiveLayout(
        phone: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.quiz_outlined,
                color: theme.colorScheme.primary,
                size: 40,
              ),
              SizedBox(height: spacing.md),
              Text(
                '$title placeholder',
                style: theme.textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        wide: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Card(
              child: Padding(
                padding: EdgeInsets.all(spacing.xl),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.quiz_outlined,
                      color: theme.colorScheme.primary,
                      size: 48,
                    ),
                    SizedBox(width: spacing.lg),
                    Expanded(
                      child: Text(
                        '$title placeholder',
                        style: theme.textTheme.headlineSmall,
                        textAlign: TextAlign.start,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
