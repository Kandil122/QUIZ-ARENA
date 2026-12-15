import 'package:flutter/material.dart';

import '../../core/connectivity/connectivity_service.dart';
import '../../core/connectivity/offline_banner.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/theme_extensions.dart';
import '../../domain/models/game_mode.dart';
import '../../services/voice/command_parser.dart';
import '../game_shared/voice_mic_button.dart';

const int _fakeDailyQuestionCount = 10;
const int _fakeStreakDays = 4;

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    required this.showChallenges,
    required this.connectivityService,
    required this.pendingScoreCount,
    required this.onToggleTheme,
    required this.onOpenSettings,
    required this.onSelectMode,
    required this.onOpenDailyChallenge,
    required this.onOpenSetup,
    required this.onOpenPacks,
    required this.onOpenLeaderboard,
    required this.onOpenProfile,
    super.key,
  });

  /// Guests do not get "Challenge a friend" (D-09).
  final bool showChallenges;
  final ConnectivityService connectivityService;
  final Stream<int> pendingScoreCount;

  final ValueChanged<Brightness> onToggleTheme;
  final VoidCallback onOpenSettings;
  final ValueChanged<GameMode> onSelectMode;
  final VoidCallback onOpenDailyChallenge;
  final VoidCallback onOpenSetup;
  final VoidCallback onOpenPacks;
  final VoidCallback onOpenLeaderboard;
  final VoidCallback onOpenProfile;

  /// B-15: what the player can say on the Home screen.
  List<VoiceCommand> _voiceCommands() => <VoiceCommand>[
    VoiceCommand(
      phrases: const <String>['play solo', 'solo'],
      action: () => onSelectMode(GameMode.solo),
    ),
    VoiceCommand(
      phrases: const <String>['pass and play'],
      action: () => onSelectMode(GameMode.passAndPlay),
    ),
    VoiceCommand(
      phrases: const <String>['daily challenge', 'daily'],
      action: onOpenDailyChallenge,
    ),
    VoiceCommand(
      phrases: const <String>['leaderboard'],
      action: onOpenLeaderboard,
    ),
    VoiceCommand(phrases: const <String>['packs'], action: onOpenPacks),
    VoiceCommand(phrases: const <String>['profile'], action: onOpenProfile),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quiz Arena'),
        actions: <Widget>[
          VoiceMicButton(commands: _voiceCommands()),
          _PendingScoreBadge(counts: pendingScoreCount),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: onOpenSettings,
          ),
          IconButton(
            tooltip: 'Profile',
            icon: const Icon(Icons.person_outline),
            onPressed: onOpenProfile,
          ),
          IconButton(
            tooltip: isDark ? 'Switch to light mode' : 'Switch to dark mode',
            icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
            onPressed: () => onToggleTheme(theme.brightness),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          OfflineBanner(connectivityService: connectivityService),
          Expanded(
            child: ResponsiveLayout(
              phone: _buildLayout(context, wide: false),
              wide: _buildLayout(context, wide: true),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLayout(BuildContext context, {required bool wide}) {
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>() ?? const AppSpacing.light();
    final radii = theme.extension<AppRadii>() ?? const AppRadii.light();

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(spacing.md),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: wide ? 1100 : 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (wide)
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _DailyChallengeCard(
                          questionCount: _fakeDailyQuestionCount,
                          radii: radii,
                          spacing: spacing,
                          onTap: onOpenDailyChallenge,
                        ),
                      ),
                      SizedBox(width: spacing.md),
                      SizedBox(
                        width: 250,
                        child: _StreakCard(
                          days: _fakeStreakDays,
                          spacing: spacing,
                        ),
                      ),
                    ],
                  )
                else ...<Widget>[
                  _DailyChallengeCard(
                    questionCount: _fakeDailyQuestionCount,
                    radii: radii,
                    spacing: spacing,
                    onTap: onOpenDailyChallenge,
                  ),
                  SizedBox(height: spacing.md),
                  _StreakCard(days: _fakeStreakDays, spacing: spacing),
                ],
                SizedBox(height: spacing.lg),
                Text('Choose a game mode', style: theme.textTheme.titleLarge),
                SizedBox(height: spacing.sm),
                GridView.count(
                  crossAxisCount: wide ? 2 : 1,
                  crossAxisSpacing: spacing.md,
                  mainAxisSpacing: spacing.sm,
                  childAspectRatio: wide ? 2.8 : 3.0,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  children: <Widget>[
                    for (final option in _gameModes)
                      if (showChallenges || option.mode != GameMode.challenge)
                        _GameModeCard(
                          option: option,
                          radii: radii,
                          spacing: spacing,
                          onTap: () => onSelectMode(option.mode),
                        ),
                  ],
                ),
                SizedBox(height: spacing.lg),
                Text('Explore', style: theme.textTheme.titleMedium),
                SizedBox(height: spacing.xs),
                Wrap(
                  spacing: spacing.xs,
                  runSpacing: spacing.xs,
                  children: <Widget>[
                    _HomeLink(
                      label: 'Game setup',
                      icon: Icons.tune,
                      onTap: onOpenSetup,
                    ),
                    _HomeLink(
                      label: 'Question packs',
                      icon: Icons.collections_bookmark_outlined,
                      onTap: onOpenPacks,
                    ),
                    _HomeLink(
                      label: 'Leaderboard',
                      icon: Icons.leaderboard_outlined,
                      onTap: onOpenLeaderboard,
                    ),
                    _HomeLink(
                      label: 'Profile',
                      icon: Icons.person_outline,
                      onTap: onOpenProfile,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PendingScoreBadge extends StatelessWidget {
  const _PendingScoreBadge({required this.counts});

  final Stream<int> counts;

  @override
  Widget build(BuildContext context) => StreamBuilder<int>(
    stream: counts,
    builder: (context, snapshot) {
      final count = snapshot.data;
      final label = snapshot.hasError ? '!' : count?.toString() ?? '...';
      final tooltip = snapshot.hasError
          ? 'Pending score count unavailable'
          : count == null
          ? 'Loading pending score count'
          : '$count ${count == 1 ? 'score' : 'scores'} waiting to upload';

      return Tooltip(
        message: tooltip,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(end: 12),
          child: Badge(
            label: Text(label),
            child: const Icon(Icons.cloud_upload_outlined),
          ),
        ),
      );
    },
  );
}

class _DailyChallengeCard extends StatelessWidget {
  const _DailyChallengeCard({
    required this.questionCount,
    required this.radii,
    required this.spacing,
    required this.onTap,
  });

  final int questionCount;
  final AppRadii radii;
  final AppSpacing spacing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(radii.md),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(spacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(Icons.today_outlined, color: theme.colorScheme.primary),
                  SizedBox(width: spacing.sm),
                  Text('Daily challenge', style: theme.textTheme.titleMedium),
                ],
              ),
              SizedBox(height: spacing.sm),
              Text(
                "Today's challenge is ready.",
                style: theme.textTheme.headlineSmall,
              ),
              SizedBox(height: spacing.xs),
              Text(
                '$questionCount questions. Can you keep your streak going?',
                style: theme.textTheme.bodyMedium,
              ),
              SizedBox(height: spacing.md),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  onPressed: onTap,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Play challenge'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.days, required this.spacing});

  final int days;
  final AppSpacing spacing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: EdgeInsets.all(spacing.lg),
        child: Row(
          children: <Widget>[
            Icon(
              Icons.local_fire_department_outlined,
              color: theme.colorScheme.tertiary,
              size: 36,
            ),
            SizedBox(width: spacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Text('$days-day streak', style: theme.textTheme.titleLarge),
                  SizedBox(height: spacing.xs),
                  Text(
                    'Play today to keep it going.',
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GameModeCard extends StatelessWidget {
  const _GameModeCard({
    required this.option,
    required this.radii,
    required this.spacing,
    required this.onTap,
  });

  final _GameModeOption option;
  final AppRadii radii;
  final AppSpacing spacing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(radii.md),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(spacing.md),
          child: Row(
            children: <Widget>[
              Icon(option.icon, color: theme.colorScheme.primary, size: 28),
              SizedBox(width: spacing.md),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(option.title, style: theme.textTheme.titleMedium),
                    SizedBox(height: spacing.xs),
                    Text(
                      option.description,
                      style: theme.textTheme.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              SizedBox(width: spacing.xs),
              Icon(Icons.chevron_right, color: theme.colorScheme.outline),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeLink extends StatelessWidget {
  const _HomeLink({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onTap,
      icon: Icon(icon),
      label: Text(label),
    );
  }
}

class _GameModeOption {
  const _GameModeOption({
    required this.mode,
    required this.title,
    required this.description,
    required this.icon,
  });

  final GameMode mode;
  final String title;
  final String description;
  final IconData icon;
}

const List<_GameModeOption> _gameModes = <_GameModeOption>[
  _GameModeOption(
    mode: GameMode.solo,
    title: 'Solo',
    description: 'Play a quick round on your own.',
    icon: Icons.person_outline,
  ),
  _GameModeOption(
    mode: GameMode.passAndPlay,
    title: 'Pass and play',
    description: 'Take turns with friends nearby.',
    icon: Icons.people_outline,
  ),
  _GameModeOption(
    mode: GameMode.challenge,
    title: 'Challenge a friend',
    description: 'Set up a head-to-head challenge.',
    icon: Icons.sports_kabaddi_outlined,
  ),
  _GameModeOption(
    mode: GameMode.pack,
    title: 'Custom pack',
    description: 'Play with questions from a pack.',
    icon: Icons.collections_bookmark_outlined,
  ),
];
