import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/theme_extensions.dart';
import '../../../core/widgets/error_state_widget.dart';
import '../../../core/widgets/loading_state_widget.dart';
import '../profile_view_model.dart';
import 'accuracy_chart.dart';
import 'state_message.dart';

/// Stat tiles and the accuracy-per-category bar chart (D-16, #64).
class ProfileStatsTab extends StatelessWidget {
  const ProfileStatsTab({required this.viewModel, super.key});

  final ProfileViewModel viewModel;

  static final NumberFormat _number = NumberFormat.decimalPattern();

  @override
  Widget build(BuildContext context) {
    if (!viewModel.hasAccount) {
      return const StateMessage(
        key: Key('profile-stats-guest'),
        icon: Icons.insights_outlined,
        message:
            'Stats are saved to your account. Create an account to track '
            'your points, accuracy and streaks.',
      );
    }
    final state = viewModel.profile;
    if (state.loading) {
      return const LoadingStateWidget(message: 'Loading stats');
    }
    if (state.errorMessage != null) {
      return ErrorStateWidget(
        message: state.errorMessage!,
        onRetry: viewModel.retryProfile,
      );
    }
    final profile = state.value;
    if (profile == null) {
      return const StateMessage(
        icon: Icons.person_search_outlined,
        message: 'No profile found for this account yet.',
      );
    }

    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>()!;
    final tiles = <_StatTile>[
      _StatTile(
        icon: Icons.emoji_events_outlined,
        label: 'Total points',
        value: _number.format(profile.totalPoints),
      ),
      _StatTile(
        icon: Icons.sports_esports_outlined,
        label: 'Games played',
        value: _number.format(profile.gamesPlayed),
      ),
      _StatTile(
        icon: Icons.track_changes_outlined,
        label: 'Accuracy',
        value: '${(profile.accuracy * 100).round()}%',
      ),
      _StatTile(
        icon: Icons.check_circle_outline,
        label: 'Correct answers',
        value: _number.format(profile.totalCorrect),
      ),
      _StatTile(
        icon: Icons.local_fire_department_outlined,
        label: 'Daily streak',
        value: '${profile.dailyStreak}',
      ),
      _StatTile(
        icon: Icons.workspace_premium_outlined,
        label: 'Best streak',
        value: '${profile.bestDailyStreak}',
      ),
    ];

    return ListView(
      key: const PageStorageKey<String>('profile-stats'),
      padding: EdgeInsets.all(spacing.md),
      children: <Widget>[
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = (constraints.maxWidth / 170).floor().clamp(2, 3);
            final width =
                (constraints.maxWidth - spacing.sm * (columns - 1)) / columns;
            return Wrap(
              spacing: spacing.sm,
              runSpacing: spacing.sm,
              children: <Widget>[
                for (final tile in tiles) SizedBox(width: width, child: tile),
              ],
            );
          },
        ),
        SizedBox(height: spacing.md),
        _accuracy(context),
      ],
    );
  }

  Widget _accuracy(BuildContext context) {
    final state = viewModel.accuracy;
    if (state.loading) {
      return const SizedBox(
        height: 120,
        child: LoadingStateWidget(message: 'Loading accuracy'),
      );
    }
    if (state.errorMessage != null) {
      return ErrorStateWidget(
        message: state.errorMessage!,
        onRetry: viewModel.loadAccuracy,
      );
    }
    final stats = state.value!;
    if (stats.isEmpty) {
      return const _NoAccuracyYet();
    }
    return AccuracyChart(stats: stats, categoryName: viewModel.categoryName);
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final spacing = theme.extension<AppSpacing>()!;
    final radii = theme.extension<AppRadii>()!;
    return Semantics(
      container: true,
      label: '$label: $value',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(radii.md),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Padding(
          padding: EdgeInsets.all(spacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(icon, color: colors.primary),
              SizedBox(height: spacing.sm),
              Text(
                value,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoAccuracyYet extends StatelessWidget {
  const _NoAccuracyYet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final spacing = theme.extension<AppSpacing>()!;
    final radii = theme.extension<AppRadii>()!;
    return DecoratedBox(
      key: const Key('profile-accuracy-empty'),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(radii.md),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: EdgeInsets.all(spacing.md),
        child: Row(
          children: <Widget>[
            Icon(Icons.bar_chart, color: colors.onSurfaceVariant),
            SizedBox(width: spacing.md),
            Expanded(
              child: Text(
                'Play a game to see your accuracy per category.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
